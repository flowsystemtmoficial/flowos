using GrillFlow.Core.Api;
using GrillFlow.Core.Logging;

namespace GrillFlow.Core.Telemetry;

/// <summary>
/// Manda ao servidor a versão instalada deste PC (heartbeat) e os WARN/ERROR do <see cref="AppLog"/>,
/// para a tela Growth Restaurante PDV do Triforce. Só envia com sessão ativa (o servidor identifica o
/// restaurante pelo token) e nunca interrompe o app: qualquer falha deixa os registros na fila para depois.
/// Não envia dados de venda ou de cliente: só mensagem, origem e pilha de chamadas do erro.
/// </summary>
public sealed class TelemetryService
{
    public const string SourceName = "Telemetry";
    public const int BatchSize = 50;
    public static readonly TimeSpan Interval = TimeSpan.FromMinutes(15);

    private readonly Func<string, object, CancellationToken, Task> _send;
    private readonly TelemetrySpool _spool;
    private readonly Func<string> _deviceId;
    private readonly Func<string?> _appVersion;
    private readonly SemaphoreSlim _gate = new(1, 1);
    private int _started;

    public TelemetryService(
        Func<string, object, CancellationToken, Task> send,
        TelemetrySpool spool,
        Func<string> deviceId,
        Func<string?> appVersion)
    {
        _send = send;
        _spool = spool;
        _deviceId = deviceId;
        _appVersion = appVersion;
    }

    /// <summary>Liga a captura de erros e o envio periódico. Chamar uma vez, depois de a janela abrir.</summary>
    public void Start(CancellationToken ct = default)
    {
        if (Interlocked.Exchange(ref _started, 1) == 1) return;
        AppLog.EntryWritten += OnEntry;
        _ = Task.Run(() => LoopAsync(ct), ct);
    }

    public void OnEntry(string level, string source, string message, Exception? ex)
    {
        // INFO fica só no arquivo; erros da própria telemetria não entram na fila (evita laço).
        if (level == "INFO" || source == SourceName) return;
        _spool.Enqueue(new TelemetryEntry(level, source, message, ex?.ToString(), DateTimeOffset.UtcNow));
    }

    private async Task LoopAsync(CancellationToken ct)
    {
        try
        {
            // Dá tempo ao login e ao primeiro sync antes do primeiro envio.
            await Task.Delay(TimeSpan.FromSeconds(20), ct).ConfigureAwait(false);
            while (!ct.IsCancellationRequested)
            {
                await FlushAsync(ct).ConfigureAwait(false);
                await Task.Delay(Interval, ct).ConfigureAwait(false);
            }
        }
        catch (OperationCanceledException)
        {
            // app fechando
        }
    }

    /// <summary>Envia heartbeat e um lote de registros. Devolve false se não deu (sem rede, sem login, servidor fora).</summary>
    public async Task<bool> FlushAsync(CancellationToken ct = default)
    {
        if (!await _gate.WaitAsync(0, ct).ConfigureAwait(false)) return false;
        try
        {
            var deviceId = _deviceId();
            var version = _appVersion();

            await _send("grill:pdvHeartbeat", new
            {
                deviceId,
                appVersion = version,
                machineName = Environment.MachineName,
                os = System.Runtime.InteropServices.RuntimeInformation.OSDescription,
            }, ct).ConfigureAwait(false);

            var batch = _spool.Peek(BatchSize);
            if (batch.Count == 0) return true;

            try
            {
                await _send("grill:pdvReportErrors", new
                {
                    deviceId,
                    appVersion = version,
                    entries = batch.Select(e => new
                    {
                        level = e.Level,
                        source = e.Source,
                        message = e.Message,
                        stack = e.Stack,
                        occurredAt = e.OccurredAt.ToString("o"),
                    }).ToArray(),
                }, ct).ConfigureAwait(false);
            }
            catch (ConvexApiException ex) when (IsPermanentRejection(ex.StatusCode))
            {
                // O servidor recusou este lote de vez (ex.: payload inválido): descarta para não travar a fila.
                _spool.Discard(batch.Count);
                AppLog.Info(SourceName, $"Lote de {batch.Count} registros recusado pelo servidor ({ex.StatusCode}); descartado.");
                return false;
            }

            _spool.Discard(batch.Count);
            return true;
        }
        catch (OperationCanceledException)
        {
            return false;
        }
        catch (Exception ex)
        {
            AppLog.Info(SourceName, $"Envio adiado: {ex.Message}");
            return false;
        }
        finally
        {
            _gate.Release();
        }
    }

    /// <summary>4xx que não adianta repetir. 401 (sessão), 408 e 429 voltam a ser tentados depois.</summary>
    public static bool IsPermanentRejection(int status) => status is >= 400 and < 500 and not 401 and not 408 and not 429;
}
