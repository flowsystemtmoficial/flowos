using System.IO;
using System.Text.RegularExpressions;
using FgaDashboard.App.Services;
using Microsoft.Extensions.Configuration;

namespace FgaDashboard.App.Services.Actions;

/// <summary>
/// Porta scripts/lib/vercel.sh: build web (Flutter) + deploy prebuilt na Vercel, incl. o caso
/// especial do FitFlow (pacote prebuilt roteado por /api, /auth, /uploads). Troca `sed -i` +
/// `git checkout --` (que exigem git) por backup/restore em memória dos arquivos patchados —
/// mesmo efeito, sem depender de git estar no PATH.
/// </summary>
public sealed class VercelActions
{
    private readonly AppPaths _paths;
    private readonly string _flutterWebBuildFlags;
    private readonly string _paginaProjectId;
    private readonly string _paginaUrl;

    public VercelActions(AppPaths paths, IConfiguration config)
    {
        _paths = paths;
        _flutterWebBuildFlags = config["FlutterWebBuildFlags"] ?? "--no-wasm-dry-run";
        _paginaProjectId = config["Vercel:PaginaProjectId"] ?? "";
        _paginaUrl = config["Vercel:PaginaUrl"] ?? "";
    }

    private Task FilterAssetsAsync(JobContext ctx, string project) =>
        ctx.RunProcessAsync("node", $"scripts/filter_assets.js {project}", _paths.Frontend, echoCommand: false);

    private Task RestoreAssetsAsync(JobContext ctx) =>
        ctx.RunProcessAsync("node", "scripts/filter_assets.js restore", _paths.Frontend, echoCommand: false);

    /// <summary>Troca título/ícone do build web antes de compilar, devolvendo uma ação de restore.</summary>
    private static Action PatchWebBranding(AppPaths paths, ModuleConfig cfg)
    {
        var webDir = Path.Combine(paths.Frontend, "web");
        var indexPath = Path.Combine(webDir, "index.html");
        var manifestPath = Path.Combine(webDir, "manifest.json");
        var faviconPath = Path.Combine(webDir, "favicon.png");
        var iconsDir = Path.Combine(webDir, "icons");

        var backups = new List<(string Path, byte[]? Bytes)>();
        void Backup(string path) => backups.Add((path, File.Exists(path) ? File.ReadAllBytes(path) : null));

        Backup(indexPath);
        Backup(manifestPath);
        Backup(faviconPath);
        var iconFiles = new[] { "Icon-192.png", "Icon-512.png", "Icon-maskable-192.png", "Icon-maskable-512.png" }
            .Select(f => Path.Combine(iconsDir, f)).ToArray();
        foreach (var f in iconFiles) Backup(f);

        if (File.Exists(indexPath))
        {
            var html = File.ReadAllText(indexPath);
            html = Regex.Replace(html, @"<title>.*?</title>", $"<title>{cfg.WebTitle}</title>", RegexOptions.IgnoreCase | RegexOptions.Singleline);
            html = Regex.Replace(
                html,
                @"(<meta[^>]*name=[""']apple-mobile-web-app-title[""'][^>]*content=[""'])[^""']*([""'])",
                $"$1{cfg.WebTitle}$2",
                RegexOptions.IgnoreCase);
            File.WriteAllText(indexPath, html);
        }
        if (File.Exists(manifestPath))
        {
            var manifest = File.ReadAllText(manifestPath);
            manifest = Regex.Replace(manifest, @"(""name""\s*:\s*"")[^""]*("")", $"$1{cfg.WebTitle}$2");
            manifest = Regex.Replace(manifest, @"(""short_name""\s*:\s*"")[^""]*("")", $"$1{cfg.WebTitle}$2");
            File.WriteAllText(manifestPath, manifest);
        }

        var iconSrc = Path.Combine(paths.Frontend, cfg.WebIconRelativePath.Replace('/', Path.DirectorySeparatorChar));
        if (File.Exists(iconSrc))
        {
            File.Copy(iconSrc, faviconPath, overwrite: true);
            Directory.CreateDirectory(iconsDir);
            foreach (var f in iconFiles) File.Copy(iconSrc, f, overwrite: true);
        }

        return () =>
        {
            foreach (var (path, bytes) in backups)
            {
                try
                {
                    if (bytes is null) { if (File.Exists(path)) File.Delete(path); }
                    else File.WriteAllBytes(path, bytes);
                }
                catch
                {
                    // melhor esforço — não deve derrubar o job por causa do restore
                }
            }
        };
    }

