using System.Diagnostics;
using System.Net.Http;
using FgaDashboard.App.Models;
using FgaDashboard.App.Services.Actions;

namespace FgaDashboard.App.Services;

/// <summary>Traduz (módulo, ação) num corpo de job de fato — porta o switch de run_cli_mode em scripts/lib/cli.sh:210-373.</summary>
public sealed class ActionDispatcher
{
    private readonly FlutterActions _flutter;
    private readonly VercelActions _vercel;
    private readonly AppPaths _paths;

    public ActionDispatcher(FlutterActions flutter, VercelActions vercel, AppPaths paths)
    {
        _flutter = flutter;
        _vercel = vercel;
        _paths = paths;
    }

    public Func<JobContext, Task<int>> Build(string moduleKey, string actionKey, string? device, string? slug = null)
    {
        if (moduleKey == "all" && actionKey == "deploy")
            return ctx => _vercel.DeployAllAsync(ctx);

        if (moduleKey == "tools")
        {
            return actionKey switch
            {
                "pub-get" => ctx => _flutter.PubGetAsync(ctx),
                "analyze" => ctx => _flutter.AnalyzeAsync(ctx),
                "clean" => ctx => _flutter.CleanAndPubGetAsync(ctx),
                "clean-runs" => ctx => _flutter.CleanWorkspacesAsync(ctx),
                "git-status" => ctx => ctx.RunProcessAsync("git", "status -s", _paths.RootDir),
                _ => throw new InvalidOperationException($"Ação inválida para ferramentas: {actionKey}"),
            };
        }

        if (moduleKey == "servidor")
        {
            return actionKey switch
            {
                "dev" => RunServidorDevAsync,
                "install" => ctx => ctx.RunProcessAsync("npm", "install", _paths.Servidor),
                "vps-health" => CheckVpsHealthAsync,
                "git-push-ci" => PushBackendCiAsync,
                _ => throw new InvalidOperationException($"Ação inválida para o backend: {actionKey}"),
            };
        }

        if (moduleKey == "pagina")
        {
            return actionKey switch
            {
                "dev" => ctx => _vercel.RunPaginaDevAsync(ctx),
                "deploy" => ctx => _vercel.DeployPaginaAsync(ctx),
                _ => throw new InvalidOperationException($"Ação inválida para pagina: {actionKey}"),
            };
        }

        if (!ModuleConfig.All.TryGetValue(moduleKey, out var cfg))
            throw new InvalidOperationException($"Módulo desconhecido: {moduleKey}");

        return actionKey switch
        {
            "run" => ctx => _flutter.RunAsync(ctx, cfg, device ?? "web", slug),
            "deploy" => ctx => _vercel.DeployFlutterAsync(ctx, cfg, deployOnly: false),
            "deploy-only" => ctx => _vercel.DeployFlutterAsync(ctx, cfg, deployOnly: true),
            "apk" => ctx => _flutter.BuildApkAsync(ctx, cfg, moduleKey),
            "apk-publish" => ctx => _flutter.BuildApkAsync(ctx, cfg, moduleKey, publish: true),
            "apk-fast" => ctx => _flutter.BuildApkAsync(ctx, cfg, moduleKey, fast: true),
            "wl-apk" => ctx => _flutter.BuildApkAsync(ctx, cfg, moduleKey, publish: true, slug: slug),
            "emulate" => ctx => _flutter.RunAsync(ctx, cfg, device ?? "web", slug),
            "apk-cloud" => ctx => TriggerCloudApkBuildAsync(ctx, moduleKey, slug),
            "cloud-builds" => ctx => CheckCloudBuildsAsync(ctx, moduleKey),
            "aab" => ctx => _flutter.BuildAabAsync(ctx, cfg),
            "windows" => ctx => _flutter.BuildWindowsDesktopAsync(ctx, cfg),
            _ => throw new InvalidOperationException($"Ação ainda não portada: {moduleKey} {actionKey} (fase 2)"),
        };
    }

    /// <summary>Backend Node local (servidor/ → npm run dev, porta 4000). Avisa se faltar .env ou node_modules.</summary>
    private async Task<int> RunServidorDevAsync(JobContext ctx)
    {
        if (!System.IO.File.Exists(System.IO.Path.Combine(_paths.Servidor, ".env")))
        {
            ctx.WriteLine("⚠️ servidor/.env não encontrado — copie o .env.example e preencha (DATABASE_URL, JWT_SECRET...).", isError: true);
            return 1;
        }
        if (!System.IO.Directory.Exists(System.IO.Path.Combine(_paths.Servidor, "node_modules")))
        {
            ctx.WriteLine("Primeira vez: instalando dependências (npm install)...");
            var install = await ctx.RunProcessAsync("npm", "install", _paths.Servidor);
            if (install != 0) return install;
        }
        ctx.WriteLine("Iniciando backend local em http://localhost:4000 (node --watch: reinicia sozinho ao salvar)...");
        return await ctx.RunProcessAsync("npm", "run dev", _paths.Servidor, markActive: true);
    }

