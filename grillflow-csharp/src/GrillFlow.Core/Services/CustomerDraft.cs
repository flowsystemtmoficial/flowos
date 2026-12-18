namespace GrillFlow.Core.Services;

/// <summary>
/// Dados digitados no cadastro rápido de cliente do Delivery.
/// O servidor guarda nome, telefone, e-mail, endereço (texto) e observações; os campos
/// estruturados são compostos nesses textos para não exigir mudança de schema.
/// </summary>
public sealed record CustomerDraft(
    string Name,
    string Phone,
    string? Document = null,
    string? Email = null,
    string? Street = null,
    string? Number = null,
    string? Complement = null,
    string? Neighborhood = null,
    string? City = null,
    string? Reference = null)
{
    /// <summary>Devolve a mensagem do primeiro problema, ou null se o cadastro está completo.</summary>
    public string? Validate()
    {
        if (string.IsNullOrWhiteSpace(Name)) return "Informe o nome do cliente.";
        if (DigitsOf(Phone).Length < 8) return "Informe um telefone válido (com DDD).";
        if (string.IsNullOrWhiteSpace(Street)) return "Informe o endereço.";
        if (string.IsNullOrWhiteSpace(Number)) return "Informe o número do endereço (ou S/N).";
        if (string.IsNullOrWhiteSpace(Neighborhood)) return "Informe o bairro.";
        if (string.IsNullOrWhiteSpace(City)) return "Informe a cidade.";
        if (!string.IsNullOrWhiteSpace(Email) && !Email.Contains('@')) return "E-mail inválido.";
        return null;
    }

    /// <summary>"Rua das Flores, 120 - apto 3 - Centro - Canoas".</summary>
    public string ComposeAddress()
    {
        var first = string.Join(", ", new[] { Street, Number }.Select(Clean).Where(s => s.Length > 0));
        return string.Join(" - ",
            new[] { first, Clean(Complement), Clean(Neighborhood), Clean(City) }.Where(s => s.Length > 0));
    }

    /// <summary>Linhas livres para o campo de observações do cliente (CPF/CNPJ e referência).</summary>
    public string? ComposeNotes()
    {
        var lines = new List<string>();
        if (!string.IsNullOrWhiteSpace(Document)) lines.Add($"CPF/CNPJ: {Document.Trim()}");
        if (!string.IsNullOrWhiteSpace(Reference)) lines.Add($"Referência: {Reference.Trim()}");
        return lines.Count == 0 ? null : string.Join("\n", lines);
    }

    /// <summary>Payload de <c>grill:customers:create</c>.</summary>
    public Dictionary<string, object?> ToPayload() => new()
    {
        ["name"] = Name.Trim(),
        ["phone"] = Phone.Trim(),
        ["email"] = string.IsNullOrWhiteSpace(Email) ? null : Email.Trim(),
        ["address"] = ComposeAddress(),
        ["notes"] = ComposeNotes(),
    };

    private static string Clean(string? s) => (s ?? "").Trim();

    private static string DigitsOf(string? s) => new((s ?? "").Where(char.IsDigit).ToArray());
}