    private async Task<int> BuildFlutterWebAsync(JobContext ctx, ModuleConfig cfg)
    {
        ctx.WriteLine($"Compilando Flutter Web: {cfg.VercelProject}");
        await FilterAssetsAsync(ctx, cfg.VercelProject);

        var restore = PatchWebBranding(_paths, cfg);
        int code;
        try
        {
            var noPub = File.Exists(Path.Combine(_paths.Frontend, ".dart_tool", "package_config.json")) ? "--no-pub " : "";
            code = await ctx.RunProcessAsync("flutter", $"build web {noPub}-t \"{cfg.Entrypoint}\" --release {_flutterWebBuildFlags}", _paths.Frontend);
        }
        finally
        {
            restore();
            await RestoreAssetsAsync(ctx);
        }

        if (code != 0)
        {
            ctx.WriteLine("Falha no build Flutter Web.", isError: true);
            return code;
        }

        if (cfg.Key == "fitflow") PatchFitflowPwaIndex(_paths);
        ctx.WriteLine("Build concluído.");
        return 0;
    }

    private static void PatchFitflowPwaIndex(AppPaths paths)
    {
        var index = Path.Combine(paths.Frontend, "build", "web", "index.html");
        if (!File.Exists(index)) return;
        var html = File.ReadAllText(index)
            .Replace("href=\"icons/Icon-192.png\"", "href=\"/api/fitflow/apple-touch-icon\"")
            .Replace("href=\"icons/Icon-512.png\"", "href=\"/api/fitflow/apple-touch-icon\"");
        File.WriteAllText(index, html);
    }

    private void WriteVercelProjectJson(string dir, string projectId)
    {
        var vercelDir = Path.Combine(dir, ".vercel");
        Directory.CreateDirectory(vercelDir);
        var orgId = "team_SZO3A6xJmtO9q2QCTS1KNODa";
        File.WriteAllText(Path.Combine(vercelDir, "project.json"), $"{{\"projectId\":\"{projectId}\",\"orgId\":\"{orgId}\"}}\n");
    }

    private async Task<int> DeployStaticToVercelAsync(JobContext ctx, ModuleConfig cfg)
    {
        var buildDir = Path.Combine(_paths.Frontend, "build", "web");
        if (!File.Exists(Path.Combine(buildDir, "main.dart.js")) || !File.Exists(Path.Combine(buildDir, "index.html")))
        {
            ctx.WriteLine("Build web não encontrado em frontend/build/web. Rode 'deploy' (não 'deploy-only') primeiro.", isError: true);
            return -1;
        }

        File.Copy(Path.Combine(_paths.Frontend, "vercel.json"), Path.Combine(buildDir, "vercel.json"), overwrite: true);
        WriteVercelProjectJson(buildDir, cfg.VercelProjectId);

        ctx.WriteLine("Preparando build prebuilt (local)...");
        var buildCode = await ctx.RunProcessAsync("vercel", "build --prod --yes", buildDir);
        if (buildCode != 0)
        {
            ctx.WriteLine($"Falha ao preparar build prebuilt ({cfg.VercelProject}).", isError: true);
            return buildCode;
        }

        ctx.WriteLine($"Enviando {cfg.VercelProject} para Vercel (prebuilt)...");
        var deployCode = await ctx.RunProcessAsync("vercel", "deploy --prebuilt --prod --yes", buildDir);
        if (deployCode != 0)
        {
            ctx.WriteLine($"Falha no deploy Vercel ({cfg.VercelProject}).", isError: true);
            return deployCode;
        }

        ctx.WriteLine($"Deploy Vercel ({cfg.VercelProject}) concluído.");
        if (!string.IsNullOrEmpty(cfg.VercelUrl)) ctx.WriteLine($"Produção: {cfg.VercelUrl}");
        return 0;
    }

