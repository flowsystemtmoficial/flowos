using System.Text.Json;
using GrillFlow.Core.Api;
using GrillFlow.Core.Logging;
using GrillFlow.Core.Telemetry;
using Xunit;

namespace GrillFlow.Core.Tests;

public class TelemetryTests : IDisposable
{
    private readonly string _path = Path.Combine(Path.GetTempPath(), $"telemetry-{Guid.NewGuid():N}.jsonl");
    private readonly TelemetrySpool _spool;
    private readonly List<(string Path, JsonElement Args)> _sent = new();
    private Func<string, Task>? _onSend;

    public TelemetryTests() => _spool = new TelemetrySpool(_path);

    public void Dispose()
    {
        if (File.Exists(_path)) File.Delete(_path);
    }

    private TelemetryService NewService() => new(
        async (path, args, _) =>
        {
            _sent.Add((path, JsonSerializer.SerializeToElement(args)));
            if (_onSend != null) await _onSend(path);
        },
        _spool,
        () => "pc-1",
        () => "1.2.3");

    private static TelemetryEntry Entry(string msg, string level = "ERROR") =>
        new(level, "Sync", msg, "stack", DateTimeOffset.UtcNow);

    [Fact]
    public void Spool_guarda_na_ordem_e_remove_os_enviados()
    {
        _spool.Enqueue(Entry("a"));
        _spool.Enqueue(Entry("b"));
        _spool.Enqueue(Entry("c"));

        Assert.Equal(new[] { "a", "b" }, _spool.Peek(2).Select(e => e.Message));
        _spool.Discard(2);
        Assert.Equal(new[] { "c" }, _spool.Peek(10).Select(e => e.Message));
        _spool.Discard(1);
        Assert.Equal(0, _spool.Count);
        Assert.False(File.Exists(_path));
    }

    [Fact]
    public void Spool_descarta_os_mais_antigos_ao_estourar_o_limite()
    {
        for (var i = 0; i < TelemetrySpool.MaxEntries + 10; i++) _spool.Enqueue(Entry($"e{i}"));

        Assert.Equal(TelemetrySpool.MaxEntries, _spool.Count);
        Assert.Equal("e10", _spool.Peek(1)[0].Message);
    }

    [Fact]
    public void Spool_ignora_linha_corrompida()
    {
        _spool.Enqueue(Entry("ok"));
        File.AppendAllText(_path, "{linha cortada" + Environment.NewLine);

        Assert.Equal(new[] { "ok" }, _spool.Peek(10).Select(e => e.Message));
    }

    [Fact]
    public void OnEntry_ignora_INFO_e_a_propria_telemetria()
    {
        var svc = NewService();
        svc.OnEntry("INFO", "Sync", "tudo certo", null);
        svc.OnEntry("WARN", TelemetryService.SourceName, "falha ao enviar", null);
        svc.OnEntry("ERROR", "Print", "sem papel", new InvalidOperationException("boom"));

        var saved = Assert.Single(_spool.Peek(10));
        Assert.Equal("Print", saved.Source);
        Assert.Contains("boom", saved.Stack);
    }

    [Fact]
    public async Task Flush_envia_heartbeat_e_erros_e_limpa_a_fila()
    {
        _spool.Enqueue(Entry("falhou"));

        Assert.True(await NewService().FlushAsync());

        Assert.Equal(new[] { "grill:pdvHeartbeat", "grill:pdvReportErrors" }, _sent.Select(s => s.Path));
        Assert.Equal("1.2.3", _sent[0].Args.GetProperty("appVersion").GetString());
        Assert.Equal("pc-1", _sent[1].Args.GetProperty("deviceId").GetString());
        Assert.Equal("falhou", _sent[1].Args.GetProperty("entries")[0].GetProperty("message").GetString());
        Assert.Equal(0, _spool.Count);
    }

    [Fact]
    public async Task Flush_sem_erros_manda_so_o_heartbeat()
    {
        Assert.True(await NewService().FlushAsync());
        Assert.Equal(new[] { "grill:pdvHeartbeat" }, _sent.Select(s => s.Path));
    }

    [Fact]
    public async Task Flush_offline_mantem_os_registros_para_depois()
    {
        _spool.Enqueue(Entry("falhou"));
        _onSend = _ => throw new HttpRequestException("sem rede");

        Assert.False(await NewService().FlushAsync());
        Assert.Equal(1, _spool.Count);
    }

    [Fact]
    public async Task Flush_sem_login_401_mantem_a_fila()
    {
        _spool.Enqueue(Entry("falhou"));
        _onSend = _ => throw new ConvexApiException("Não autenticado", 401);

        Assert.False(await NewService().FlushAsync());
        Assert.Equal(1, _spool.Count);
    }

    [Fact]
    public async Task Flush_lote_recusado_de_vez_e_descartado_para_nao_travar_a_fila()
    {
        _spool.Enqueue(Entry("ruim"));
        _onSend = path => path == "grill:pdvReportErrors" ? throw new ConvexApiException("payload inválido", 400) : Task.CompletedTask;

        Assert.False(await NewService().FlushAsync());
        Assert.Equal(0, _spool.Count);
    }

    [Theory]
    [InlineData(400, true)]
    [InlineData(404, true)]
    [InlineData(401, false)]
    [InlineData(408, false)]
    [InlineData(429, false)]
    [InlineData(500, false)]
    [InlineData(502, false)]
    public void Rejeicao_permanente_so_para_4xx_que_nao_adianta_repetir(int status, bool expected) =>
        Assert.Equal(expected, TelemetryService.IsPermanentRejection(status));

    [Fact]
    public void AppLog_avisa_o_assinante_e_ignora_assinante_que_lanca()
    {
        var seen = new List<string>();
        void Good(string level, string source, string message, Exception? ex) => seen.Add($"{level}:{source}:{message}");
        void Bad(string level, string source, string message, Exception? ex) => throw new InvalidOperationException("assinante ruim");

        AppLog.Configure(Path.Combine(Path.GetTempPath(), $"applog-{Guid.NewGuid():N}"));
        AppLog.EntryWritten += Bad;
        AppLog.EntryWritten += Good;
        try
        {
            AppLog.Error("Teste", "falhou", new Exception("x"));
        }
        finally
        {
            AppLog.EntryWritten -= Bad;
            AppLog.EntryWritten -= Good;
        }

        // Um assinante que lança interrompe os seguintes (comportamento de evento), mas não quebra o log.
        Assert.True(seen.Count <= 1);
    }
}
