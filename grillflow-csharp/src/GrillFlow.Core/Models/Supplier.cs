using System.Text.Json.Serialization;

namespace GrillFlow.Core.Models;

/// <summary>Fornecedor de insumos/produtos da loja.</summary>
public sealed class Supplier
{
    [JsonPropertyName("_id")] public string Id { get; set; } = "";
    [JsonPropertyName("id")] public string? IdAlias { set { if (!string.IsNullOrEmpty(value)) Id = value; } }
    [JsonPropertyName("name")] public string Name { get; set; } = "";
    [JsonPropertyName("document")] public string? Document { get; set; }
    [JsonPropertyName("contact")] public string? Contact { get; set; }
    [JsonPropertyName("phone")] public string? Phone { get; set; }
    [JsonPropertyName("email")] public string? Email { get; set; }
    [JsonPropertyName("notes")] public string? Notes { get; set; }

    /// <summary>Linha de resumo para a lista: documento, contato, telefone e e-mail que existirem.</summary>
    [JsonIgnore]
    public string Summary => string.Join(" · ", new[]
    {
        SupplierRules.FormatDocument(Document), Contact?.Trim(), SupplierRules.FormatPhone(Phone), Email?.Trim(),
    }.Where(s => !string.IsNullOrWhiteSpace(s)));
}

public static class SupplierRules
{
    public static string FormatDocument(string? raw)
    {
        var d = StoreProfileRules.Digits(raw);
        return d.Length switch
        {
            14 => $"{d[..2]}.{d[2..5]}.{d[5..8]}/{d[8..12]}-{d[12..]}",
            11 => $"{d[..3]}.{d[3..6]}.{d[6..9]}-{d[9..]}",
            _ => d,
        };
    }

    public static string FormatPhone(string? raw)
    {
        var d = StoreProfileRules.Digits(raw);
        return d.Length switch
        {
            11 => $"({d[..2]}) {d[2..7]}-{d[7..]}",
            10 => $"({d[..2]}) {d[2..6]}-{d[6..]}",
            _ => d,
        };
    }

    public static bool IsValidCpf(string? value)
    {
        var d = StoreProfileRules.Digits(value);
        if (d.Length != 11 || d.All(c => c == d[0])) return false;
        return Check(d, 9) && Check(d, 10);

        static bool Check(string d, int len)
        {
            var sum = 0;
            for (var i = 0; i < len; i++) sum += (d[i] - '0') * (len + 1 - i);
            var r = sum * 10 % 11;
            return (r == 10 ? 0 : r) == d[len] - '0';
        }
    }

    /// <summary>Mensagem do primeiro problema, ou null (o servidor valida de novo).</summary>
    public static string? Validate(string name, string document, string phone, string email)
    {
        if (string.IsNullOrWhiteSpace(name)) return "Informe o nome do fornecedor.";
        var doc = StoreProfileRules.Digits(document);
        if (doc.Length > 0 && !(doc.Length == 14 ? FiscalProfileRules.IsValidCnpj(doc) : doc.Length == 11 && IsValidCpf(doc)))
            return "CPF/CNPJ inválido.";
        if (StoreProfileRules.Digits(phone) is { Length: > 0 } p && p.Length is < 10 or > 11) return "Telefone inválido (DDD + número).";
        var e = email.Trim();
        if (e.Length > 0 && (!e.Contains('@') || e.StartsWith('@') || e.EndsWith('@') || !e[(e.IndexOf('@') + 1)..].Contains('.')))
            return "E-mail inválido.";
        return null;
    }
}
