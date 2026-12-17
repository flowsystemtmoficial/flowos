using System.IO;
using System.Text.Json;
using FgaDashboard.App.Services;

namespace FgaDashboard.App.Services.Actions;

/// <summary>Porta scripts/lib/flutter.sh (run/apk/aab/desktop windows).</summary>
public sealed partial class FlutterActions
{
    private readonly AppPaths _paths;
    private readonly PublishService _publish;
    private readonly FitflowBackend _fitflowBackend;

    public FlutterActions(AppPaths paths, PublishService publish, FitflowBackend fitflowBackend)
    {
        _paths = paths;
        _publish = publish;
        _fitflowBackend = fitflowBackend;
    }

    private async Task<string> GetBuildNumberAsync()
    {
        // git rev-list --count HEAD (flutter.sh:148) — silencioso, igual ao bash
        // (`2>/dev/null || echo "3"`); se git não estiver disponível, cai no default "3".
        return await RunCaptureAsync("git", "rev-list --count HEAD", _paths.RootDir) ?? "3";
    }

    private static async Task<string?> RunCaptureAsync(string exe, string args, string workDir)
    {
        try
        {
            var psi = new System.Diagnostics.ProcessStartInfo
            {
                FileName = "cmd.exe",
                WorkingDirectory = workDir,
                UseShellExecute = false,
                CreateNoWindow = true,
                RedirectStandardOutput = true,
                RedirectStandardError = true,
            };
            psi.Arguments = $"/d /c {exe} {args}";
            using var p = System.Diagnostics.Process.Start(psi);
            if (p is null) return null;
            var error = p.StandardError.ReadToEndAsync();
            var output = await p.StandardOutput.ReadToEndAsync();
            await p.WaitForExitAsync();
            await error;
            var trimmed = output.Trim();
            return p.ExitCode == 0 && trimmed.Length > 0 ? trimmed : null;
        }
        catch
        {
            return null;
        }
    }

    private async Task CleanAsync(JobContext ctx)
    {
        DeployStamps.Clear(); // força o próximo "Deploy tudo" a rebuildar todos os produtos
        ctx.WriteLine("Limpando cache do Flutter (flutter clean)...");
        await ctx.RunProcessAsync("flutter", "clean", _paths.Frontend);
        ctx.WriteLine("Restaurando dependências (flutter pub get)...");
        await ctx.RunProcessAsync("flutter", "pub get", _paths.Frontend);
    }

    public Task<int> CleanWorkspacesAsync(JobContext ctx)
    {
        var dirs = new[]
        {
            Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "fga", "runs"),
            Path.Combine(_paths.RootDir, "dashboard-csharp", "obj", "flutter-runs"),
        };
        foreach (var dir in dirs)
        {
            if (Directory.Exists(dir))
            {
                ctx.WriteLine($"Removendo workspace temporário: {dir}");
                try
                {
                    Directory.Delete(dir, recursive: true);
                }
                catch (Exception ex)
                {
                    ctx.WriteLine($"Aviso ao limpar {dir}: {ex.Message}");
                }
            }
        }
        ctx.WriteLine("Workspaces temporários limpos.");
        return Task.FromResult(0);
    }

    public async Task<int> PubGetAsync(JobContext ctx)
    {
        ctx.WriteLine("Baixando/atualizando dependências do frontend...");
        return await ctx.RunProcessAsync("flutter", "pub get", _paths.Frontend);
    }

    /// <summary>flutter clean + pub get — resolve build "preso", asset novo que não aparece, cache corrompido.</summary>
    public async Task<int> CleanAndPubGetAsync(JobContext ctx)
    {
        await CleanAsync(ctx);
        ctx.WriteLine("Pronto. Rode o app de novo (asset novo só entra num run do zero, não com hot reload).");
        return 0;
    }

    public async Task<int> AnalyzeAsync(JobContext ctx)
    {
        ctx.WriteLine("Analisando o código do frontend (flutter analyze)...");
        var code = await ctx.RunProcessAsync("flutter", "analyze", _paths.Frontend);
        ctx.WriteLine(code == 0 ? "✓ Nenhum problema encontrado." : "Há avisos/erros acima (o código de saída do analyze é ≠ 0 quando existe qualquer aviso).");
        return code;
    }

    private Task<int> FilterAssetsAsync(JobContext ctx, string flavor) =>
        ctx.RunProcessAsync("node", $"scripts/filter_assets.js {flavor}", _paths.Frontend, echoCommand: false);

    private Task RestoreAssetsAsync(JobContext ctx) =>
        ctx.RunProcessAsync("node", "scripts/filter_assets.js restore", _paths.Frontend, echoCommand: false);
}
