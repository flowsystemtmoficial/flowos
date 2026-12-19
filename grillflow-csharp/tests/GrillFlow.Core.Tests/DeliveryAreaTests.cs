using System.Text.Json;
using GrillFlow.Core.Models;
using Xunit;

namespace GrillFlow.Core.Tests;

public sealed class DeliveryAreaTests
{
    private static readonly DeliveryArea[] Areas =
    [
        new() { Id = "1", Name = "Centro", Fee = 5m, MinOrder = 20m },
        new() { Id = "2", Name = "São José", Fee = 8m },
        new() { Id = "3", Name = "Antigo", Fee = 3m, Active = false },
    ];

    [Theory]
    [InlineData("centro", "Centro")]
    [InlineData("  CENTRO ", "Centro")]
    [InlineData("Sao Jose", "São José")]
    public void FindByNeighborhood_ignores_case_accents_and_spaces(string bairro, string expected) =>
        Assert.Equal(expected, DeliveryAreaRules.FindByNeighborhood(Areas, bairro)?.Name);

    [Theory]
    [InlineData(null)]
    [InlineData("")]
    [InlineData("Cruzeiro")]
    [InlineData("Antigo")]
    public void FindByNeighborhood_returns_null_when_no_active_match(string? bairro) =>
        Assert.Null(DeliveryAreaRules.FindByNeighborhood(Areas, bairro));

    [Fact]
    public void MinOrderError_only_when_subtotal_is_below_minimum()
    {
        var centro = Areas[0];
        Assert.NotNull(DeliveryAreaRules.MinOrderError(centro, 19.99m));
        Assert.Null(DeliveryAreaRules.MinOrderError(centro, 20m));
        Assert.Null(DeliveryAreaRules.MinOrderError(Areas[1], 1m));
        Assert.Null(DeliveryAreaRules.MinOrderError(null, 1m));
    }

    [Fact]
    public void Deserializes_server_payload_with_string_decimals()
    {
        var json = """{"_id":"abc","name":"Centro","fee":"5.00","minOrder":"20.00","etaMinutes":40,"active":true}""";
        var area = JsonSerializer.Deserialize<DeliveryArea>(json)!;
        Assert.Equal("abc", area.Id);
        Assert.Equal(5m, area.Fee);
        Assert.Equal(20m, area.MinOrder);
        Assert.Equal(40, area.EtaMinutes);
    }
}
