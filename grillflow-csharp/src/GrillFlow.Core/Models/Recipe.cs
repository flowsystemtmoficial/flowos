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

/// <summary>Filtros e paginação da lista de fichas técnicas.</summary>
public static class RecipeListRules
{
    public const string All = "Todos";
    public const string Controlled = "Controlado";
    public const string NotControlled = "Não controlado";
    public static readonly IReadOnlyList<int> PageSizes = [10, 25, 50, 100];

    public static List<RecipeProduct> Filter(IEnumerable<RecipeProduct> products, string? term, string? group, string? supplier, string? stock)
    {
        IEnumerable<RecipeProduct> q = products;
        var t = (term ?? "").Trim();
        if (t.Length > 0) q = q.Where(p => p.Name.Contains(t, StringComparison.CurrentCultureIgnoreCase));
        if (!string.IsNullOrEmpty(group) && group != All) q = q.Where(p => string.Equals(p.Category ?? "", group, StringComparison.CurrentCultureIgnoreCase));
        if (!string.IsNullOrEmpty(supplier) && supplier != All) q = q.Where(p => p.Suppliers.Contains(supplier, StringComparer.CurrentCultureIgnoreCase));
        if (stock == Controlled) q = q.Where(p => p.StockControlled);
        else if (stock == NotControlled) q = q.Where(p => !p.StockControlled);
        return q.ToList();
    }

    /// <summary>Página (0-based) ajustada ao intervalo válido; devolve também o total de páginas.</summary>
    public static (List<T> Items, int PageIndex, int PageCount) Page<T>(IReadOnlyList<T> all, int pageIndex, int pageSize)
    {
        var size = pageSize > 0 ? pageSize : PageSizes[0];
        var count = Math.Max(1, (all.Count + size - 1) / size);
        var idx = Math.Clamp(pageIndex, 0, count - 1);
        return (all.Skip(idx * size).Take(size).ToList(), idx, count);
    }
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
    [JsonPropertyName("suppliers")] public List<string> Suppliers { get; set; } = [];
    [JsonPropertyName("stockControlled")] public bool StockControlled { get; set; }
    [JsonPropertyName("stock")] public decimal Stock { get; set; }

    [JsonIgnore] public string SuppliersText => string.Join(", ", Suppliers);
    [JsonIgnore] public string StockText => StockControlled ? IngredientRules.Qty(Stock) : "Não controlado";
    [JsonIgnore] public bool StockNegative => StockControlled && Stock < 0;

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
