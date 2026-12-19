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
            return "Informe um valor válido, por exemplo 100,00.";
        result = new CaixaOpeningResult(balance, NormalizeNotes(notes));
        return null;
    }
}
