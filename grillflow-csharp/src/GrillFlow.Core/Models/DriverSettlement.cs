using System.Globalization;
using System.Text.Json.Serialization;

namespace GrillFlow.Core.Models;

/// <summary>Linha da tela de acerto: um entregador no período.</summary>
public sealed class DriverSettlementRow
{
    [JsonPropertyName("driver")] public string Driver { get; set; } = "";
    [JsonPropertyName("deliveriesCount")] public int DeliveriesCount { get; set; }
    [JsonPropertyName("deliveriesTotal")] public decimal DeliveriesTotal { get; set; }
    [JsonPropertyName("dailiesCount")] public int DailiesCount { get; set; }
    [JsonPropertyName("dailiesTotal")] public decimal DailiesTotal { get; set; }
    [JsonPropertyName("total")] public decimal Total { get; set; }
    [JsonPropertyName("paid")] public decimal Paid { get; set; }
    [JsonPropertyName("balance")] public decimal Balance { get; set; }
    [JsonPropertyName("status")] public string Status { get; set; } = "";
}

public sealed class DriverDailyEntry
{
    [JsonPropertyName("day")] public string Day { get; set; } = "";
    [JsonPropertyName("amount")] public decimal Amount { get; set; }
    [JsonPropertyName("paid")] public bool Paid { get; set; }
}

public sealed class DriverDeliveryEntry
{
    [JsonPropertyName("id")] public string Id { get; set; } = "";
    [JsonPropertyName("number")] public int? Number { get; set; }
    [JsonPropertyName("day")] public string Day { get; set; } = "";
    [JsonPropertyName("neighborhood")] public string Neighborhood { get; set; } = "";
    [JsonPropertyName("commission")] public decimal Commission { get; set; }
    [JsonPropertyName("paid")] public bool Paid { get; set; }
}

public sealed class DriverDetails
{
    [JsonPropertyName("driver")] public string Driver { get; set; } = "";
    [JsonPropertyName("driverId")] public string? DriverId { get; set; }
    [JsonPropertyName("dailyRate")] public decimal DailyRate { get; set; }
    [JsonPropertyName("defaultCommission")] public decimal DefaultCommission { get; set; }
    [JsonPropertyName("dailies")] public List<DriverDailyEntry> Dailies { get; set; } = [];
    [JsonPropertyName("deliveries")] public List<DriverDeliveryEntry> Deliveries { get; set; } = [];
}

public sealed class DriverSettleResult
{
    [JsonPropertyName("total")] public decimal Total { get; set; }
    [JsonPropertyName("deliveriesCount")] public int DeliveriesCount { get; set; }
    [JsonPropertyName("dailiesCount")] public int DailiesCount { get; set; }
}

public static class DriverSettlementRules
{
    private static readonly CultureInfo PtBr = new("pt-BR");

    public static string Money(decimal value) => value.ToString("C", PtBr);

    /// <summary>"aaaa-mm-dd" → "dd/mm/aaaa" (vazio se inválido).</summary>
    public static string DayToBr(string? iso) =>
        DateOnly.TryParseExact(iso, "yyyy-MM-dd", CultureInfo.InvariantCulture, DateTimeStyles.None, out var d)
            ? d.ToString("dd/MM/yyyy", PtBr)
            : "";

    /// <summary>"dd/mm/aaaa" → "aaaa-mm-dd"; false se inválido.</summary>
    public static bool TryBrToIso(string? text, out string iso)
    {
        iso = "";
        if (!DateOnly.TryParseExact((text ?? "").Trim(), "dd/MM/yyyy", PtBr, DateTimeStyles.None, out var d)) return false;
        iso = d.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture);
        return true;
    }

    /// <summary>Período válido (inicial ≤ final, até 93 dias); mensagem de erro ou null.</summary>
    public static string? ValidateRange(string fromBr, string toBr, out string from, out string to)
    {
        from = to = "";
        if (!TryBrToIso(fromBr, out from)) return "Data inicial inválida (use dd/mm/aaaa).";
        if (!TryBrToIso(toBr, out to)) return "Data final inválida (use dd/mm/aaaa).";
        if (string.CompareOrdinal(from, to) > 0) return "A data final é anterior à inicial.";
        var days = DateOnly.ParseExact(to, "yyyy-MM-dd").DayNumber - DateOnly.ParseExact(from, "yyyy-MM-dd").DayNumber + 1;
        return days > 93 ? "O período pode ter no máximo 93 dias." : null;
    }

    public static string StatusLabel(bool paid) => paid ? "Pago" : "Não pago";
}
