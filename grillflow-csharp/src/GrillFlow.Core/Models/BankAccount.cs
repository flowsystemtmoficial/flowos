using System.Text.Json.Serialization;

namespace GrillFlow.Core.Models;

/// <summary>Conta financeira da loja (Cofre, Banco, Itaú…), com ícone.</summary>
public sealed class BankAccount
{
    public static readonly IReadOnlyList<string> Icons = ["cofre", "banco", "carteira", "cartao"];

    [JsonPropertyName("_id")] public string Id { get; set; } = "";
    [JsonPropertyName("id")] public string? IdAlias { set { if (!string.IsNullOrEmpty(value)) Id = value; } }
    [JsonPropertyName("name")] public string Name { get; set; } = "";
    [JsonPropertyName("icon")] public string Icon { get; set; } = "banco";
    [JsonPropertyName("isDefault")] public bool IsDefault { get; set; }
    [JsonPropertyName("active")] public bool IsActive { get; set; } = true;
    /// <summary>Receitas pagas − despesas pagas vinculadas à conta (calculado no servidor).</summary>
    [JsonPropertyName("balance")] public decimal Balance { get; set; }

    [JsonIgnore] public string BalanceText => DriverSettlementRules.Money(Balance);

    [JsonIgnore] public bool CanDelete => !IsDefault;
    [JsonIgnore] public string StatusText => IsActive ? "Ativa" : "Inativa";

    /// <summary>Glifo (emoji) mostrado na lista para o ícone da conta.</summary>
    [JsonIgnore]
    public string IconGlyph => IconGlyphFor(Icon);

    public static string IconGlyphFor(string? icon) => icon switch
    {
        "cofre" => "👛",
        "carteira" => "👜",
        "cartao" => "💳",
        _ => "🏦",
    };

    public static string? Validate(string? name) =>
        string.IsNullOrWhiteSpace(name) ? "Informe o nome da conta."
        : name.Trim().Length > 60 ? "O nome deve ter até 60 caracteres." : null;
}
