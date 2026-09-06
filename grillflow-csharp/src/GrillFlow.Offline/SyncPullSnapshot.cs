using System.Text.Json;
using System.Text.Json.Serialization;
using GrillFlow.Core.Api;
using GrillFlow.Core.Models;

namespace GrillFlow.Offline;

/// <summary>Snapshot do último pull (cache local para modo offline).</summary>
public sealed class SyncPullSnapshot
{
    [JsonPropertyName("cursor")]
    public string? Cursor { get; set; }

    [JsonPropertyName("version")]
    public long? Version { get; set; }

    [JsonPropertyName("tables")]
    public List<GrillTable> Tables { get; set; } = [];

    [JsonPropertyName("orders")]
    public List<GrillOrder> Orders { get; set; } = [];

    [JsonPropertyName("menu")]
    public List<MenuItem> Menu { get; set; } = [];

    [JsonPropertyName("comandas")]
    public List<Comanda> Comandas { get; set; } = [];

    [JsonPropertyName("delivery")]
    public List<DeliveryOrder> Delivery { get; set; } = [];

    [JsonPropertyName("caixa")]
    public CaixaSession? Caixa { get; set; }

    [JsonPropertyName("employees")]
    public List<Employee> Employees { get; set; } = [];

    [JsonPropertyName("customers")]
    public List<Customer> Customers { get; set; } = [];

    public static SyncPullSnapshot? FromJson(string? json)
    {
        if (string.IsNullOrWhiteSpace(json)) return null;
        try
        {
            return JsonSerializer.Deserialize<SyncPullSnapshot>(json, ConvexClient.CreateJsonOptions());
        }
        catch
        {
            return null;
        }
    }

    public string ToJson() =>
        JsonSerializer.Serialize(this, ConvexClient.CreateJsonOptions());
}
