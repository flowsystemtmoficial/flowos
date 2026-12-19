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

    [JsonIgnore] public bool IsExpense => Type != IncomeType;
    [JsonIgnore] public string TypeLabel => IsExpense ? "Despesa" : "Receita";
}
