using System.Text.Json;
using GrillFlow.Core.Models;
using Xunit;

namespace GrillFlow.Core.Tests;

public sealed class WaiterSettlementTests
{
    [Fact]
    public void Server_json_maps_to_models()
    {
        const string json = """
        {"waiter":"Ana","sales":[{"id":"1","table":7,"day":"2026-12-19","total":110,"fee":10,"paid":false},
                                  {"id":"2","table":null,"day":"2026-12-19","total":55.5,"fee":5.05,"paid":true}]}
        """;
        var d = JsonSerializer.Deserialize<WaiterDetails>(json)!;
        Assert.Equal(7, d.Sales[0].Table);
        Assert.Null(d.Sales[1].Table);
        Assert.Equal(5.05m, d.Sales[1].Fee);
        Assert.True(d.Sales[1].Paid);

        var row = JsonSerializer.Deserialize<WaiterSettlementRow>(
            """{"waiter":"Ana","salesCount":2,"total":15.05,"paid":5.05,"balance":10,"status":"pendente"}""")!;
        Assert.Equal(10m, row.Balance);
    }
}
