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
    /// <summary>Emissão (dia do lançamento).</summary>
    [JsonPropertyName("day")] public string Day { get; set; } = "";
    [JsonPropertyName("dueDay")] public string DueDay { get; set; } = "";
    [JsonPropertyName("paidDay")] public string PaidDay { get; set; } = "";
    [JsonPropertyName("paid")] public bool IsPaid { get; set; }
    [JsonPropertyName("bankAccountId")] public string BankAccountId { get; set; } = "";
    [JsonPropertyName("bankAccountName")] public string BankAccountName { get; set; } = "";
    [JsonPropertyName("paymentMethod")] public string PaymentMethod { get; set; } = "";
    [JsonPropertyName("supplierName")] public string SupplierName { get; set; } = "";
    /// <summary>Perna de uma transferência entre contas (não é receita/despesa e não se edita).</summary>
    [JsonPropertyName("isTransfer")] public bool IsTransfer { get; set; }
    /// <summary>Saldo acumulado do período até este lançamento.</summary>
    [JsonPropertyName("balance")] public decimal Balance { get; set; }

    [JsonIgnore] public bool IsIncome => Type == IncomeType;
    [JsonIgnore] public string DayText => DriverSettlementRules.DayToBr(Day);
    [JsonIgnore] public string DueText => DriverSettlementRules.DayToBr(string.IsNullOrEmpty(DueDay) ? Day : DueDay);
    [JsonIgnore] public bool CanEdit => !IsTransfer;
    [JsonIgnore] public string IssueText => DriverSettlementRules.DayToBr(Day);
    [JsonIgnore] public string PayGlyph => IsPaid ? "👍" : "👎";
    [JsonIgnore] public string PaidText => IsPaid ? DriverSettlementRules.DayToBr(PaidDay) : "";
    [JsonIgnore] public string BalanceText => DriverSettlementRules.Money(Balance);
    /// <summary>Conta/descrição: "Conta — descrição" quando há conta vinculada.</summary>
    [JsonIgnore] public string TitleText => string.IsNullOrWhiteSpace(BankAccountName) ? Description : $"{BankAccountName} · {Description}";
    /// <summary>Valor sem sinal (a cor indica receita/despesa), como na tela de lançamentos.</summary>
    [JsonIgnore] public string ValueText => (IsIncome ? "" : "-") + DriverSettlementRules.Money(Amount);
    [JsonIgnore] public string PayToolTip => IsPaid ? "Marcar como não pago" : "Marcar como pago";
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