    private static async Task<int> CheckVpsHealthAsync(JobContext ctx)
    {
        const string url = "https://api.fgaos.com.br/health";
        ctx.WriteLine($"Consultando {url}...");
        try
        {
            using var http = new HttpClient { Timeout = TimeSpan.FromSeconds(8) };
            var sw = Stopwatch.StartNew();
            using var res = await http.GetAsync(url, ctx.Token);
            sw.Stop();
            var body = await res.Content.ReadAsStringAsync(ctx.Token);
            ctx.WriteLine($"HTTP {(int)res.StatusCode} ({res.ReasonPhrase}) em {sw.ElapsedMilliseconds}ms");
            if (!string.IsNullOrWhiteSpace(body))
                ctx.WriteLine(body.Length > 800 ? body[..800] : body);
            return res.IsSuccessStatusCode ? 0 : 1;
        }
        catch (Exception ex)
        {
            ctx.WriteLine($"Falha ao conectar na VPS: {ex.Message}", isError: true);
            return 1;
        }
    }

    private async Task<int> PushBackendCiAsync(JobContext ctx)
    {
        ctx.WriteLine("Verificando status do repositório antes do push para CI...");
        await ctx.RunProcessAsync("git", "status -s", _paths.RootDir);
        ctx.WriteLine("Enviando commits locais da branch atual para origin main (dispara deploy automático na VPS)...");
        return await ctx.RunProcessAsync("git", "push origin main", _paths.RootDir);
    }

    /// <summary>Workflow de APK na nuvem de cada produto white-label.</summary>
    private static string CloudWorkflow(string moduleKey) =>
        moduleKey == "imobgrowth" ? "build-imobgrowth-apk.yml" : "build-fitflow-apk.yml";

    private async Task<int> TriggerCloudApkBuildAsync(JobContext ctx, string moduleKey, string? clientSlug)
    {
        var workflow = CloudWorkflow(moduleKey);
        // FitFlow: o slug do cliente é o próprio slug do workflow. ImobGrowth: slug OTA fixo + orgSlug do cliente.
        var arguments = moduleKey == "imobgrowth"
            ? $"workflow run {workflow} -f slug=imobgrowth{(clientSlug is null ? "" : $" -f orgSlug={clientSlug}")}"
            : $"workflow run {workflow} -f slug={clientSlug ?? moduleKey}";
        ctx.WriteLine($"Disparando build na nuvem (GitHub Actions): {workflow}{(clientSlug is null ? "" : $" — cliente {clientSlug}")}...");
        var code = await ctx.RunProcessAsync("gh", arguments, _paths.RootDir);
        if (code == 0)
        {
            ctx.WriteLine("Build disparado! Use 'Acompanhar builds na nuvem' ou o Triforce para ver o progresso.");
            return 0;
        }
        ctx.WriteLine("Não foi possível disparar via gh CLI. Abrindo página do workflow no navegador...");
        try
        {
            Process.Start(new ProcessStartInfo
            {
                FileName = $"https://github.com/flowsystemtmoficial/flowos/actions/workflows/{workflow}",
                UseShellExecute = true,
            });
        }
        catch { }
        return code;
    }

    private static async Task<int> CheckCloudBuildsAsync(JobContext ctx, string moduleKey)
    {
        var url = $"https://api.github.com/repos/flowsystemtmoficial/flowos/actions/workflows/{CloudWorkflow(moduleKey)}/runs?per_page=6";
        ctx.WriteLine("Consultando builds recentes no GitHub Actions...");
        try
        {
            using var http = new HttpClient { Timeout = TimeSpan.FromSeconds(10) };
            http.DefaultRequestHeaders.UserAgent.ParseAdd("FlowOS-Dashboard");
            http.DefaultRequestHeaders.Accept.ParseAdd("application/vnd.github+json");
            using var res = await http.GetAsync(url, ctx.Token);
            if (!res.IsSuccessStatusCode)
            {
                ctx.WriteLine($"GitHub API retornou HTTP {(int)res.StatusCode}", isError: true);
                return 1;
            }
            var json = await res.Content.ReadAsStringAsync(ctx.Token);
            using var doc = System.Text.Json.JsonDocument.Parse(json);
            if (!doc.RootElement.TryGetProperty("workflow_runs", out var runs) || runs.GetArrayLength() == 0)
            {
                ctx.WriteLine("Nenhum build encontrado.");
                return 0;
            }
            foreach (var r in runs.EnumerateArray())
            {
                var num = r.TryGetProperty("run_number", out var nEl) ? nEl.GetInt32() : 0;
                var status = r.TryGetProperty("status", out var sEl) ? sEl.GetString() : "";
                var concl = r.TryGetProperty("conclusion", out var cEl) && cEl.ValueKind == System.Text.Json.JsonValueKind.String
                    ? cEl.GetString()
                    : "-";
                var created = r.TryGetProperty("created_at", out var dEl) ? dEl.GetString() : "";
                var html = r.TryGetProperty("html_url", out var hEl) ? hEl.GetString() : "";
                ctx.WriteLine($"#{num} | status={status} | resultado={concl} | {created} | {html}");
            }
            return 0;
        }
        catch (Exception ex)
        {
            ctx.WriteLine($"Erro ao consultar builds: {ex.Message}", isError: true);
            return 1;
        }
    }
}
