using System.Globalization;

namespace GrillFlow.Core.Services;

/// <summary>Cálculo do reajuste de preços em lote (percentual ou valor fixo).</summary>
public static class PriceAdjustment
{
    /// <summary>Aplica o reajuste e arredonda a centavos. Nunca devolve preço negativo.</summary>
    public static decimal Apply(decimal price, decimal amount, bool percent)
    {
        var result = percent ? price * (1 + amount / 100m) : price + amount;
        return Math.Max(0m, Math.Round(result, 2, MidpointRounding.AwayFromZero));
    }

    /// <summary>Lê "5", "5,5", "5.5" ou "-10" (aceita vírgula ou ponto). Vazio/inválido → false.</summary>
    public static bool TryParseAmount(string? text, out decimal value)
    {
        value = 0m;
        if (string.IsNullOrWhiteSpace(text)) return false;
        var normalized = text.Trim().Replace("R$", "", StringComparison.OrdinalIgnoreCase).Replace(" ", "");
        // "1.234,50" → milhar com ponto e decimal com vírgula.
        if (normalized.Contains(',')) normalized = normalized.Replace(".", "").Replace(',', '.');
        return decimal.TryParse(normalized, NumberStyles.Number | NumberStyles.AllowLeadingSign,
            CultureInfo.InvariantCulture, out value);
    }
}
