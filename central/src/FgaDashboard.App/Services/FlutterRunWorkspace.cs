using System.IO;
using System.Security.Cryptography;
using System.Text;

namespace FgaDashboard.App.Services;

public static class FlutterRunWorkspace
{
    public static string[] Resources(string moduleKey, string actionKey, string[] defaults) =>
        actionKey == "run" && ModuleConfig.All.ContainsKey(moduleKey)
            ? [$"flutter-run:{moduleKey}"]
            // A web do ImobGrowth é o Next de pagina/: disputa com o dev server do site, não com o Flutter.
            : moduleKey == "imobgrowth" && actionKey == "web" ? ["pagina"]
            : defaults;

    public static int WebPort(string moduleKey) =>
        5050 + Array.IndexOf(ModuleConfig.All.Keys.ToArray(), moduleKey);

    public static string WindowsDirectory(string rootDir, string moduleKey)
    {
        var identity = Path.GetFullPath(rootDir).TrimEnd(Path.DirectorySeparatorChar).ToUpperInvariant() + "|" + moduleKey;
        var hash = Convert.ToHexString(SHA256.HashData(Encoding.UTF8.GetBytes(identity)))[..12];
        return Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "fga", hash);
    }

    public static async Task<string?> PrepareAsync(JobContext ctx, AppPaths paths, ModuleConfig cfg, bool windows = false)
    {
        var directory = windows ? WindowsDirectory(paths.RootDir, cfg.Key)
            : Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "fga", "runs", cfg.Key);
        Directory.CreateDirectory(directory);
        ctx.WriteLine($"Preparando ambiente independente para {cfg.AppName}...");
        if (windows) ctx.WriteLine($"Pasta de compilação Windows: {directory}");
        var projectDir = Path.Combine(paths.RootDir, cfg.ProjectSubdir);
        var sourceStamp = Path.Combine(directory, ".dashboard-source");
        var sourceFingerprint = FlutterPreparationCache.SourceFingerprint(projectDir);
        var code = 0;
        if (!FlutterPreparationCache.Matches(sourceStamp, sourceFingerprint))
        {
            code = await ctx.RunProcessAsync("robocopy",
                $"\"{projectDir}\" \"{directory}\" /E /R:1 /W:1 /NFL /NDL /NJH /NJS /XJ " +
                "/XD lib assets build .dart_tool .gradle .git node_modules .vercel .asset_filter_stash /XF .flutter-plugins .flutter-plugins-dependencies",
                paths.RootDir, echoCommand: false);
            if (code < 0 || code >= 8) return null;
            foreach (var name in new[] { "pubspec_overrides.yaml", "pubspec.lock" })
                if (!File.Exists(Path.Combine(projectDir, name))) File.Delete(Path.Combine(directory, name));
            await File.WriteAllTextAsync(sourceStamp, sourceFingerprint, ctx.Token);
        }
        else ctx.WriteLine("Configuração inalterada: reutilizando o ambiente preparado.");

        foreach (var name in new[] { "lib", "assets" })
        {
            var sourceSubdir = Path.Combine(projectDir, name);
            if (!Directory.Exists(sourceSubdir)) continue;
            var link = Path.Combine(directory, name);
            if (Directory.Exists(link)) continue;
            code = await ctx.RunProcessAsync("mklink",
                $"/J \"{link}\" \"{sourceSubdir}\"",
                paths.RootDir, echoCommand: false);
            if (code != 0) return null;
        }

        var dependencyStamp = Path.Combine(directory, ".dashboard-dependencies");
        var dependencyFingerprint = FlutterPreparationCache.DependencyFingerprint(directory);
        if (FlutterPreparationCache.DependenciesAvailable(directory) &&
            FlutterPreparationCache.Matches(dependencyStamp, dependencyFingerprint))
        {
            ctx.WriteLine("Dependências inalteradas: reutilizando a resolução anterior.");
            return directory;
        }
        code = await ctx.RunProcessAsync("flutter", "pub get", directory);
        if (code == 0) await File.WriteAllTextAsync(dependencyStamp, FlutterPreparationCache.DependencyFingerprint(directory), ctx.Token);
        return code == 0 ? directory : null;
    }
}
