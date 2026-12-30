using FgaDashboard.App.Models;
using FgaDashboard.App.Services.Actions;

namespace FgaDashboard.App.Services;

/// <summary>Traduz (módulo, ação) num corpo de job de fato — porta o switch de run_cli_mode em scripts/lib/cli.sh:210-373.</summary>
public sealed class ActionDispatcher
{
    private readonly FlutterActions _flutter;
    private readonly VercelActions _vercel;
    private readonly AppPaths _paths;
    private readonly ServerActions _server;
    private readonly CloudBuildActions _cloud;

    public ActionDispatcher(FlutterActions flutter, VercelActions vercel, ServerActions server, CloudBuildActions cloud, AppPaths paths)
    {
        _flutter = flutter;
        _vercel = vercel;
        _server = server;
        _cloud = cloud;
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
                "dev" => _server.RunDevAsync,
                "install" => ctx => ctx.RunProcessAsync("npm", "install", _paths.Servidor),
                "vps-health" => _server.CheckVpsHealthAsync,
                "git-push-ci" => _server.PushBackendCiAsync,
                _ => throw new InvalidOperationException($"Ação inválida para o backend: {actionKey}"),
            };
        }

        if (moduleKey == "grillflow-pdv")
        {
            return actionKey switch
            {
                "run" => ctx => _server.RunGrillPdvAsync(ctx, slug),
                // O dashboard guarda a versão no campo "device" (aparece no histórico como "· 1.0.1").
                "publish" or "pack" or "upload" => ctx => _server.RunGrillPdvScriptAsync(ctx, actionKey, slug, device),
                "test" => _server.TestGrillPdvAsync,
                _ => throw new InvalidOperationException($"Ação inválida para o PDV GrillFlow: {actionKey}"),
            };
        }

        if (moduleKey == "imobgrowth" && actionKey == "web")
            return ctx => _vercel.RunPaginaDevAsync(ctx, slug, "/painel/login");

        if (moduleKey == "pagina")
        {
            return actionKey switch
            {
                "dev" => ctx => _vercel.RunPaginaDevAsync(ctx),
                "dev-clean" => ctx => _vercel.RunPaginaDevAsync(ctx, clean: true),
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
            "apk-cloud" => ctx => _cloud.TriggerApkBuildAsync(ctx, moduleKey, slug),
            "cloud-builds" => ctx => _cloud.CheckBuildsAsync(ctx, moduleKey),
            "aab" => ctx => _flutter.BuildAabAsync(ctx, cfg),
            "windows" => ctx => _flutter.BuildWindowsDesktopAsync(ctx, cfg),
            _ => throw new InvalidOperationException($"Ação ainda não portada: {moduleKey} {actionKey} (fase 2)"),
        };
    }
}
