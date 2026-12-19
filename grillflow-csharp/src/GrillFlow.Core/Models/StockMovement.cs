using System.Text.Json.Serialization;

namespace GrillFlow.Core.Models;

/// <summary>Movimentação de estoque de ingrediente ou produto (grill:stock:movements).</summary>
public sealed class StockMovement
{
    [JsonPropertyName("id")] public string Id { get; set; } = "";
    [JsonPropertyName("type")] public string Type { get; set; } = "";
    [JsonPropertyName("quantity")] public decimal Quantity { get; set; }
    [JsonPropertyName("notes")] public string? Notes { get; set; }
    [JsonPropertyName("createdBy")] public string? CreatedBy { get; set; }
    [JsonPropertyName("at")] public long? At { get; set; }
    [JsonPropertyName("itemName")] public string ItemName { get; set; } = "";
    [JsonPropertyName("unit")] public string? Unit { get; set; }
    [JsonPropertyName("isIngredient")] public bool IsIngredient { get; set; }

    [JsonIgnore] public bool IsEntry => Quantity > 0;

    [JsonIgnore]
    public string TypeText => (Type ?? "").ToLowerInvariant() switch
    {
        "entrada" => "Entrada",
        "saida" => "Saída",
        "ajuste" => "Ajuste",
        "" => "Movimentação",
        var t => char.ToUpperInvariant(t[0]) + t[1..],
    };

    /// <summary>+ 2,5 kg / − 1 un (produtos sem unidade ficam só com o número).</summary>
    [JsonIgnore]
    public string QuantityText =>
        (Quantity >= 0 ? "+ " : "− ") + IngredientRules.Qty(Math.Abs(Quantity)) +
        (string.IsNullOrWhiteSpace(Unit) ? "" : " " + Unit);

    [JsonIgnore] public string KindText => IsIngredient ? "Ingrediente" : "Produto";

    [JsonIgnore]
    public string WhenText => At is null
        ? "—"
        : DateTimeOffset.FromUnixTimeMilliseconds(At.Value).ToLocalTime().ToString("dd/MM/yyyy HH:mm");

    [JsonIgnore]
    public string Summary => string.Join(" · ", new[]
    {
        WhenText, KindText, TypeText,
        string.IsNullOrWhiteSpace(CreatedBy) ? null : CreatedBy,
        string.IsNullOrWhiteSpace(Notes) ? null : Notes,
    }.Where(s => !string.IsNullOrWhiteSpace(s)));
}

public sealed class StockMovementsResult
{
    [JsonPropertyName("entries")] public int Entries { get; set; }
    [JsonPropertyName("exits")] public int Exits { get; set; }
    [JsonPropertyName("items")] public List<StockMovement> Items { get; set; } = [];
}
