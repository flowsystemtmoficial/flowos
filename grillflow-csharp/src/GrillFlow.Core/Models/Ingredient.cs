using System.Globalization;
using System.Text.Json.Serialization;

namespace GrillFlow.Core.Models;

public sealed class IngredientGroup
{
    [JsonPropertyName("_id")] public string Id { get; set; } = "";
    [JsonPropertyName("id")] public string? IdAlias { set { if (!string.IsNullOrEmpty(value)) Id = value; } }
    [JsonPropertyName("name")] public string Name { get; set; } = "";
    [JsonPropertyName("ingredientCount")] public int IngredientCount { get; set; }

    [JsonIgnore] public string CountText => IngredientCount == 1 ? "1 ingrediente" : $"{IngredientCount} ingredientes";
}

public static class IngredientRules
{
    public static readonly IReadOnlyList<(string Code, string Label)> Units =
    [
        ("un", "Unidade (un)"), ("kg", "Quilo (kg)"), ("g", "Grama (g)"),
        ("l", "Litro (l)"), ("ml", "Mililitro (ml)"), ("cx", "Caixa (cx)"),
    ];

    public static string UnitLabel(string? code) =>
        Units.FirstOrDefault(u => string.Equals(u.Code, code, StringComparison.OrdinalIgnoreCase)).Label ?? "Unidade (un)";

    public static string UnitCode(string? label) => Units.FirstOrDefault(u => u.Label == label).Code ?? "un";

    /// <summary>Quantidade em pt-BR sem zeros à direita (1,5 / 12 / 0,125).</summary>
    public static string Qty(decimal value) => value.ToString("0.###", new CultureInfo("pt-BR"));

    public static bool TryParseQty(string? text, out decimal value)
    {
        value = 0;
        if (string.IsNullOrWhiteSpace(text)) return false;
        var s = text.Trim().Replace("R$", "").Trim();
        // "1.234,5" (milhar com ponto) ou "1234.5" (ponto decimal)
        if (s.Contains(',')) s = s.Replace(".", "").Replace(',', '.');
        return decimal.TryParse(s, NumberStyles.Number, CultureInfo.InvariantCulture, out value) && value >= 0;
    }
}

public sealed class Ingredient
{
    [JsonPropertyName("id")] public string Id { get; set; } = "";
    [JsonPropertyName("name")] public string Name { get; set; } = "";
    [JsonPropertyName("unit")] public string Unit { get; set; } = "un";
    [JsonPropertyName("groupId")] public string? GroupId { get; set; }
    [JsonPropertyName("groupName")] public string? GroupName { get; set; }
    [JsonPropertyName("currentStock")] public decimal CurrentStock { get; set; }
    [JsonPropertyName("minStock")] public decimal MinStock { get; set; }
    [JsonPropertyName("cost")] public decimal Cost { get; set; }
    [JsonPropertyName("level")] public string Level { get; set; } = "ok";

    [JsonIgnore] public bool IsLow => Level != "ok";
    [JsonIgnore] public string StockText => $"{IngredientRules.Qty(CurrentStock)} {Unit}";
    [JsonIgnore] public string LevelText => Level switch { "zerado" => "Zerado", "baixo" => "Estoque baixo", _ => "" };
    [JsonIgnore] public string CostText => Cost > 0 ? $"{DriverSettlementRules.Money(Cost)}/{Unit}" : "sem custo";

    [JsonIgnore]
    public string Summary => string.Join(" · ", new[]
    {
        string.IsNullOrWhiteSpace(GroupName) ? "Sem grupo" : GroupName,
        MinStock > 0 ? $"mínimo {IngredientRules.Qty(MinStock)} {Unit}" : null,
        CostText,
    }.Where(s => !string.IsNullOrWhiteSpace(s)));
}
