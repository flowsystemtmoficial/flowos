using System.Globalization;
using System.Text.Json.Serialization;

namespace GrillFlow.Core.Services;

/// <summary>Quanto o sistema espera em uma forma de pagamento no fechamento.</summary>
public sealed class CaixaPaymentTotal
{
    [JsonPropertyName("method")] public string? Method { get; set; }
    [JsonPropertyName("type")] public string? Type { get; set; }
    [JsonPropertyName("total")] public decimal Total { get; set; }
}

/// <summary>Resposta de grill:caixa:closingPreview.</summary>
public sealed class CaixaClosingPreview
{
    [JsonPropertyName("caixaId")] public string CaixaId { get; set; } = "";
    [JsonPropertyName("openedAt")] public long? OpenedAt { get; set; }
    [JsonPropertyName("openedBy")] public string? OpenedBy { get; set; }
    [JsonPropertyName("initialBalance")] public decimal InitialBalance { get; set; }
    [JsonPropertyName("cashExpected")] public decimal CashExpected { get; set; }
    [JsonPropertyName("byPayment")] public List<CaixaPaymentTotal> ByPayment { get; set; } = [];
}

/// <summary>Valor contado pelo operador em uma forma de pagamento (vai para o servidor).</summary>
public sealed record CaixaCountedPayment(string Method, decimal Amount);

/// <summary>Dados informados no diálogo de fechamento.</summary>
public sealed record CaixaClosingResult(IReadOnlyList<CaixaCountedPayment> Counted, string? Notes, decimal CashDifference);

/// <summary>Linha da conferência: esperado × contado numa forma de pagamento.</summary>
public sealed record CaixaClosingLine(string Method, bool IsCash, decimal Expected);

/// <summary>Regras da conferência de fechamento de caixa (sem UI).</summary>
public static class CaixaClosingDraft
{
    public const string CashLabel = "Dinheiro";

    private static readonly CultureInfo Pt = CultureInfo.GetCultureInfo("pt-BR");

    /// <summary>Dinheiro primeiro (saldo do caixa); as demais formas com o total vendido, sem repetir dinheiro.</summary>
    public static IReadOnlyList<CaixaClosingLine> BuildLines(CaixaClosingPreview preview)
    {
        var lines = new List<CaixaClosingLine> { new(CashLabel, true, preview.CashExpected) };
        foreach (var group in preview.ByPayment
                     .Where(p => !IsCash(p) && !string.IsNullOrWhiteSpace(p.Method))
                     .GroupBy(p => p.Method!.Trim(), StringComparer.OrdinalIgnoreCase)
                     .OrderBy(g => g.Key, StringComparer.CurrentCultureIgnoreCase))
        {
            lines.Add(new CaixaClosingLine(group.Key, false, group.Sum(p => p.Total)));
        }

        return lines;
    }

    /// <summary>Quando offline não há vendas por forma: só a conferência em dinheiro.</summary>
    public static CaixaClosingPreview OfflinePreview(string caixaId, decimal cashExpected, decimal initialBalance, long? openedAt, string? openedBy) =>
        new() { CaixaId = caixaId, CashExpected = cashExpected, InitialBalance = initialBalance, OpenedAt = openedAt, OpenedBy = openedBy };

    private static bool IsCash(CaixaPaymentTotal p) =>
        string.Equals(p.Type, "cash", StringComparison.OrdinalIgnoreCase)
        || string.Equals(p.Method?.Trim(), CashLabel, StringComparison.OrdinalIgnoreCase);

    /// <summary>Campo vazio = não contou (usa o esperado); valor inválido ou negativo é erro.</summary>
    public static bool TryParseCounted(string? raw, out decimal? amount)
    {
        amount = null;
        if (string.IsNullOrWhiteSpace(raw)) return true;
        if (!CaixaOpeningDraft.TryParseBalance(raw, out var value)) return false;
        amount = value;
        return true;
    }

    /// <summary>contado − esperado.</summary>
    public static decimal Difference(decimal expected, decimal counted) => counted - expected;

    /// <summary>Monta o resultado. rawCounts: mesma ordem de lines; vazio assume o esperado.</summary>
    public static string? Validate(
        IReadOnlyList<CaixaClosingLine> lines,
        IReadOnlyList<string?> rawCounts,
        string? notes,
        out CaixaClosingResult? result)
    {
        result = null;
        var counted = new List<CaixaCountedPayment>();
        var cashDifference = 0m;

        for (var i = 0; i < lines.Count; i++)
        {
            var line = lines[i];
            var raw = i < rawCounts.Count ? rawCounts[i] : null;
            if (!TryParseCounted(raw, out var amount))
                return $"Valor inválido em {line.Method}. Use, por exemplo, 100,00.";

            var value = amount ?? line.Expected;
            counted.Add(new CaixaCountedPayment(line.Method, value));
            if (line.IsCash) cashDifference = Difference(line.Expected, value);
        }

        result = new CaixaClosingResult(counted, CaixaOpeningDraft.NormalizeNotes(notes), cashDifference);
        return null;
    }

    public static string Money(decimal value) => value.ToString("C", Pt);
}
