using System.IO;
using System.Text.Json;
using FgaDashboard.App.Services;

namespace FgaDashboard.App.Services.Actions;

/// <summary>Builds de APK, AAB e Windows.</summary>
public sealed partial class FlutterActions
{
    private async Task<int> RunFilteredBuildAsync(JobContext ctx, ModuleConfig cfg, string arguments)
    {
        var projectDir = Path.Combine(_paths.RootDir, cfg.ProjectSubdir);
        var assetFilter = cfg.AssetFilterName;
        var filter = assetFilter is not null;
        ctx.WriteLine("Compilação incremental: preservando os caches existentes.");
        try
        {
            if (filter && await FilterAssetsAsync(ctx, assetFilter!) != 0) return 1;
            return await ctx.RunProcessAsync("flutter", arguments, projectDir);
        }
        finally
        {
            if (filter)
            {
                var restore = new JobContext(ctx.RootDir, CancellationToken.None, ctx.Write);
                await RestoreAssetsAsync(restore);
            }
        }
    }

    private async Task<string?> ResolveAndroidPlatformAsync(JobContext ctx)
    {
        var device = await ResolveAndroidDeviceAsync(ctx);
        if (device is null) return null;
        var localProperties = Path.Combine(_paths.Frontend, "android", "local.properties");
        var sdk = File.Exists(localProperties) ? File.ReadLines(localProperties)
            .FirstOrDefault(line => line.StartsWith("sdk.dir="))?[8..].Replace("\\\\", "\\").Replace("\\:", ":") : null;
        sdk ??= Environment.GetEnvironmentVariable("ANDROID_HOME") ?? Environment.GetEnvironmentVariable("ANDROID_SDK_ROOT");
        var adb = sdk is null ? "adb" : $"\"{Path.Combine(sdk, "platform-tools", "adb.exe")}\"";
        var abi = await RunCaptureAsync(adb, $"-s {device} shell getprop ro.product.cpu.abi", _paths.Frontend);
        var platform = abi switch { "arm64-v8a" => "android-arm64", "armeabi-v7a" => "android-arm", "x86_64" => "android-x64", _ => null };
        ctx.WriteLine(platform is null ? "Não foi possível identificar a arquitetura do Android. Use Gerar APK local."
            : $"APK rápido para {abi} ({device}).", isError: platform is null);
        return platform;
    }

    public async Task<int> BuildApkAsync(JobContext ctx, ModuleConfig cfg, string moduleId, bool publish = false, bool fast = false, string? slug = null)
    {
        ctx.WriteLine($"Gerando APK do {cfg.AppName}{(slug is not null ? $" ({slug})" : "")}...");
        var platform = fast ? await ResolveAndroidPlatformAsync(ctx) : null;
        if (fast && platform is null) return 1;

        var buildNumber = await GetBuildNumberAsync();
        var flavorArgs = cfg.Flavor is null ? "" : $"--flavor {cfg.Flavor}";
        // Local: só ARM64 (é o único APK copiado para a Área de Trabalho). Publicação OTA mantém
        // ARM32 + ARM64 para atender aparelhos antigos.
        var architectures = fast
            ? $"--target-platform {platform}"
            : publish
                ? "--split-per-abi --target-platform android-arm,android-arm64"
                : "--split-per-abi --target-platform android-arm64";
        var extraDefines = "";
        if (FitflowBackend.IsWhiteLabelProduct(cfg.Key) && !string.IsNullOrWhiteSpace(slug))
        {
            Dictionary<string, string>? backendDefines = null;
            try
            {
                backendDefines = await _fitflowBackend.LoadDefinesAsync(cfg.Key, slug, ctx.Token);
            }
            catch (Exception ex) when (ex is System.Net.Http.HttpRequestException or System.Text.Json.JsonException
                                       or OperationCanceledException)
            {
                ctx.Token.ThrowIfCancellationRequested();
                ctx.WriteLine("Backend indisponível para white-label; usando configuração local.");
            }
            var defines = await FitflowClients.WriteDefinesAsync(_paths, _paths.Frontend, slug, backendDefines);
            extraDefines = $" --dart-define-from-file=\"{defines}\"";
        }
        var noPub = File.Exists(Path.Combine(_paths.Frontend, ".dart_tool", "package_config.json")) ? "--no-pub" : "";
        var args = $"build apk --release {noPub} {architectures} {flavorArgs} -t \"{cfg.Entrypoint}\" --build-number={buildNumber}{extraDefines}".Replace("  ", " ");
        var code = await RunFilteredBuildAsync(ctx, cfg, args);
        if (code != 0)
        {
            ctx.WriteLine("Erro: falha na compilação do APK.", isError: true);
            return code;
        }

        var outputDir = Path.Combine(_paths.RootDir, cfg.ProjectSubdir, "build", "app", "outputs", "flutter-apk");
        var prefix = cfg.Flavor is null ? "app" : $"app-{cfg.Flavor}";
        var apk = Path.Combine(outputDir, fast ? $"{prefix}-release.apk" : $"{prefix}-arm64-v8a-release.apk");
        if (!File.Exists(apk))
        {
            ctx.WriteLine($"APK esperado não encontrado: {apk}", isError: true);
            return 1;
        }
        Directory.CreateDirectory(_paths.DesktopDir);
        var destination = Path.Combine(_paths.DesktopDir, $"{cfg.AppName}{(fast ? "-rapido" : "")}.apk");
        File.Copy(apk, destination, overwrite: true);
        ctx.WriteLine($"APK copiado: {destination}");
        if (!publish) return 0;
        return await _publish.PublishApkOutputsAsync(ctx, outputDir, moduleId, cfg.AppName, cfg.Flavor, null, buildNumber, featured: false) ? 0 : 1;
    }

