using System.Text.Json.Serialization;

namespace GrillFlow.Core.Models;

/// <summary>Dados fiscais da empresa (somente cadastro; não emite nota).</summary>
public sealed class FiscalProfile
{
    [JsonPropertyName("legalName")] public string LegalName { get; set; } = "";
    [JsonPropertyName("tradeName")] public string TradeName { get; set; } = "";
    [JsonPropertyName("cnpj")] public string Cnpj { get; set; } = "";
    [JsonPropertyName("stateRegistration")] public string StateRegistration { get; set; } = "";
    [JsonPropertyName("municipalRegistration")] public string MunicipalRegistration { get; set; } = "";
    [JsonPropertyName("taxRegime")] public string TaxRegime { get; set; } = "";
    [JsonPropertyName("street")] public string Street { get; set; } = "";
    [JsonPropertyName("number")] public string Number { get; set; } = "";
    [JsonPropertyName("complement")] public string Complement { get; set; } = "";
    [JsonPropertyName("neighborhood")] public string Neighborhood { get; set; } = "";
    [JsonPropertyName("city")] public string City { get; set; } = "";
    [JsonPropertyName("state")] public string State { get; set; } = "";
    [JsonPropertyName("zip")] public string Zip { get; set; } = "";
}

public sealed record TaxRegimeOption(string Code, string Label);

public static class FiscalProfileRules
{
    public static readonly IReadOnlyList<TaxRegimeOption> Regimes =
    [
        new("", "Não informado"),
        new("mei", "MEI"),
        new("simples", "Simples Nacional"),
        new("presumido", "Lucro Presumido"),
        new("real", "Lucro Real"),
    ];

    /// <summary>CNPJ válido pelos dígitos verificadores (aceita máscara).</summary>
    public static bool IsValidCnpj(string? value)
    {
        var d = StoreProfileRules.Digits(value);
        if (d.Length != 14 || d.All(c => c == d[0])) return false;
        return Check(d, 12) && Check(d, 13);

        static bool Check(string d, int len)
        {
            int[] w = len == 12 ? [5, 4, 3, 2, 9, 8, 7, 6, 5, 4, 3, 2] : [6, 5, 4, 3, 2, 9, 8, 7, 6, 5, 4, 3, 2];
            var sum = 0;
            for (var i = 0; i < len; i++) sum += (d[i] - '0') * w[i];
            var r = sum % 11;
            return (r < 2 ? 0 : 11 - r) == d[len] - '0';
        }
    }

    public static string? Validate(FiscalProfile p)
    {
        if (string.IsNullOrWhiteSpace(p.LegalName)) return "Informe a razão social.";
        if (!IsValidCnpj(p.Cnpj)) return "CNPJ inválido.";
        var ie = p.StateRegistration.Trim().ToUpperInvariant();
        if (ie.Length > 0 && ie != "ISENTO" && (ie.Length < 5 || ie.Any(c => !char.IsDigit(c) && c is not ('.' or '-' or '/'))))
            return "Inscrição estadual inválida (use os números ou ISENTO).";
        if (StoreProfileRules.Digits(p.Zip) is { Length: > 0 } z && z.Length != 8) return "CEP inválido.";
        if (!string.IsNullOrWhiteSpace(p.State) && p.State.Trim().Length != 2) return "UF deve ter 2 letras.";
        return null;
    }
}
