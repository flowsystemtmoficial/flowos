using System.Globalization;
using System.Text.Json.Serialization;
using GrillFlow.Core.Json;

namespace GrillFlow.Core.Services;

/// <summary>Parte de um item (ou valor livre) na cobrança que está sendo montada na tela de fechar conta.</summary>
public sealed record ChargeEntry(string? LineId, string Name, decimal Amount);

/// <summary>Pagamento parcial já gravado no servidor para a mesa.</summary>
public sealed class TablePaymentRecord
{
    [JsonPropertyName("id")]
    public string Id { get; set; } = "";

    [JsonPropertyName("paymentMethodId")]
    public string? PaymentMethodId { get; set; }

    [JsonPropertyName("paymentMethodName")]
    public string? PaymentMethodName { get; set; }

    [JsonPropertyName("paymentType")]
    public string? PaymentType { get; set; }

    [JsonPropertyName("isOnCredit")]
    public bool IsOnCredit { get; set; }

    [JsonPropertyName("amount")]
    [JsonConverter(typeof(FlexibleDecimalConverter))]
    public decimal Amount { get; set; }

    /// <summary>Desconto da conta no momento deste pagamento.</summary>
    [JsonPropertyName("discount")]
    [JsonConverter(typeof(FlexibleDecimalConverter))]
    public decimal Discount { get; set; }

    [JsonPropertyName("discountReason")]
    public string? DiscountReason { get; set; }

    /// <summary>Acréscimo da conta no momento deste pagamento.</summary>
    [JsonPropertyName("surcharge")]
    [JsonConverter(typeof(FlexibleDecimalConverter))]
    public decimal Surcharge { get; set; }

    /// <summary>Taxa de serviço digitada pelo operador; null quando é a calculada.</summary>
    [JsonPropertyName("serviceOverride")]
    public decimal? ServiceOverride { get; set; }

    [JsonPropertyName("allocations")]
    public List<PaymentAllocation> Allocations { get; set; } = [];
}

/// <summary>Quanto de um item foi quitado por um pagamento.</summary>
public sealed class PaymentAllocation
{
    [JsonPropertyName("lineId")]
    public string? LineId { get; set; }

    [JsonPropertyName("name")]
    public string? Name { get; set; }

    [JsonPropertyName("amount")]
    [JsonConverter(typeof(FlexibleDecimalConverter))]
    public decimal Amount { get; set; }
}

/// <summary>Contas da tela de fechar conta (saldo, divisão, valores digitados). Sem UI: testável.</summary>
public static class TableCheckoutMath
{
    private static readonly CultureInfo Pt = CultureInfo.GetCultureInfo("pt-BR");

    public static decimal Round(decimal value) => Math.Round(value, 2, MidpointRounding.AwayFromZero);

    /// <summary>Total = itens + serviço + acréscimo − desconto (nunca negativo).</summary>
    public static decimal Total(decimal subtotal, decimal service, decimal surcharge, decimal discount) =>
        Math.Max(0m, Round(subtotal + service + surcharge - discount));

    public static decimal Balance(decimal total, decimal paid) => Math.Max(0m, Round(total - paid));

    /// <summary>
    /// Divide em partes iguais, arredondando cada uma para o centavo mais próximo; a última absorve a sobra
    /// (R$ 8,00 ÷ 3 = 2,67 + 2,67 + 2,66).
    /// </summary>
    public static IReadOnlyList<decimal> Split(decimal total, int parts)
    {
        if (parts < 1 || parts > 99) throw new ArgumentOutOfRangeException(nameof(parts));
        var cents = (long)Math.Round(Round(total) * 100m, MidpointRounding.AwayFromZero);
        var baseCents = (long)Math.Round((decimal)cents / parts, MidpointRounding.AwayFromZero);
        // Total minúsculo com muitas partes: o arredondamento passaria do total; usa o piso.
        if (baseCents * (parts - 1) > cents) baseCents = cents / parts;
        var result = new decimal[parts];
        for (var i = 0; i < parts; i++) result[i] = baseCents / 100m;
        result[parts - 1] = (cents - baseCents * (parts - 1)) / 100m;
        return result;
    }

    /// <summary>
    /// Aceita "10", "10,50", "R$ 10,50" ou "10%" (percentual de <paramref name="basis"/>).
    /// Devolve null se for inválido ou negativo.
    /// </summary>
    public static decimal? ParseMoney(string? text, decimal basis = 0m)
    {
        if (string.IsNullOrWhiteSpace(text)) return null;
        var s = text.Trim().Replace("R$", "", StringComparison.OrdinalIgnoreCase).Trim();
        var percent = s.EndsWith('%');
        if (percent) s = s[..^1].Trim();
        if (!decimal.TryParse(s, NumberStyles.Number, Pt, out var v) &&
            !decimal.TryParse(s, NumberStyles.Number, CultureInfo.InvariantCulture, out v))
            return null;
        if (v < 0) return null;
        return Round(percent ? basis * v / 100m : v);
    }

    /// <summary>Distribui <paramref name="amount"/> entre as entradas, proporcional ao valor de cada uma.</summary>
    public static IReadOnlyList<ChargeEntry> Scale(IReadOnlyList<ChargeEntry> entries, decimal amount)
    {
        amount = Round(amount);
        var sum = entries.Sum(e => e.Amount);
        if (entries.Count == 0 || sum <= 0 || amount <= 0) return [];

        var result = new List<ChargeEntry>(entries.Count);
        var given = 0m;
        for (var i = 0; i < entries.Count; i++)
        {
            var part = i == entries.Count - 1
                ? Round(amount - given)
                : Round(amount * entries[i].Amount / sum);
            given += part;
            if (part > 0) result.Add(entries[i] with { Amount = part });
        }
        return result;
    }
}