    public async Task<int> BuildAabAsync(JobContext ctx, ModuleConfig cfg)
    {
        ctx.WriteLine($"Gerando AAB do {cfg.AppName}...");

        var buildNumber = await GetBuildNumberAsync();
        var flavorArgs = cfg.Flavor is null ? "" : $"--flavor {cfg.Flavor}";
        var noPub = File.Exists(Path.Combine(_paths.Frontend, ".dart_tool", "package_config.json")) ? "--no-pub" : "";
        var args = $"build appbundle {noPub} {flavorArgs} -t \"{cfg.Entrypoint}\" --build-number={buildNumber}".Replace("  ", " ");
        var code = await RunFilteredBuildAsync(ctx, cfg, args);
        if (code != 0)
        {
            ctx.WriteLine("Erro: falha na compilação do AAB.", isError: true);
            return code;
        }

        var outputDir = Path.Combine(_paths.Frontend, "build", "app", "outputs", "bundle", $"{cfg.Flavor}Release");
        var aab = Path.Combine(outputDir, $"app-{cfg.Flavor}-release.aab");
        if (!File.Exists(aab))
        {
            ctx.WriteLine("Erro: AAB não encontrado.", isError: true);
            return -1;
        }

        Directory.CreateDirectory(_paths.DesktopDir);
        var dest = Path.Combine(_paths.DesktopDir, $"{cfg.AppName}.aab");
        File.Copy(aab, dest, overwrite: true);
        ctx.WriteLine($"AAB copiado: {dest}");
        return 0;
    }

    public async Task<int> BuildWindowsDesktopAsync(JobContext ctx, ModuleConfig cfg)
    {
        ctx.WriteLine($"Gerando executável Windows do {cfg.AppName}...");

        var buildNumber = await GetBuildNumberAsync();
        var args = $"build windows --release -t \"{cfg.Entrypoint}\" --build-number={buildNumber}";
        var code = await RunFilteredBuildAsync(ctx, cfg, args);
        if (code != 0)
        {
            ctx.WriteLine("Erro: falha na compilação desktop (windows).", isError: true);
            return code;
        }

        var srcDir = Path.Combine(_paths.Frontend, "build", "windows", "x64", "runner", "Release");
        if (!Directory.Exists(srcDir))
        {
            ctx.WriteLine($"Erro: pasta de build não encontrada em {srcDir}.", isError: true);
            return -1;
        }

        var safeName = new string(cfg.AppName.Select(c => char.IsLetterOrDigit(c) || c is '.' or '_' or '-' ? c : '_').ToArray());
        var destDir = Path.Combine(_paths.DesktopDir, $"{safeName}-windows");
        if (Directory.Exists(destDir)) Directory.Delete(destDir, recursive: true);
        CopyDirectory(srcDir, destDir);

        ctx.WriteLine($"App Windows copiado para: {destDir}");
        var exe = Directory.EnumerateFiles(destDir, "*.exe").FirstOrDefault();
        if (exe is not null) ctx.WriteLine($"Executável: {exe}");
        ctx.WriteLine("Distribua a pasta inteira (exe + DLLs).");
        return 0;
    }

    private static void CopyDirectory(string sourceDir, string destDir)
    {
        Directory.CreateDirectory(destDir);
        foreach (var file in Directory.EnumerateFiles(sourceDir))
            File.Copy(file, Path.Combine(destDir, Path.GetFileName(file)), overwrite: true);
        foreach (var dir in Directory.EnumerateDirectories(sourceDir))
            CopyDirectory(dir, Path.Combine(destDir, Path.GetFileName(dir)));
    }
}
