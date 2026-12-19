using System.Text.Json.Serialization;

namespace GrillFlow.Core.Models;

public static class RecipeRules
{
    /// <summary>Custo da ficha: soma de quantidade x custo unitário.</summary>
    public static decimal Cost(IEnumerable<(decimal Quantity, decimal UnitCost)> lines) =>
        Math.Round(lines.Sum(l => l.Quantity * l.UnitCost), 2, MidpointRounding.AwayFromZero);

    /// <summary>Margem em % sobre o preço de venda (0 sem preço).</summary>
    public static decimal MarginPercent(decimal price, decimal cost) =>
        price > 0 ? Math.Round((price - cost) / price * 100m, 1, MidpointRounding.AwayFromZero) : 0m;

    public static string Percent(decimal value) => $"{value:0.#}%".Replace('.', ',');
}

/// <summary>Produto do cardápio com o custo da ficha técnica (grill:recipes:list).</summary>
public sealed class RecipeProduct
{
    [JsonPropertyName("menuItemId")] public string MenuItemId { get; set; } = "";
    [JsonPropertyName("name")] public string Name { get; set; } = "";
    [JsonPropertyName("category")] public string? Category { get; set; }
    [JsonPropertyName("price")] public decimal Price { get; set; }
    [JsonPropertyName("ingredientCount")] public int IngredientCount { get; set; }
    [JsonPropertyName("cost")] public decimal Cost { get; set; }
    [JsonPropertyName("marginPercent")] public decimal MarginPercent { get; set; }

    [JsonIgnore] public bool HasRecipe => IngredientCount > 0;

    [JsonIgnore]
    public string Summary => HasRecipe
        ? $"{IngredientCount} ingrediente(s) · custo {DriverSettlementRules.Money(Cost)} · margem {RecipeRules.Percent(MarginPercent)}"
        : "Sem ficha técnica";
}

public sealed class RecipeLineDto
{
    [JsonPropertyName("ingredientId")] public string IngredientId { get; set; } = "";
    [JsonPropertyName("name")] public string Name { get; set; } = "";
    [JsonPropertyName("unit")] public string Unit { get; set; } = "un";
    [JsonPropertyName("quantity")] public decimal Quantity { get; set; }
    [JsonPropertyName("unitCost")] public decimal UnitCost { get; set; }
}

public sealed class RecipeDetail
{
    [JsonPropertyName("menuItemId")] public string MenuItemId { get; set; } = "";
    [JsonPropertyName("name")] public string Name { get; set; } = "";
    [JsonPropertyName("price")] public decimal Price { get; set; }
    [JsonPropertyName("lines")] public List<RecipeLineDto> Lines { get; set; } = [];
    [JsonPropertyName("cost")] public decimal Cost { get; set; }
}
