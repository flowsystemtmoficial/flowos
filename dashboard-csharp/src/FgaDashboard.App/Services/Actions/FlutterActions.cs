using System.IO;
using System.Text.Json;
using FgaDashboard.App.Services;

namespace FgaDashboard.App.Services.Actions;

/// <summary>Porta scripts/lib/flutter.sh (run/apk/aab/desktop windows).</summary>
public sealed class FlutterActions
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

    public async Task<int> RunAsync(JobContext ctx, ModuleConfig cfg, string device, string? slug = null)
    {
        var androidDevice = device == "mobile" ? await ResolveAndroidDeviceAsync(ctx) : null;
        if (device == "mobile" && androidDevice is null) return 1;
        var workspace = await FlutterRunWorkspace.PrepareAsync(ctx, _paths, cfg, windows: device == "windows");
        if (workspace is null) return 1;
        var webPort = FlutterRunWorkspace.WebPort(cfg.Key);
        var flavorArg = cfg.RunFlavorArgument(device);
        string targetDevice;
        var isWifiMode = false;
        var extraArgs = "";

        switch (device)
        {
            case "web":
                ctx.WriteLine("Iniciando no navegador PC (com Hot Reload)...");
                targetDevice = "chrome";
                break;
            case "webserver":
                // Sem o Chrome de depuração do Flutter (que às vezes não conecta: "Failed to connect to the
                // web debug service") e sem acumular contextos WebGL. Porta fixa = mesma origem a cada run,
                // então o login e o localStorage do app continuam no seu navegador.
                ctx.WriteLine($"Iniciando servidor local e abrindo no seu navegador (porta {webPort})...");
                targetDevice = "web-server";
                extraArgs = $"--web-port={webPort} --web-hostname=localhost";
                isWifiMode = true;
                break;
            case "wifi":
                ctx.WriteLine("Iniciando servidor para Celular / Wi-Fi (modo standalone)...");
                targetDevice = "web-server";
                extraArgs = "--web-hostname=0.0.0.0 --release";
                isWifiMode = true;
                break;
            case "windows":
                ctx.WriteLine("Iniciando no desktop (Windows)...");
                targetDevice = "windows";
                break;
            case "mobile":
                ctx.WriteLine("Iniciando no mobile (USB)...");
                targetDevice = androidDevice!;
                break;
            default:
                ctx.WriteLine($"Device inválido: {device}", isError: true);
                return -1;
        }

        var browserOpened = false;
        var dicaDepurador = false;
        Action<string>? onLine = null;
        if (device == "web")
        {
            // O depurador do Chrome do Flutter às vezes não conecta (máquina lenta, Chrome pesado, muitos restarts).
            onLine = line =>
            {
                if (dicaDepurador || !line.Contains("web debug service", StringComparison.OrdinalIgnoreCase)) return;
                dicaDepurador = true;
                ctx.WriteLine("\n💡 O depurador não conectou ao Chrome. Pare (■) e rode de novo escolhendo", isError: true);
                ctx.WriteLine("   \"🧭 PC no seu navegador\" — abre no seu Chrome normal, sem depurador, e mantém o login.\n", isError: true);
            };
        }
        if (isWifiMode)
        {
            onLine = line =>
            {
                if (browserOpened) return;
                var match = System.Text.RegularExpressions.Regex.Match(line, @"https?://(localhost|127\.0\.0\.1|0\.0\.0\.0):(?<port>\d+)/?(?!\S)");
                if (match.Success &&
                    !line.Contains("Dart Developer Service", StringComparison.OrdinalIgnoreCase) &&
                    !line.Contains("vmservice", StringComparison.OrdinalIgnoreCase) &&
                    !line.Contains("devtools", StringComparison.OrdinalIgnoreCase))
                {
                    browserOpened = true;
                    var port = match.Groups["port"].Value;
                    var pcUrl = $"http://localhost:{port}";
                    var localIp = GetLocalIpAddress();

                    try
                    {
                        System.Diagnostics.Process.Start(new System.Diagnostics.ProcessStartInfo
                        {
                            FileName = pcUrl,
                            UseShellExecute = true,
                        });
                    }
                    catch (Exception ex)
                    {
                        ctx.WriteLine($"Não foi possível abrir o navegador automaticamente: {ex.Message}");
                    }

                    ctx.WriteLine("\n=======================================================");
                    if (device == "webserver")
                    {
                        ctx.WriteLine($"🧭 Aberto no seu navegador: {pcUrl}");
                        ctx.WriteLine("   ⚡ Reload (r) / ⟲ Restart (R) só funcionam com a aba aberta, visível e conectada.");
                        ctx.WriteLine("   Não atualize (F5) nem troque de aba/minimize antes de usar; se der timeout, pare (■) e rode de novo.");
                        ctx.WriteLine("=======================================================\n");
                        return;
                    }
                    if (!string.IsNullOrEmpty(localIp))
                    {
                        ctx.WriteLine($"📱 Abra no Celular:  http://{localIp}:{port} (no mesmo Wi-Fi)");
                    }
                    ctx.WriteLine($"🌐 Aberto no seu PC:  {pcUrl}");
                    ctx.WriteLine("=======================================================\n");
                }
            };
        }

        var args = $"run --no-pub --report-ready {flavorArg} -d {targetDevice} {extraArgs} -t \"{cfg.Entrypoint}\"".Replace("  ", " ").Trim();
        if (FitflowBackend.IsWhiteLabelProduct(cfg.Key) && slug is not null)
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
                ctx.WriteLine("Backend indisponível para configuração white-label; usando configuração local ou carregamento pelo app.");
            }
            var defines = await FitflowClients.WriteDefinesAsync(_paths, workspace, slug, backendDefines);
            args += $" --dart-define-from-file=\"{defines}\"";
            ctx.WriteLine($"{(cfg.Key == "fitflow" ? "Academia" : "Cliente")} selecionado: {slug}");
        }

        if (device == "webserver" && !EnsurePortFree(ctx, webPort)) return 1;

        var hot = new HotOpTracker();
        var watchdogGeneration = 0;
        void OnHotLine(string line)
        {
            switch (hot.Feed(line))
            {
                case HotOpResult.Started:
                    ctx.SetStdinReady(false);
                    var generation = ++watchdogGeneration;
                    if (device == "webserver") _ = WatchHotOpAsync(generation);
                    break;
                case HotOpResult.Succeeded:
                    watchdogGeneration++;
                    ctx.WriteLine($"[dashboard] ✓ {hot.Operation} concluído em {HotOpTracker.FormatDuration(hot.LastDuration)}.");
                    break;
                case HotOpResult.Failed:
                    watchdogGeneration++;
                    ctx.WriteLine($"[dashboard] ✗ {hot.Operation} falhou após {HotOpTracker.FormatDuration(hot.LastDuration)}.", isError: true);
                    if (hot.TimedOut && device == "webserver")
                    {
                        ctx.WriteLine("\n💡 O restart expirou: a aba do navegador não respondeu ao Flutter (0 respostas).", isError: true);
                        ctx.WriteLine("   Causa comum: aba fechada, atualizada (F5), em segundo plano ou travada. O Flutter encerra", isError: true);
                        ctx.WriteLine("   nesse caso; o dashboard vai relançar sozinho.\n", isError: true);
                    }
                    break;
            }
        }

        // Avisa antes do timeout de 15s do Flutter: a aba provavelmente não está respondendo.
        async Task WatchHotOpAsync(int generation)
        {
            try { await Task.Delay(TimeSpan.FromSeconds(8), ctx.Token); }
            catch (OperationCanceledException) { return; }
            if (generation != watchdogGeneration || !hot.InProgress) return;
            ctx.WriteLine($"[dashboard] ⚠ {hot.Operation} sem resposta há {(int)hot.Elapsed.TotalSeconds}s. A aba do navegador está aberta, visível e sem F5?", isError: true);
        }

        // No modo webserver, se o restart expirar o Flutter encerra com erro: relança sozinho.
        var maxAttempts = device == "webserver" ? FlutterRunPolicy.MaxWebserverAttempts : 1;
        var exit = 0;
        for (var attempt = 1; attempt <= maxAttempts; attempt++)
        {
            hot.Reset();
            exit = await ctx.RunProcessAsync(
                "flutter", args,
                workspace, markActive: true, onOutputLine: line =>
                {
                    if (device != "wifi")
                    {
                        if (line.Contains("Flutter run key commands.", StringComparison.Ordinal) || line.Trim() == "ready")
                            ctx.SetStdinReady(true);
                        OnHotLine(line);
                    }
                    onLine?.Invoke(line);
                });

            if (!FlutterRunPolicy.ShouldRelaunch(exit, hot.TimedOut, attempt, maxAttempts, ctx.Token.IsCancellationRequested))
                break;

            ctx.SetStdinReady(false);
            browserOpened = false; // reabre a aba: a anterior perdeu a conexão com o depurador
            ctx.WriteLine($"\n🔄 Relançando o frontend automaticamente (tentativa {attempt + 1}/{maxAttempts}). Feche a aba antiga do navegador.\n");
            if (!EnsurePortFree(ctx, webPort)) return 1;
        }
        return exit;
    }

    /// <summary>Garante que a porta fixa do produto está livre: encerra servidor Dart antigo, recusa se for outro programa.</summary>
    private static bool EnsurePortFree(JobContext ctx, int port)
    {
        foreach (var owner in PortInspector.FindOwners([port]))
        {
            if (PortInspector.IsOrphanCandidate(owner.ProcessName))
            {
                ctx.WriteLine($"Porta {port} ocupada por um servidor Dart antigo ({owner.ProcessName}, PID {owner.Pid}). Encerrando...");
                PortInspector.KillTree(owner.Pid);
                continue;
            }
            ctx.WriteLine($"A porta {port} já está em uso por \"{owner.ProcessName ?? "processo desconhecido"}\" (PID {owner.Pid}). " +
                          "Feche esse programa e rode de novo.", isError: true);
            return false;
        }
        return true;
    }


    private static string? GetLocalIpAddress()
    {
        try
        {
            using var socket = new System.Net.Sockets.Socket(
                System.Net.Sockets.AddressFamily.InterNetwork,
                System.Net.Sockets.SocketType.Dgram, 0);
            socket.Connect("8.8.8.8", 65530);
            return ((System.Net.IPEndPoint)socket.LocalEndPoint!).Address.ToString();
        }
        catch
        {
            return null;
        }
    }

    private async Task<string?> ResolveAndroidDeviceAsync(JobContext ctx)
    {
        ctx.WriteLine("Procurando Android conectado por USB...");
        var json = await RunCaptureAsync("flutter", "devices --machine --device-connection attached", _paths.Frontend);
        try
        {
            using var doc = JsonDocument.Parse(json ?? "[]");
            var devices = new List<string>();
            foreach (var dev in doc.RootElement.EnumerateArray())
            {
                var id = dev.TryGetProperty("id", out var idEl) ? idEl.GetString() : null;
                var platform = dev.TryGetProperty("targetPlatform", out var pEl) ? pEl.GetString() : null;
                if (id is null || platform is null || !platform.StartsWith("android", StringComparison.OrdinalIgnoreCase)) continue;
                if (dev.TryGetProperty("emulator", out var emulator) && emulator.ValueKind == JsonValueKind.True) continue;
                if (dev.TryGetProperty("isSupported", out var supported) && supported.ValueKind == JsonValueKind.False) continue;
                if (!System.Text.RegularExpressions.Regex.IsMatch(id, @"\A[a-zA-Z0-9._:-]+\z")) continue;
                devices.Add(id);
            }
            if (devices.Count == 1) return devices[0];
            if (devices.Count > 1)
            {
                ctx.WriteLine("Mais de um Android conectado. Deixe apenas o dispositivo USB desejado conectado e tente novamente.", isError: true);
                return null;
            }
        }
        catch (JsonException)
        {
            ctx.WriteLine("Não foi possível ler a lista de dispositivos do Flutter.", isError: true);
        }
        ctx.WriteLine("Nenhum Android USB disponível. Conecte um cabo de dados, ative a Depuração USB nas opções do desenvolvedor e autorize este computador no celular. Depois tente novamente.", isError: true);
        return null;
    }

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
