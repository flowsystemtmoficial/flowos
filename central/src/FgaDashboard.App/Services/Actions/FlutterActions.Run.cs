using System.IO;
using System.Text.Json;
using FgaDashboard.App.Services;

namespace FgaDashboard.App.Services.Actions;

/// <summary>Execução do frontend (flutter run) e resolução de dispositivos.</summary>
public sealed partial class FlutterActions
{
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
        var runClock = System.Diagnostics.Stopwatch.StartNew(); // reiniciado a cada tentativa; mede a compilação até servir o app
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
                    ctx.WriteLine($"[tempo] flutter run até servir o app: {runClock.Elapsed.TotalSeconds:F1}s");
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
        var restartHintShown = false;
        void OnHotLine(string line)
        {
            // Limitação normal do hot reload (const/campos/enums/estáticos): não é falha do ambiente.
            if (!restartHintShown && line.Contains("Hot reload rejected due to unsupported changes", StringComparison.OrdinalIgnoreCase))
            {
                restartHintShown = true;
                ctx.WriteLine("[dashboard] 💡 Mudança incompatível com hot reload (ex.: campos de classe const). Use Restart (R), não é problema da aba.");
            }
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
            restartHintShown = false;
            runClock.Restart();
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
}
