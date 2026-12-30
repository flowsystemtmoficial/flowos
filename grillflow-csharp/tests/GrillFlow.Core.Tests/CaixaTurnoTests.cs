using GrillFlow.Core.Config;
using GrillFlow.Core.Logging;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;
using GrillFlow.Offline;
using Microsoft.Data.Sqlite;
using Microsoft.Extensions.Options;
using Xunit;

namespace GrillFlow.Core.Tests;

/// <summary>Caixa depois de fechar o PDV à força, segundo caixa, fechamento com mesa e valor de abertura.</summary>
public class CaixaTurnoTests : IDisposable
{
    private readonly string _path = Path.Combine(Path.GetTempPath(), $"grill-caixa-{Guid.NewGuid():N}.db");
    private readonly List<LocalDatabase> _opened = [];

    public CaixaTurnoTests() => AppLog.Configure(Path.Combine(Path.GetTempPath(), "grill-test-logs"));

    public void Dispose()
    {
        foreach (var db in _opened) db.Dispose();
        SqliteConnection.ClearAllPools();
        try { File.Delete(_path); } catch { }
    }

    /// <summary>Cada chamada é um "PDV recém-aberto" sobre o mesmo arquivo, sem fechar o anterior.</summary>
    private (SyncEngine Engine, LocalDatabase Db) Start()
    {
        var db = new LocalDatabase(_path);
        _opened.Add(db);
        return (new SyncEngine(db, null!, Options.Create(new OfflineOptions { DeviceId = "dev-1" })), db);
    }

    private static object Opening(decimal value) =>
        new { id = "0f8fad5b-d9cb-469f-a165-70867728950e", openingBalance = value, openedAt = 1_800_000_000_000L, openedBy = "marcio@bragas" };

    [Fact]
    public async Task Offline_Opening_Survives_Restart_With_Same_Value()
    {
        var (engine, _) = Start();
        Func<CancellationToken, Task> offline = _ => throw new HttpRequestException("sem rede");
        await engine.ExecuteOrEnqueueAsync("grill:abrirCaixa", Opening(140.50m), offline);
        await engine.ExecuteOrEnqueueAsync("grill:caixa:suprimento", new { amount = 20m }, offline);
        await engine.ExecuteOrEnqueueAsync("grill:caixa:sangria", new { amount = 10m }, offline);

        var caixa = Start().Engine.GetCachedCaixa();

        Assert.True(caixa!.IsOpen);
        Assert.Equal(150.50m, caixa.CurrentBalance);
        Assert.Equal("0f8fad5b-d9cb-469f-a165-70867728950e", caixa.Id);
        Assert.NotNull(CaixaRules.OpenBlocker(caixa));
    }

    [Fact]
    public async Task Empty_Server_Answer_Does_Not_Erase_Queued_Opening()
    {
        var (engine, _) = Start();
        await engine.ExecuteOrEnqueueAsync("grill:abrirCaixa", Opening(100m), _ => throw new HttpRequestException("sem rede"));

        Assert.True(engine.ResolveCaixa(null)!.IsOpen);
    }

    [Fact]
    public void Caixa_Read_From_Server_Is_Saved_To_Disk()
    {
        Start().Engine.ResolveCaixa(new CaixaSession { Id = "c1", Status = "aberto", CurrentBalance = 140.50m });

        Assert.Equal(140.50m, Start().Engine.GetCachedCaixa()!.CurrentBalance);
    }

    [Fact]
    public void Closing_Is_Blocked_By_Table_In_Use()
    {
        var tables = new[]
        {
            new GrillTable { TableNumber = 1, Status = "livre" },
            new GrillTable { TableNumber = 7, Status = "ocupada" },
            new GrillTable { TableNumber = 3, Status = "fechando" },
        };

        var message = CaixaRules.CloseBlocker(tables, []);

        Assert.Contains("as mesas 3, 7", message);
        Assert.Null(CaixaRules.CloseBlocker([tables[0]], []));
    }

    [Fact]
    public void Opening_Requires_A_Value_And_Shows_Difference()
    {
        Assert.NotNull(CaixaOpeningDraft.Validate("", null, out _));
        Assert.Null(CaixaOpeningDraft.Validate("0", null, out var zero));
        Assert.Equal(0m, zero!.Balance);
        Assert.Contains("-R$", CaixaOpeningDraft.DifferenceText("100,00", 140.50m));
        Assert.Null(CaixaOpeningDraft.DifferenceText("140,50", 140.50m));
    }

    [Fact]
    public void Last_Caixa_Value_Is_The_Counted_Cash()
    {
        var caixa = new CaixaSession { CurrentBalance = 140.50m, ClosingCounted = [new("Dinheiro", 120m)] };

        Assert.Equal(120m, caixa.DrawerBalance);
    }
}
