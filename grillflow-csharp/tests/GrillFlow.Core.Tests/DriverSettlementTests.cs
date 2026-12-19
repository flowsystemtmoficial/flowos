using System.Text.Json;
using GrillFlow.Core.Models;
using Xunit;

namespace GrillFlow.Core.Tests;

public sealed class DriverSettlementTests
{
    [Fact]
    public void Range_validation()
    {
        Assert.Null(DriverSettlementRules.ValidateRange("01/12/2026", "19/12/2026", out var f, out var t));
        Assert.Equal(("2026-12-01", "2026-12-19"), (f, t));
        Assert.NotNull(DriverSettlementRules.ValidateRange("19/12/2026", "01/12/2026", out _, out _));
        Assert.NotNull(DriverSettlementRules.ValidateRange("xx", "01/12/2026", out _, out _));
        Assert.NotNull(DriverSettlementRules.ValidateRange("01/01/2026", "31/12/2026", out _, out _));
    }

    [Fact]
    public void Day_conversion_round_trips()
    {
        Assert.Equal("16/10/2019", DriverSettlementRules.DayToBr("2019-10-16"));
        Assert.Equal("", DriverSettlementRules.DayToBr("lixo"));
        Assert.True(DriverSettlementRules.TryBrToIso("16/10/2019", out var iso));
        Assert.Equal("2019-10-16", iso);
        Assert.False(DriverSettlementRules.TryBrToIso("31/02/2019", out _));
    }

    [Fact]
    public void Server_json_maps_to_models()
    {
        const string json = """
        {"driver":"Bruno","driverId":"abc","dailyRate":35,"defaultCommission":5,
         "dailies":[{"day":"2019-10-16","amount":35,"paid":false}],
         "deliveries":[{"id":"1","number":1218,"day":"2019-10-16","neighborhood":"Centro","commission":5,"paid":false},
                       {"id":"2","number":null,"day":"2019-10-16","neighborhood":"","commission":8.5,"paid":true}]}
        """;
        var d = JsonSerializer.Deserialize<DriverDetails>(json)!;
        Assert.Equal("abc", d.DriverId);
        Assert.Equal(35m, d.Dailies[0].Amount);
        Assert.Equal(1218, d.Deliveries[0].Number);
        Assert.Null(d.Deliveries[1].Number);
        Assert.Equal(8.5m, d.Deliveries[1].Commission);
        Assert.True(d.Deliveries[1].Paid);
    }

    [Fact]
    public void Status_labels() => Assert.Equal(("Pago", "Não pago"),
        (DriverSettlementRules.StatusLabel(true), DriverSettlementRules.StatusLabel(false)));
}
