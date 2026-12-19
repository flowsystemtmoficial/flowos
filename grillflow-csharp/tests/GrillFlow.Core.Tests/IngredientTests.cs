using System.Text.Json;
using GrillFlow.Core.Models;
using Xunit;

namespace GrillFlow.Core.Tests;

public sealed class IngredientTests
{
    [Fact]
    public void Maps_ingredient_and_formats()
    {
        var i = JsonSerializer.Deserialize<Ingredient>(
            """{"id":"1","name":"Picanha","unit":"kg","groupName":"Carnes","currentStock":1.5,"minStock":2,"cost":45.9,"level":"baixo"}""")!;
        Assert.True(i.IsLow);
        Assert.Equal("1,5 kg", i.StockText);
        Assert.Equal("Estoque baixo", i.LevelText);
        Assert.Contains("Carnes", i.Summary);
        Assert.Contains("mínimo 2 kg", i.Summary);
    }

    [Fact]
    public void Maps_group_with_either_id_field()
    {
        var g = JsonSerializer.Deserialize<IngredientGroup>("""{"id":"g1","name":"Bebidas","ingredientCount":1}""")!;
        Assert.Equal("g1", g.Id);
        Assert.Equal("1 ingrediente", g.CountText);
    }

    [Theory]
    [InlineData("1,5", 1.5)]
    [InlineData("1.234,5", 1234.5)]
    [InlineData("2.5", 2.5)]
    [InlineData("0", 0)]
    public void Parses_quantity(string text, double expected)
    {
        Assert.True(IngredientRules.TryParseQty(text, out var v));
        Assert.Equal((decimal)expected, v);
    }

    [Theory]
    [InlineData("")]
    [InlineData("abc")]
    [InlineData("-1")]
    public void Rejects_invalid_quantity(string text) => Assert.False(IngredientRules.TryParseQty(text, out _));

    [Fact]
    public void Units_round_trip() =>
        Assert.All(IngredientRules.Units, u => Assert.Equal(u.Code, IngredientRules.UnitCode(u.Label)));
}
