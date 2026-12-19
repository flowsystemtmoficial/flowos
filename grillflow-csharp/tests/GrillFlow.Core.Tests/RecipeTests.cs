using System.Text.Json;
using GrillFlow.Core.Models;
using Xunit;

namespace GrillFlow.Core.Tests;

public sealed class RecipeTests
{
    [Fact]
    public void Cost_and_margin()
    {
        var cost = RecipeRules.Cost([(0.25m, 40m), (2m, 1.5m)]);
        Assert.Equal(13m, cost);
        Assert.Equal(67.5m, RecipeRules.MarginPercent(40m, cost));
        Assert.Equal(0m, RecipeRules.MarginPercent(0m, 5m));
        Assert.Equal("67,5%", RecipeRules.Percent(67.5m));
    }

    [Fact]
    public void Product_summary_depends_on_recipe()
    {
        var p = JsonSerializer.Deserialize<RecipeProduct>(
            """{"menuItemId":"m","name":"X-Bacon","price":30,"ingredientCount":3,"cost":12,"marginPercent":60}""")!;
        Assert.True(p.HasRecipe);
        Assert.Contains("3 ingrediente(s)", p.Summary);
        Assert.Contains("60%", p.Summary);
        Assert.Equal("Sem ficha técnica", new RecipeProduct().Summary);
    }
}