    private async Task<int> DeployFitflowPrebuiltAsync(JobContext ctx, ModuleConfig cfg)
    {
        var buildDir = Path.Combine(_paths.Frontend, "build", "web");
        if (!File.Exists(Path.Combine(buildDir, "main.dart.js")))
        {
            ctx.WriteLine("Build web não encontrado. Rode 'deploy' (não 'deploy-only') primeiro.", isError: true);
            return -1;
        }
        if (!File.Exists(Path.Combine(buildDir, "index.html")) || !File.Exists(Path.Combine(buildDir, "flutter_bootstrap.js")))
        {
            ctx.WriteLine("Build web incompleto (falta index.html ou flutter_bootstrap.js).", isError: true);
            return -1;
        }

        File.Copy(Path.Combine(_paths.Frontend, "vercel.json"), Path.Combine(buildDir, "vercel.json"), overwrite: true);
        PatchFitflowPwaIndex(_paths);

        var outputStatic = Path.Combine(_paths.RootDir, ".vercel", "output", "static");
        if (Directory.Exists(outputStatic)) Directory.Delete(outputStatic, recursive: true);
        Directory.CreateDirectory(outputStatic);
        CopyDirectoryExcludingVercel(buildDir, outputStatic);

        var config = """
        {
          "version": 3,
          "routes": [
            { "src": "/api/(.*)", "dest": "https://api.fgaos.com.br/api/$1" },
            { "src": "/auth/(.*)", "dest": "https://api.fgaos.com.br/auth/$1" },
            { "src": "/uploads/(.*)", "dest": "https://api.fgaos.com.br/uploads/$1" },
            { "handle": "filesystem" },
            { "src": "/(.*)", "dest": "/index.html" }
          ]
        }
        """;
        File.WriteAllText(Path.Combine(_paths.RootDir, ".vercel", "output", "config.json"), config);
        WriteVercelProjectJson(_paths.RootDir, cfg.VercelProjectId);

        ctx.WriteLine("Enviando pacote prebuilt para Vercel...");
        var deployCode = await ctx.RunProcessAsync("vercel", "deploy --prebuilt --prod --yes", _paths.RootDir);
        if (deployCode != 0)
        {
            ctx.WriteLine("Falha no deploy Vercel (FitFlow prebuilt).", isError: true);
            return deployCode;
        }

        ctx.WriteLine("Deploy Vercel concluído.");
        ctx.WriteLine($"Produção: {cfg.VercelUrl}");
        return 0;
    }

    private static void CopyDirectoryExcludingVercel(string sourceDir, string destDir)
    {
        Directory.CreateDirectory(destDir);
        foreach (var file in Directory.EnumerateFiles(sourceDir))
            File.Copy(file, Path.Combine(destDir, Path.GetFileName(file)), overwrite: true);
        foreach (var dir in Directory.EnumerateDirectories(sourceDir))
        {
            if (Path.GetFileName(dir) == ".vercel") continue;
            CopyDirectoryExcludingVercel(dir, Path.Combine(destDir, Path.GetFileName(dir)));
        }
    }

    public async Task<int> DeployFlutterAsync(JobContext ctx, ModuleConfig cfg, bool deployOnly)
    {
        // Impressão digital calculada ANTES do build (o filtro de assets move arquivos durante ele).
        string? fingerprint = null;
        if (deployOnly)
        {
            ctx.WriteLine($"Deploy rápido Vercel (sem rebuild): {cfg.VercelProject}");
        }
        else
        {
            fingerprint = DeployStamps.Fingerprint(_paths.Frontend, cfg, _flutterWebBuildFlags);
            ctx.WriteLine($"Build web + deploy Vercel: {cfg.VercelProject}");
            var buildCode = await BuildFlutterWebAsync(ctx, cfg);
            if (buildCode != 0) return buildCode;
        }

        var code = cfg.Key == "fitflow"
            ? await DeployFitflowPrebuiltAsync(ctx, cfg)
            : await DeployStaticToVercelAsync(ctx, cfg);
        if (code == 0 && fingerprint is not null) DeployStamps.Save(cfg.Key, fingerprint);
        return code;
    }

