using System.Globalization;
using System.Text;

namespace GrillFlow.Core;

/// <summary>Busca textual ignorando acentos/diacríticos (água ≈ agua).</summary>
public static class TextSearch
{
    public static bool ContainsIgnoreDiacritics(string? haystack, string? needle)
    {
        if (string.IsNullOrWhiteSpace(needle)) return true;
        if (string.IsNullOrWhiteSpace(haystack)) return false;
        return Fold(haystack).Contains(Fold(needle), StringComparison.Ordinal);
    }

    public static string Fold(string value)
    {
        var normalized = value.Normalize(NormalizationForm.FormD);
        var sb = new StringBuilder(normalized.Length);
        foreach (var ch in normalized)
        {
            if (CharUnicodeInfo.GetUnicodeCategory(ch) == UnicodeCategory.NonSpacingMark)
                continue;
            sb.Append(char.ToLowerInvariant(ch));
        }
        return sb.ToString().Normalize(NormalizationForm.FormC);
    }
}
