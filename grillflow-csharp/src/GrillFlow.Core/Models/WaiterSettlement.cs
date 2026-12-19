using System.Text.Json.Serialization;

namespace GrillFlow.Core.Models;

/// <summary>Linha da tela de acerto: um garçom no período (taxa de serviço das mesas).</summary>
public sealed class WaiterSettlementRow
{
    [JsonPropertyName("waiter")] public string Waiter { get; set; } = "";
    [JsonPropertyName("salesCount")] public int SalesCount { get; set; }
    [JsonPropertyName("total")] public decimal Total { get; set; }
    [JsonPropertyName("paid")] public decimal Paid { get; set; }
    [JsonPropertyName("balance")] public decimal Balance { get; set; }
    [JsonPropertyName("status")] public string Status { get; set; } = "";
}

public sealed class WaiterSaleEntry
{
    [JsonPropertyName("id")] public string Id { get; set; } = "";
    [JsonPropertyName("table")] public int? Table { get; set; }
    [JsonPropertyName("day")] public string Day { get; set; } = "";
    [JsonPropertyName("total")] public decimal Total { get; set; }
    [JsonPropertyName("fee")] public decimal Fee { get; set; }
    [JsonPropertyName("paid")] public bool Paid { get; set; }
}

public sealed class WaiterDetails
{
    [JsonPropertyName("waiter")] public string Waiter { get; set; } = "";
    [JsonPropertyName("sales")] public List<WaiterSaleEntry> Sales { get; set; } = [];
}

public sealed class WaiterSettleResult
{
    [JsonPropertyName("total")] public decimal Total { get; set; }
    [JsonPropertyName("salesCount")] public int SalesCount { get; set; }
}