    /// <param name="slug">Cliente ImobGrowth simulado em localhost; null = marca ImobGrowth.</param>
    /// <param name="openPath">Página a abrir no navegador quando o Next estiver no ar; null = não abre nada.</param>
    /// <param name="clean">Apaga o cache pagina/.next antes de subir o servidor.</param>
    public async Task<int> RunPaginaDevAsync(JobContext ctx, string? slug = null, string? openPath = null, bool clean = false)
    {
        if (clean && !await DeleteNextCacheAsync(ctx)) return 1;

        ctx.WriteLine("Iniciando Next.js (dev)...");
        if (openPath is null)
            return await ctx.RunProcessAsync("npm", "run dev", _paths.Pagina, markActive: true);

        // Vazio também vale: sobrepõe um IMOB_DEV_APP_SLUG definido no .env.local.
        var env = new Dictionary<string, string?> { ["IMOB_DEV_APP_SLUG"] = slug ?? "" };
        var opened = 0;
        return await ctx.RunProcessAsync("npm", "run dev", _paths.Pagina, env, markActive: true, onOutputLine: line =>
        {
            // O Next escolhe outra porta se a 3000 estiver ocupada: usa a que ele anunciar.
            var match = System.Text.RegularExpressions.Regex.Match(line, @"http://localhost:\d+");
            if (!match.Success || Interlocked.Exchange(ref opened, 1) == 1) return;
            var url = match.Value + openPath;
            try
            {
                System.Diagnostics.Process.Start(new System.Diagnostics.ProcessStartInfo(url) { UseShellExecute = true });
            }
            catch (Exception ex)
            {
                ctx.WriteLine($"Não foi possível abrir {url}: {ex.Message}", isError: true);
            }
        });
    }

    private async Task<bool> DeleteNextCacheAsync(JobContext ctx)
    {
        var dir = System.IO.Path.Combine(_paths.Pagina, ".next");
        // O Windows pode demorar a soltar os arquivos do node recém-encerrado.
        for (var attempt = 1; ; attempt++)
        {
            ctx.Token.ThrowIfCancellationRequested();
            if (!System.IO.Directory.Exists(dir)) return true;
            try
            {
                ctx.WriteLine("Apagando pagina/.next...");
                System.IO.Directory.Delete(dir, recursive: true);
                return true;
            }
            catch (Exception ex) when (ex is System.IO.IOException or UnauthorizedAccessException)
            {
                if (attempt >= 5)
                {
                    ctx.WriteLine($"Não foi possível apagar {dir}: {ex.Message}", isError: true);
                    return false;
                }
                await Task.Delay(1000, ctx.Token);
            }
        }
    }

    public async Task<int> DeployPaginaAsync(JobContext ctx)
    {
        ctx.WriteLine("Deploy da página Next.js para Vercel...");
        WriteVercelProjectJson(_paths.Pagina, _paginaProjectId);
        var code = await ctx.RunProcessAsync("vercel", "--prod --yes", _paths.Pagina);
        if (code != 0)
        {
            ctx.WriteLine("Falha no deploy Vercel (pagina).", isError: true);
            return code;
        }
        ctx.WriteLine("Deploy concluído.");
        if (!string.IsNullOrEmpty(_paginaUrl)) ctx.WriteLine($"Produção: {_paginaUrl}");
        return 0;
    }

    /// <summary>Porta deploy_all_ecosystem (vercel.sh:322-393), sem a perna de VPS (ver CatalogService).</summary>
    public async Task<int> DeployAllAsync(JobContext ctx)
    {
        var ok = new List<string>();
        var fail = new List<string>();

        foreach (var key in ModuleConfig.DeployAllOrder)
        {
            var cfg = ModuleConfig.All[key];
            ctx.WriteLine($"\n═══ {cfg.AppName} (Vercel) ═══");
            if (DeployStamps.IsUpToDate(cfg.Key, DeployStamps.Fingerprint(_paths.Frontend, cfg, _flutterWebBuildFlags)))
            {
                ctx.WriteLine("✓ Sem mudanças desde o último deploy bem-sucedido — pulado. (Use o deploy do produto ou \"Limpar cache\" para forçar.)");
                ok.Add($"{cfg.AppName} (sem mudanças)");
                continue;
            }
            if (await DeployFlutterAsync(ctx, cfg, deployOnly: false) == 0) ok.Add(cfg.AppName);
            else fail.Add(cfg.AppName);
        }

        ctx.WriteLine("\n═══ Site Next.js (pagina) ═══");
        if (await DeployPaginaAsync(ctx) == 0) ok.Add("Site (pagina)");
        else fail.Add("Site (pagina)");

        ctx.WriteLine("\n════════ Resumo do deploy completo ════════");
        ctx.WriteLine($"OK ({ok.Count}): {string.Join(", ", ok)}");
        if (fail.Count > 0) ctx.WriteLine($"Falhas ({fail.Count}): {string.Join(", ", fail)}", isError: true);

        return fail.Count == 0 ? 0 : -1;
    }
}
