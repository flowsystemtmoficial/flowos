using System.Text.Json.Serialization;

namespace GrillFlow.Core.Models;

/// <summary>Nota de entrada de insumos (grill:stockEntries:list).</summary>
public sealed class StockEntry
{
    [JsonPropertyName("id")] public string Id { get; set; } = "";
    [JsonPropertyName("number")] public string? Number { get; set; }
    [JsonPropertyName("supplierName")] public string? SupplierName { get; set; }
    [JsonPropertyName("issueDate")] public string IssueDate { get; set; } = "";
    [JsonPropertyName("total")] public decimal Total { get; set; }
    [JsonPropertyName("notes")] public string? Notes { get; set; }
    [JsonPropertyName("status")] public string Status { get; set; } = "lancada";
    [JsonPropertyName("createdBy")] public string? CreatedBy { get; set; }
    [JsonPropertyName("itemCount")] public int ItemCount { get; set; }

    [JsonIgnore] public bool IsCancelled => Status == "cancelada";
    [JsonIgnore] public bool CanCancel => !IsCancelled;
    [JsonIgnore] public string DateText => DriverSettlementRules.DayToBr(IssueDate);
    [JsonIgnore] public string TotalText => DriverSettlementRules.Money(Total);
    [JsonIgnore] public string NumberText => string.IsNullOrWhiteSpace(Number) ? "—" : Number!;
    [JsonIgnore] public string SupplierText => string.IsNullOrWhiteSpace(SupplierName) ? "—" : SupplierName!;
    [JsonIgnore] public string Title => string.IsNullOrWhiteSpace(Number) ? "Nota sem número" : $"Nota {Number}";
    [JsonIgnore] public string StatusText => IsCancelled ? "Cancelada" : "Lançada";

    [JsonIgnore]
    public string Summary => string.Join(" · ", new[]
    {
        DateText,
        string.IsNullOrWhiteSpace(SupplierName) ? "Sem fornecedor" : SupplierName,
        ItemCount == 1 ? "1 item" : $"{ItemCount} itens",
        string.IsNullOrWhiteSpace(Notes) ? null : Notes,
    }.Where(s => !string.IsNullOrWhiteSpace(s)));
}

public sealed class StockEntryItem
{
    [JsonPropertyName("ingredientId")] public string IngredientId { get; set; } = "";
    [JsonPropertyName("name")] public string Name { get; set; } = "";
    [JsonPropertyName("unit")] public string Unit { get; set; } = "";
    [JsonPropertyName("quantity")] public decimal Quantity { get; set; }
    [JsonPropertyName("unitCost")] public decimal UnitCost { get; set; }

    [JsonIgnore]
    public string Line =>
        $"{Name}: {IngredientRules.Qty(Quantity)} {Unit} x {DriverSettlementRules.Money(UnitCost)} = {DriverSettlementRules.Money(Quantity * UnitCost)}";
}
