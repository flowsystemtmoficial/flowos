using System.Text.Json;
using GrillFlow.Core.Models;
using Xunit;

namespace GrillFlow.Core.Tests;

public sealed class CouponTests
{
    private static readonly DateOnly Day = new(2026, 6, 15);

    [Theory]
    [InlineData("percent", 10, 50, 5)]
    [InlineData("percent", 12.5, 33.33, 4.17)]
    [InlineData("fixed", 8, 50, 8)]
    [InlineData("fixed", 80, 50, 50)]
    [InlineData("percent", 10, 0, 0)]
    public void DiscountFor_computes_percent_and_capped_fixed(string type, double value, double subtotal, double expected) =>
        Assert.Equal((decimal)expected, new Coupon { Type = type, Value = (decimal)value }.DiscountFor((decimal)subtotal));

    [Fact]
    public void Error_reports_inactive_dates_uses_and_minimum()
    {
        Assert.Equal("Cupom inativo.", new Coupon { Active = false }.Error(50, Day));
        Assert.Contains("ainda não", new Coupon { ValidFrom = "2026-06-16" }.Error(50, Day));
        Assert.Contains("expirou", new Coupon { ValidUntil = "2026-06-14" }.Error(50, Day));
        Assert.Contains("limite", new Coupon { MaxUses = 2, UsedCount = 2 }.Error(50, Day));
        Assert.Contains("mínimo", new Coupon { MinOrder = 60 }.Error(50, Day));
        Assert.Null(new Coupon { ValidUntil = "2026-06-15", MaxUses = 2, UsedCount = 1, MinOrder = 50 }.Error(50, Day));
    }

    [Fact]
    public void Deserializes_server_payload_with_string_decimals_and_null_dates()
    {
        var json = """
            {"_id":"c1","code":"PROMO10","type":"percent","value":"10.00","minOrder":"30.00",
             "validFrom":null,"validUntil":"2026-12-31","maxUses":10,"usedCount":3,"active":true,"amount":"4.50"}
            """;
        var c = JsonSerializer.Deserialize<Coupon>(json)!;
        Assert.Equal("c1", c.Id);
        Assert.Equal(10m, c.Value);
        Assert.Equal(30m, c.MinOrder);
        Assert.Equal(10m, c.MaxUses);
        Assert.Equal(3, c.UsedCount);
        Assert.Null(c.ValidFrom);
        Assert.Contains("3/10 usos", c.Summary);
    }
}
