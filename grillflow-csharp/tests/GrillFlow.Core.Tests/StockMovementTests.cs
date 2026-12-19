using System.Text.Json;
using GrillFlow.Core.Models;
using Xunit;

namespace GrillFlow.Core.Tests;

public sealed class StockMovementTests
{
    [Fact]
    public void Maps_and_formats_ingredient_exit()
    {
        const string json = """
        {"entries":1,"exits":1,"items":[
          {"id":"1","type":"saida","quantity":-1.5,"itemName":"Picanha","unit":"kg","isIngredient":true,"createdBy":"ana","notes":"perda","at":1766000000000},
          {"id":"2","type":"entrada","quantity":10,"itemName":"Coca","unit":"","isIngredient":false}]}
        """;
        var r = JsonSerializer.Deserialize<StockMovementsResult>(json)!;
        var m = r.Items[0];
        Assert.Equal("− 1,5 kg", m.QuantityText);
        Assert.Equal("Saída", m.TypeText);
        Assert.Contains("Ingrediente", m.Summary);
        Assert.Contains("perda", m.Summary);
        Assert.False(m.IsEntry);
        Assert.Equal("+ 10", r.Items[1].QuantityText);
        Assert.Equal("—", r.Items[1].WhenText);
    }

    [Fact]
    public void Unknown_type_is_capitalized() =>
        Assert.Equal("Venda", new StockMovement { Type = "venda" }.TypeText);
}
