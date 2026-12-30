using System.Globalization;

namespace GrillFlow.Core.Services;

/// <summary>Dados informados no diálogo de abertura de caixa.</summary>
public sealed record CaixaOpeningResult(decimal Balance, string? Notes);

/// <summary>Validação do valor e das observações da abertura de caixa.</summary>
public static class CaixaOpeningDraft
{
    public const int MaxNotesLength = 500;

    private static readonly CultureInfo Pt = CultureInfo.GetCultureInfo("pt-BR");

    public static bool TryParseBalance(string? raw, out decimal balance)
    {
        balance = 0;
        if (string.IsNullOrWhiteSpace(raw)) return false;
        var text = raw.Replace("R$", "", StringComparison.OrdinalIgnoreCase).Trim();
        return decimal.TryParse(text, NumberStyles.Number, Pt, out balance) && balance >= 0;
    }

    /// <summary>Texto do campo de valor para um saldo (ex.: 100,00).</summary>
    public static string FormatBalance(decimal balance) => balance.ToString("N2", Pt);

    /// <summary>Texto da diferença entre o contado agora e o último caixa; null se o campo não é um valor ou bate.</summary>
    public static string? DifferenceText(string? rawBalance, decimal? lastBalance)
    {
        if (lastBalance is not { } last || !TryParseBalance(rawBalance, out var balance)) return null;
        var difference = balance - last;
        if (difference == 0) return null;
        var sign = difference > 0 ? "+" : "-";
        return $"Diferença para o último caixa: {sign}{CaixaClosingDraft.Money(Math.Abs(difference))}";
    }

    /// <summary>Observação aparada; vazia vira null e o excesso é cortado.</summary>
    public static string? NormalizeNotes(string? notes)
    {
        var text = notes?.Trim();
        if (string.IsNullOrEmpty(text)) return null;
        return text.Length > MaxNotesLength ? text[..MaxNotesLength] : text;
    }

    public static string? Validate(string? rawBalance, string? notes, out CaixaOpeningResult? result)
    {
        result = null;
        if (!TryParseBalance(rawBalance, out var balance))
            return "Conte o dinheiro e informe o valor. Se a gaveta está vazia, digite 0.";
        result = new CaixaOpeningResult(balance, NormalizeNotes(notes));
        return null;
    }
}
