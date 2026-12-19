using GrillFlow.Core.Services;
using Xunit;

namespace GrillFlow.Core.Tests;

public sealed class PriceAdjustmentTests
{
    [Theory]
    [InlineData(10, 10, true, 11)]
    [InlineData(10, -50, true, 5)]
    [InlineData(9.99, 5, true, 10.49)]
    [InlineData(10, 2.5, false, 12.5)]
    [InlineData(3, -5, false, 0)]
    [InlineData(10, -150, true, 0)]
    public void Apply_rounds_to_cents_and_never_goes_negative(double price, double amount, bool percent, double expected) =>
        Assert.Equal((decimal)expected, PriceAdjustment.Apply((decimal)price, (decimal)amount, percent));

    [Theory]
    [InlineData("5", 5)]
    [InlineData("5,5", 5.5)]
    [InlineData("5.5", 5.5)]
    [InlineData("-10", -10)]
    [InlineData("R$ 1.234,50", 1234.5)]
    public void TryParseAmount_accepts_pt_br_and_invariant(string text, double expected)
    {
        Assert.True(PriceAdjustment.TryParseAmount(text, out var value));
        Assert.Equal((decimal)expected, value);
    }

    [Theory]
    [InlineData("")]
    [InlineData(null)]
    [InlineData("abc")]
    public void TryParseAmount_rejects_invalid(string? text) =>
        Assert.False(PriceAdjustment.TryParseAmount(text, out _));
}
