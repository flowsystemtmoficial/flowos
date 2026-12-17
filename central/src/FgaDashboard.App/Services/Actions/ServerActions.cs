using System.Diagnostics;
using System.Net.Http;
using Microsoft.Extensions.Configuration;

namespace FgaDashboard.App.Services.Actions;

/// <summary>Ações do backend local e da VPS (npm, health check, push para CI).</summary>
public sealed class ServerActions
{
    private readonly AppPaths _paths;
    private readonly IHttpClientFactory _httpFactory;
    private readonly string _vpsApiUrl;

    public ServerActions(AppPaths paths, IHttpClientFactory httpFactory, IConfiguration config)
    {
        _paths = paths;
        _httpFactory = httpFactory;
        _vpsApiUrl = (config["Api:VpsApiUrl"] ?? "https://api.fgaos.com.br").TrimEnd('/');
    }

    /// <summary>Backend Node local (servidor/ → npm run dev, porta 4000). Avisa se faltar .env ou node_modules.</summary>
    public async Task<int> RunDevAsync(JobContext ctx)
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

    /// <summary>PDV desktop do GrillFlow (WPF/.NET 8, grillflow-csharp/). Compila e abre o app.</summary>
    public Task<int> RunGrillPdvAsync(JobContext ctx, string? slug)
        => RunGrillPdvScriptAsync(ctx, "run", slug, null);

    /// <summary>
    /// Chama grillflow-csharp/run.ps1 (run | publish | pack | upload) já com o slug, sem menu interativo.
    /// O script valida o slug e grava OrgSlug/FeedUrl no appsettings.json.
    /// </summary>
    public Task<int> RunGrillPdvScriptAsync(JobContext ctx, string action, string? slug, string? version)
    {
        if (string.IsNullOrWhiteSpace(slug) || !FitflowClients.IsValidSlug(slug))
        {
            ctx.WriteLine("Informe o slug do restaurante (ex.: braga).", isError: true);
            return Task.FromResult(1);
        }
        if (action is "publish" or "pack" && !string.IsNullOrWhiteSpace(version) && !System.Text.RegularExpressions.Regex.IsMatch(version, @"^\d+\.\d+\.\d+$"))
        {
            ctx.WriteLine($"Versão inválida '{version}'. Use o formato 1.0.1.", isError: true);
            return Task.FromResult(1);
        }
        if (action == "upload" && !HasGrillUploadToken())
        {
            // O login admin é interativo (usuário/senha) e não pode ser digitado aqui: faça uma vez no terminal.
            ctx.WriteLine("Sem login admin salvo para o upload. Rode uma vez no terminal e informe usuário e senha:", isError: true);
            ctx.WriteLine($"  cd grillflow-csharp; .\\run.ps1 upload -Slug {slug}", isError: true);
            return Task.FromResult(1);
        }

        var script = System.IO.Path.Combine(_paths.GrillflowPdv, "run.ps1");
        var args = $"-NoProfile -ExecutionPolicy Bypass -File \"{script}\" {(action == "run" ? "" : action + " ")}-Slug {slug}";
        if (action is "publish" or "pack" && !string.IsNullOrWhiteSpace(version)) args += $" -Version {version}";
        return ctx.RunProcessAsync("powershell", args, _paths.GrillflowPdv, markActive: action == "run");
    }

    private bool HasGrillUploadToken()
    {
        var state = System.IO.Path.Combine(_paths.GrillflowPdv, ".grillflow-csharp-state.json");
        if (!System.IO.File.Exists(state)) return false;
        try
        {
            using var doc = System.Text.Json.JsonDocument.Parse(System.IO.File.ReadAllText(state));
            return doc.RootElement.TryGetProperty("grill_upload_token", out var t)
                   && t.ValueKind == System.Text.Json.JsonValueKind.String && !string.IsNullOrWhiteSpace(t.GetString());
        }
        catch (System.Text.Json.JsonException) { return false; }
    }

    public Task<int> TestGrillPdvAsync(JobContext ctx)
        => ctx.RunProcessAsync("dotnet", "test", _paths.GrillflowPdv);

    public async Task<int> CheckVpsHealthAsync(JobContext ctx)
    {
        var url = $"{_vpsApiUrl}/health";
        ctx.WriteLine($"Consultando {url}...");
        try
        {
            using var http = _httpFactory.CreateClient();
            http.Timeout = TimeSpan.FromSeconds(8);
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

    public async Task<int> PushBackendCiAsync(JobContext ctx)
    {
        ctx.WriteLine("Verificando status do repositório antes do push para CI...");
        await ctx.RunProcessAsync("git", "branch --show-current", _paths.RootDir);
        await ctx.RunProcessAsync("git", "status -s", _paths.RootDir);
        ctx.WriteLine("Commits locais que serão enviados (origin/main..main):");
        await ctx.RunProcessAsync("git", "log origin/main..main --oneline", _paths.RootDir);
        ctx.WriteLine("Enviando commits locais da branch atual para origin main (dispara deploy automático na VPS)...");
        return await ctx.RunProcessAsync("git", "push origin main", _paths.RootDir);
    }
}
