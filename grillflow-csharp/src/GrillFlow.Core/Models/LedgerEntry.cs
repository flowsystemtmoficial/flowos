using System.Text.Json.Serialization;

namespace GrillFlow.Core.Models;

/// <summary>Lançamento financeiro avulso (receita ou despesa).</summary>
public sealed class LedgerEntry
{
    public const string IncomeType = "income";
    public const string ExpenseType = "expense";

    [JsonPropertyName("id")] public string Id { get; set; } = "";
    [JsonPropertyName("type")] public string Type { get; set; } = ExpenseType;
    [JsonPropertyName("amount")] public decimal Amount { get; set; }
    [JsonPropertyName("description")] public string Description { get; set; } = "";
    [JsonPropertyName("category")] public string Category { get; set; } = "";
    [JsonPropertyName("day")] public string Day { get; set; } = "";

    [JsonIgnore] public bool IsIncome => Type == IncomeType;
    [JsonIgnore] public string DayText => DriverSettlementRules.DayToBr(Day);
    [JsonIgnore] public string CategoryText => string.IsNullOrWhiteSpace(Category) ? "Sem categoria" : Category;

    /// <summary>Receita com +, despesa com −.</summary>
    [JsonIgnore]
    public string AmountText => (IsIncome ? "+ " : "− ") + DriverSettlementRules.Money(Amount);
}

public sealed class LedgerResult
{
    [JsonPropertyName("income")] public decimal Income { get; set; }
    [JsonPropertyName("expense")] public decimal Expense { get; set; }
    [JsonPropertyName("balance")] public decimal Balance { get; set; }
    [JsonPropertyName("entries")] public List<LedgerEntry> Entries { get; set; } = [];
}
