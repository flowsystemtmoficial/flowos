using System.Globalization;
using System.Text.Json.Serialization;

namespace GrillFlow.Core.Models;

/// <summary>Cupom de desconto: percentual ou valor fixo sobre o subtotal dos itens.</summary>
public sealed class Coupon
{
    public const string PercentType = "percent";
    public const string FixedType = "fixed";

    private static readonly CultureInfo PtBr = new("pt-BR");

    [JsonPropertyName("_id")]
    public string Id { get; set; } = "";

    [JsonPropertyName("id")]
    public string? IdAlias
    {
        get => null;
        set
        {
            if (!string.IsNullOrWhiteSpace(value) && string.IsNullOrWhiteSpace(Id)) Id = value;
        }
    }

    [JsonPropertyName("code")]
    public string Code { get; set; } = "";

    [JsonPropertyName("type")]
    public string Type { get; set; } = PercentType;

    [JsonPropertyName("value")]
    [JsonConverter(typeof(GrillFlow.Core.Json.FlexibleDecimalConverter))]
    public decimal Value { get; set; }

    [JsonPropertyName("minOrder")]
    [JsonConverter(typeof(GrillFlow.Core.Json.FlexibleDecimalConverter))]
    public decimal MinOrder { get; set; }

    /// <summary>"AAAA-MM-DD" ou null.</summary>
    [JsonPropertyName("validFrom")]
    public string? ValidFrom { get; set; }

    [JsonPropertyName("validUntil")]
    public string? ValidUntil { get; set; }

    [JsonPropertyName("maxUses")]
    [JsonConverter(typeof(GrillFlow.Core.Json.FlexibleNullableDecimalConverter))]
    public decimal? MaxUses { get; set; }

    [JsonPropertyName("usedCount")]
    [JsonConverter(typeof(GrillFlow.Core.Json.FlexibleIntConverter))]
    public int UsedCount { get; set; }

    [JsonPropertyName("active")]
    public bool Active { get; set; } = true;

    [JsonIgnore]
    public bool IsPercent => string.Equals(Type, PercentType, StringComparison.OrdinalIgnoreCase);

    [JsonIgnore]
    public string ValueText => IsPercent ? $"{Value.ToString("0.##", PtBr)}%" : Value.ToString("C2", PtBr);

    /// <summary>Hoje no horário de Brasília (o servidor também conta as datas assim).</summary>
    public static DateOnly Today() => DateOnly.FromDateTime(DateTime.UtcNow.AddHours(-3));

    /// <summary>Desconto em reais para o subtotal dos itens (fixo nunca passa do subtotal).</summary>
    public decimal DiscountFor(decimal subtotal)
    {
        if (subtotal <= 0) return 0m;
        var amount = IsPercent
            ? Math.Round(subtotal * Value / 100m, 2, MidpointRounding.AwayFromZero)
            : Math.Min(Value, subtotal);
        return Math.Max(0m, amount);
    }

    /// <summary>Mensagem do motivo pelo qual o cupom não vale agora, ou null se vale.</summary>
    public string? Error(decimal subtotal, DateOnly? today = null)
    {
        var now = (today ?? Today()).ToString("yyyy-MM-dd", CultureInfo.InvariantCulture);
        if (!Active) return "Cupom inativo.";
        if (ValidFrom is { Length: > 0 } from && string.CompareOrdinal(now, from) < 0) return "Este cupom ainda não está valendo.";
        if (ValidUntil is { Length: > 0 } until && string.CompareOrdinal(now, until) > 0) return "Este cupom expirou.";
        if (MaxUses is { } max && UsedCount >= max) return "Este cupom já atingiu o limite de usos.";
        if (subtotal < MinOrder) return $"Pedido mínimo para este cupom: {MinOrder.ToString("C2", PtBr)}.";
        return null;
    }

    /// <summary>Situação para a lista de cadastro (Ativo, Inativo, Expirado, Agendado, Esgotado).</summary>
    [JsonIgnore]
    public string StatusText
    {
        get
        {
            if (!Active) return "Inativo";
            var now = Today().ToString("yyyy-MM-dd", CultureInfo.InvariantCulture);
            if (ValidUntil is { Length: > 0 } until && string.CompareOrdinal(now, until) > 0) return "Expirado";
            if (ValidFrom is { Length: > 0 } from && string.CompareOrdinal(now, from) < 0) return "Agendado";
            if (MaxUses is { } max && UsedCount >= max) return "Esgotado";
            return "Ativo";
        }
    }

    [JsonIgnore]
    public bool IsUsable => StatusText == "Ativo";

    /// <summary>"10% · Mín. R$ 30,00 · até 31/12/2026 · 3/10 usos".</summary>
    [JsonIgnore]
    public string Summary
    {
        get
        {
            var parts = new List<string> { ValueText };
            if (MinOrder > 0) parts.Add($"Mín. {MinOrder.ToString("C2", PtBr)}");
            if (ValidFrom is { Length: > 0 } || ValidUntil is { Length: > 0 })
                parts.Add($"{FormatDate(ValidFrom) ?? "…"} a {FormatDate(ValidUntil) ?? "…"}");
            parts.Add(MaxUses is { } m ? $"{UsedCount}/{(int)m} usos" : $"{UsedCount} usos");
            return string.Join("  ·  ", parts);
        }
    }

    private static string? FormatDate(string? iso) =>
        DateOnly.TryParseExact(iso, "yyyy-MM-dd", CultureInfo.InvariantCulture, DateTimeStyles.None, out var d)
            ? d.ToString("dd/MM/yyyy", CultureInfo.InvariantCulture)
            : null;
}
