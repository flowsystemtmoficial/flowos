using System.Text.Json.Serialization;

namespace GrillFlow.Core.Models;

/// <summary>Dados cadastrais da loja (identificação, contato, endereço e horário).</summary>
public sealed class StoreProfile
{
    [JsonPropertyName("name")] public string Name { get; set; } = "";
    [JsonPropertyName("description")] public string Description { get; set; } = "";
    [JsonPropertyName("phone")] public string Phone { get; set; } = "";
    [JsonPropertyName("whatsapp")] public string Whatsapp { get; set; } = "";
    [JsonPropertyName("email")] public string Email { get; set; } = "";
    [JsonPropertyName("instagram")] public string Instagram { get; set; } = "";
    [JsonPropertyName("street")] public string Street { get; set; } = "";
    [JsonPropertyName("number")] public string Number { get; set; } = "";
    [JsonPropertyName("complement")] public string Complement { get; set; } = "";
    [JsonPropertyName("neighborhood")] public string Neighborhood { get; set; } = "";
    [JsonPropertyName("city")] public string City { get; set; } = "";
    [JsonPropertyName("state")] public string State { get; set; } = "";
    [JsonPropertyName("zip")] public string Zip { get; set; } = "";
    [JsonPropertyName("hours")] public string Hours { get; set; } = "";
}

public static class StoreProfileRules
{
    /// <summary>Mensagem de erro para o cadastro, ou null se estiver ok (o servidor valida de novo).</summary>
    public static string? Validate(StoreProfile p)
    {
        if (string.IsNullOrWhiteSpace(p.Name)) return "Informe o nome da loja.";
        if (Digits(p.Phone) is { Length: > 0 } ph && ph.Length is < 10 or > 11) return "Telefone inválido (DDD + número).";
        if (Digits(p.Whatsapp) is { Length: > 0 } wa && wa.Length is < 10 or > 11) return "WhatsApp inválido (DDD + número).";
        if (Digits(p.Zip) is { Length: > 0 } z && z.Length != 8) return "CEP inválido.";
        if (!string.IsNullOrWhiteSpace(p.State) && p.State.Trim().Length != 2) return "UF deve ter 2 letras.";
        var email = p.Email.Trim();
        if (email.Length > 0 && (!email.Contains('@') || email.EndsWith('@') || email.StartsWith('@') || !email[(email.IndexOf('@') + 1)..].Contains('.')))
            return "E-mail inválido.";
        return null;
    }

    public static string Digits(string? s) => new((s ?? "").Where(char.IsDigit).ToArray());
}
