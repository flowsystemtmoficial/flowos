using System.Text.Json.Serialization;

namespace GrillFlow.Core.Models;

/// <summary>Categoria financeira (receita ou despesa) usada para classificar lançamentos.</summary>
public sealed class FinanceCategory
{
    public const string IncomeType = "receita";
    public const string ExpenseType = "despesa";

    [JsonPropertyName("_id")] public string Id { get; set; } = "";
    [JsonPropertyName("id")] public string? IdAlias { set { if (!string.IsNullOrEmpty(value)) Id = value; } }
    [JsonPropertyName("name")] public string Name { get; set; } = "";
    [JsonPropertyName("type")] public string Type { get; set; } = ExpenseType;
    [JsonPropertyName("active")] public bool Active { get; set; } = true;
    /// <summary>Grupo no DRE (ver <see cref="DreRules.Groups"/>); vazio = padrão.</summary>
    [JsonPropertyName("dreGroup")] public string? DreGroup { get; set; }

    /// <summary>Cor da categoria (<c>#RRGGBB</c>); vazio = padrão.</summary>
    [JsonPropertyName("color")] public string? Color { get; set; }
    /// <summary>Id da categoria pai quando é subcategoria (só 1 nível).</summary>
    [JsonPropertyName("parentId")] public string? ParentId { get; set; }
    [JsonPropertyName("sortOrder")] public int SortOrder { get; set; }

    [JsonIgnore] public bool IsSubcategory => !string.IsNullOrEmpty(ParentId);
    [JsonIgnore] public string DreGroupLabel => DreRules.GroupLabel(DreGroup);
    [JsonIgnore] public bool HasDreGroup => !string.IsNullOrEmpty(DreGroup);

    [JsonIgnore] public bool IsExpense => Type != IncomeType;
    [JsonIgnore] public string TypeLabel => IsExpense ? "Despesa" : "Receita";
}
