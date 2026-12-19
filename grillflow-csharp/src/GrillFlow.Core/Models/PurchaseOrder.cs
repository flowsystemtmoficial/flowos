using System.Text.Json.Serialization;

namespace GrillFlow.Core.Models;

/// <summary>Ordem de compra de insumos (grill:purchaseOrders:list).</summary>
public sealed class PurchaseOrder
{
    [JsonPropertyName("id")] public string Id { get; set; } = "";
    [JsonPropertyName("number")] public int Number { get; set; }
    [JsonPropertyName("supplierName")] public string? SupplierName { get; set; }
    [JsonPropertyName("status")] public string Status { get; set; } = "rascunho";
    [JsonPropertyName("total")] public decimal Total { get; set; }
    [JsonPropertyName("notes")] public string? Notes { get; set; }
    [JsonPropertyName("expectedDate")] public string? ExpectedDate { get; set; }
    [JsonPropertyName("createdAt")] public long? CreatedAt { get; set; }
    [JsonPropertyName("itemCount")] public int ItemCount { get; set; }

    [JsonPropertyName("createdBy")] public string? CreatedBy { get; set; }

    [JsonIgnore] public string NumberText => Number.ToString();
    [JsonIgnore] public string CreatedByText => CreatedBy ?? "";
    [JsonIgnore] public string ExpectedText => DriverSettlementRules.DayToBr(ExpectedDate);
    [JsonIgnore]
    public string DateText => CreatedAt is { } ms
        ? DateTimeOffset.FromUnixTimeMilliseconds(ms).ToOffset(TimeSpan.FromHours(-3)).ToString("dd/MM/yyyy", new System.Globalization.CultureInfo("pt-BR"))
        : "";

    [JsonIgnore] public bool CanEdit => Status == "rascunho";
    [JsonIgnore] public bool CanSend => Status == "rascunho";
    [JsonIgnore] public bool CanReceive => Status == "enviada";
    [JsonIgnore] public bool CanCancel => Status is "rascunho" or "enviada";
    [JsonIgnore] public bool IsClosed => Status is "recebida" or "cancelada";

    [JsonIgnore]
    public string StatusText => Status switch
    {
        "rascunho" => "Rascunho",
        "enviada" => "Enviada",
        "recebida" => "Recebida",
        "cancelada" => "Cancelada",
        var s => s,
    };

    [JsonIgnore] public string Title => $"Ordem #{Number}";
    [JsonIgnore] public string TotalText => DriverSettlementRules.Money(Total);

    [JsonIgnore]
    public string Summary => string.Join(" · ", new[]
    {
        string.IsNullOrWhiteSpace(SupplierName) ? "Sem fornecedor" : SupplierName,
        ItemCount == 1 ? "1 item" : $"{ItemCount} itens",
        string.IsNullOrWhiteSpace(ExpectedDate) ? null : $"entrega prevista {DriverSettlementRules.DayToBr(ExpectedDate)}",
        string.IsNullOrWhiteSpace(Notes) ? null : Notes,
    }.Where(s => !string.IsNullOrWhiteSpace(s)));
}

public sealed class PurchaseOrderDetail
{
    [JsonPropertyName("id")] public string Id { get; set; } = "";
    [JsonPropertyName("number")] public int Number { get; set; }
    [JsonPropertyName("supplierId")] public string? SupplierId { get; set; }
    [JsonPropertyName("supplierName")] public string? SupplierName { get; set; }
    [JsonPropertyName("status")] public string Status { get; set; } = "";
    [JsonPropertyName("notes")] public string? Notes { get; set; }
    [JsonPropertyName("expectedDate")] public string? ExpectedDate { get; set; }
    [JsonPropertyName("items")] public List<StockEntryItem> Items { get; set; } = [];
}
