using GrillFlow.Core.Services;
using Xunit;

namespace GrillFlow.Core.Tests;

public class TableCheckoutMathTests
{
    [Fact]
    public void Total_soma_servico_e_acrescimo_e_tira_desconto()
    {
        Assert.Equal(87.34m, TableCheckoutMath.Total(79.40m, 7.94m, 0m, 0m));
        Assert.Equal(90.34m, TableCheckoutMath.Total(79.40m, 7.94m, 5m, 2m));
        Assert.Equal(0m, TableCheckoutMath.Total(10m, 0m, 0m, 50m));
    }

    [Fact]
    public void Saldo_nunca_fica_negativo()
    {
        Assert.Equal(49.23m, TableCheckoutMath.Balance(87.34m, 38.11m));
        Assert.Equal(0m, TableCheckoutMath.Balance(10m, 12m));
    }

    [Fact]
    public void Split_arredonda_cada_parte_e_a_ultima_absorve_a_sobra()
    {
        Assert.Equal(new[] { 2.67m, 2.67m, 2.66m }, TableCheckoutMath.Split(8m, 3));
        Assert.Equal(new[] { 33.33m, 33.33m, 33.34m }, TableCheckoutMath.Split(100m, 3));
        Assert.Equal(87.34m, TableCheckoutMath.Split(87.34m, 3).Sum());
        Assert.Throws<ArgumentOutOfRangeException>(() => TableCheckoutMath.Split(10m, 0));
    }

    [Theory]
    [InlineData(0.01, 3)]
    [InlineData(0.50, 99)]
    [InlineData(1234.56, 7)]
    [InlineData(10, 1)]
    public void Split_soma_exata_e_sem_parte_negativa(double total, int parts)
    {
        var split = TableCheckoutMath.Split((decimal)total, parts);
        Assert.Equal(parts, split.Count);
        Assert.Equal((decimal)total, split.Sum());
        Assert.All(split, p => Assert.True(p >= 0));
    }

    [Theory]
    [InlineData("10", 0, 10)]
    [InlineData("10,50", 0, 10.5)]
    [InlineData("R$ 10,50", 0, 10.5)]
    [InlineData("10%", 200, 20)]
    [InlineData(" 12,5 % ", 80, 10)]
    public void ParseMoney_aceita_valor_e_percentual(string text, double basis, double expected) =>
        Assert.Equal((decimal)expected, TableCheckoutMath.ParseMoney(text, (decimal)basis));

    [Theory]
    [InlineData("")]
    [InlineData("abc")]
    [InlineData("-5")]
    public void ParseMoney_recusa_invalido(string text) =>
        Assert.Null(TableCheckoutMath.ParseMoney(text));

    [Fact]
    public void Scale_distribui_proporcional_e_soma_exata()
    {
        var entries = new[]
        {
            new ChargeEntry("a", "Burger", 15m),
            new ChargeEntry("b", "Pilsen", 17.9m),
            new ChargeEntry("c", "Coca", 8m),
        };
        var scaled = TableCheckoutMath.Scale(entries, 20m);
        Assert.Equal(20m, scaled.Sum(e => e.Amount));
        Assert.Equal(3, scaled.Count);
        Assert.All(scaled, e => Assert.True(e.Amount > 0));
    }

    [Fact]
    public void Scale_com_valor_igual_mantem_as_entradas()
    {
        var entries = new[] { new ChargeEntry("a", "Burger", 15m), new ChargeEntry("b", "Coca", 8m) };
        var scaled = TableCheckoutMath.Scale(entries, 23m);
        Assert.Equal(new[] { 15m, 8m }, scaled.Select(e => e.Amount).ToArray());
        Assert.Empty(TableCheckoutMath.Scale([], 10m));
    }
}
