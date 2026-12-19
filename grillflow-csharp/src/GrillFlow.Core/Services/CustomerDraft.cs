using GrillFlow.Core.Models;

namespace GrillFlow.Core.Services;

/// <summary>
/// Dados do cadastro de cliente do Delivery. O servidor guarda nome, telefone, e-mail, documento,
/// observação e a lista de endereços (JSON); o texto do primeiro endereço também vai em <c>address</c>.
/// </summary>
public sealed record CustomerDraft(
    string Name,
    string Phone,
    string? Document = null,
    string? Email = null,
    string? Notes = null,
    IReadOnlyList<CustomerAddress>? Addresses = null)
{
    public IReadOnlyList<CustomerAddress> AddressList => Addresses ?? [];

    /// <summary>Devolve a mensagem do primeiro problema, ou null se o cadastro está completo.</summary>
    public string? Validate(bool requireAddress = true)
    {
        if (string.IsNullOrWhiteSpace(Name)) return "Informe o nome do cliente.";
        if (DigitsOf(Phone).Length < 8) return "Informe um telefone válido (com DDD).";
        if (!string.IsNullOrWhiteSpace(Email) && !Email.Contains('@')) return "E-mail inválido.";
        if (requireAddress && AddressList.Count == 0) return "Informe ao menos um endereço.";
        foreach (var address in AddressList)
        {
            var problem = address.Validate();
            if (problem != null) return problem;
        }
        return null;
    }

    public CustomerDraft WithAddress(CustomerAddress address) =>
        this with { Addresses = [.. AddressList, address] };

    public CustomerDraft WithoutAddress(int index) =>
        this with { Addresses = AddressList.Where((_, i) => i != index).ToList() };

    /// <summary>Rascunho a partir de um cliente existente (botão "Editar" e "Novo endereço").</summary>
    public static CustomerDraft FromCustomer(Customer customer) => new(
        customer.Name,
        customer.Phone ?? "",
        customer.Document,
        customer.Email,
        customer.Notes,
        customer.AllAddresses.ToList());

    /// <summary>Payload de <c>grill:customers:create</c> (sem id) ou <c>update</c> (com id).</summary>
    public Dictionary<string, object?> ToPayload(string? id = null)
    {
        var payload = new Dictionary<string, object?>();
        if (!string.IsNullOrWhiteSpace(id)) payload["id"] = id;
        payload["name"] = Name.Trim();
        payload["phone"] = Phone.Trim();
        payload["email"] = Blank(Email);
        payload["document"] = Blank(Document);
        payload["notes"] = Blank(Notes);
        payload["addresses"] = AddressList.Select(a => new Dictionary<string, object?>
        {
            ["street"] = a.Street.Trim(),
            ["number"] = Blank(a.Number),
            ["complement"] = Blank(a.Complement),
            ["neighborhood"] = Blank(a.Neighborhood),
            ["city"] = Blank(a.City),
            ["reference"] = Blank(a.Reference),
        }).ToList();
        return payload;
    }

    private static string? Blank(string? s) => string.IsNullOrWhiteSpace(s) ? null : s.Trim();

    private static string DigitsOf(string? s) => new((s ?? "").Where(char.IsDigit).ToArray());
}
