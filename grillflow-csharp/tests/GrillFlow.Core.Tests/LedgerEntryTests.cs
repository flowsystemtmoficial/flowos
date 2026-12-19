using System.Text.Json;
using GrillFlow.Core.Models;
using Xunit;

namespace GrillFlow.Core.Tests;

public sealed class LedgerEntryTests
{
    [Fact]
    public void Maps_server_json_and_formats()
    {
        const string json = """
        {"income":100,"expense":40.5,"balance":59.5,"entries":[
          {"id":"1","type":"income","amount":100,"description":"Venda","category":"Vendas","day":"2026-12-10"},
          {"id":"2","type":"expense","amount":40.5,"description":"Luz","category":"","day":"2026-12-11"}]}
        """;
        var r = JsonSerializer.Deserialize<LedgerResult>(json)!;
        Assert.Equal(59.5m, r.Balance);
        Assert.True(r.Entries[0].IsIncome);
        Assert.StartsWith("+ ", r.Entries[0].AmountText);
        Assert.StartsWith("− ", r.Entries[1].AmountText);
        Assert.Equal("Sem categoria", r.Entries[1].CategoryText);
        Assert.Equal("11/12/2026", r.Entries[1].DayText);
    }
}
