using System.Diagnostics;
using System.Net.Http;
using Microsoft.Extensions.Configuration;

namespace FgaDashboard.App.Services.Actions;

/// <summary>Builds de APK na nuvem (GitHub Actions) para os produtos white-label.</summary>
public sealed class CloudBuildActions
{
    private readonly AppPaths _paths;
    private readonly IHttpClientFactory _httpFactory;
    private readonly string _githubRepo;

    public CloudBuildActions(AppPaths paths, IHttpClientFactory httpFactory, IConfiguration config)
    {
        _paths = paths;
        _httpFactory = httpFactory;
        _githubRepo = config["GitHub:Repo"] ?? "flowsystemtmoficial/flowos";
    }

    /// <summary>Workflow de APK na nuvem de cada produto white-label.</summary>
    private static string CloudWorkflow(string moduleKey) =>
        moduleKey == "imobgrowth" ? "build-imobgrowth-apk.yml" : "build-fitflow-apk.yml";

    public async Task<int> TriggerApkBuildAsync(JobContext ctx, string moduleKey, string? clientSlug)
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
                FileName = $"https://github.com/{_githubRepo}/actions/workflows/{workflow}",
                UseShellExecute = true,
            });
        }
        catch (Exception ex)
        {
            ctx.WriteLine($"Não foi possível abrir o navegador: {ex.Message}", isError: true);
        }
        return code;
    }

    public async Task<int> CheckBuildsAsync(JobContext ctx, string moduleKey)
    {
        var url = $"https://api.github.com/repos/{_githubRepo}/actions/workflows/{CloudWorkflow(moduleKey)}/runs?per_page=6";
        ctx.WriteLine("Consultando builds recentes no GitHub Actions...");
        try
        {
            using var http = _httpFactory.CreateClient();
            http.Timeout = TimeSpan.FromSeconds(10);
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
