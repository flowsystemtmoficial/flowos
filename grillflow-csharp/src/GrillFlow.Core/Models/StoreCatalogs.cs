using System.Text.Json.Serialization;

namespace GrillFlow.Core.Models;

/// <summary>Motivo de cancelamento cadastrado pela loja (grill:cancelReasons).</summary>
public sealed class CancelReason
{
    [JsonPropertyName("_id")]
    public string Id { get; set; } = "";

    [JsonPropertyName("name")]
    public string Name { get; set; } = "";

    [JsonPropertyName("isDefault")]
    public bool IsDefault { get; set; }
}

/// <summary>Status da venda (rótulo + cor). Os padrões (Aberta/Fechada/Cancelada) são protegidos.</summary>
public sealed class SaleStatus
{
    [JsonPropertyName("_id")]
    public string Id { get; set; } = "";

    [JsonPropertyName("name")]
    public string Name { get; set; } = "";

    [JsonPropertyName("color")]
    public string Color { get; set; } = "#6B7280";

    [JsonPropertyName("isDefault")]
    public bool IsDefault { get; set; }
}

/// <summary>Turno de trabalho (ex.: Almoço 11:00–15:00).</summary>
public sealed class Shift
{
    [JsonPropertyName("_id")]
    public string Id { get; set; } = "";

    [JsonPropertyName("name")]
    public string Name { get; set; } = "";

    [JsonPropertyName("startTime")]
    public string StartTime { get; set; } = "";

    [JsonPropertyName("endTime")]
    public string EndTime { get; set; } = "";

    [JsonPropertyName("isDefault")]
    public bool IsDefault { get; set; }

    [JsonIgnore]
    public string Range => $"{StartTime} – {EndTime}";

    /// <summary>Aceita "H:MM" ou "HH:MM" e devolve "HH:MM"; null se inválido.</summary>
    public static string? NormalizeTime(string? text)
    {
        if (string.IsNullOrWhiteSpace(text)) return null;
        var parts = text.Trim().Split(':');
        if (parts.Length != 2 || !int.TryParse(parts[0], out var h) || !int.TryParse(parts[1], out var m)) return null;
        if (h is < 0 or > 23 || m is < 0 or > 59) return null;
        return $"{h:00}:{m:00}";
    }
}
