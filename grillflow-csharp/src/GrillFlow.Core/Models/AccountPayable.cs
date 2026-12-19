using System.Text.Json.Serialization;

namespace GrillFlow.Core.Models;

/// <summary>Conta a pagar (despesa com vencimento).</summary>
public sealed class AccountPayable
{
    [JsonPropertyName("_id")] public string Id { get; set; } = "";
    [JsonPropertyName("id")] public string? IdAlias { set { if (!string.IsNullOrEmpty(value)) Id = value; } }
    [JsonPropertyName("supplierId")] public string? SupplierId { get; set; }
    [JsonPropertyName("supplierName")] public string? SupplierName { get; set; }
    [JsonPropertyName("description")] public string Description { get; set; } = "";
    [JsonPropertyName("category")] public string? Category { get; set; }
    [JsonPropertyName("amount")] public decimal Amount { get; set; }
    [JsonPropertyName("amountPaid")] public decimal AmountPaid { get; set; }
    [JsonPropertyName("remaining")] public decimal Remaining { get; set; }
    [JsonPropertyName("dueDate")] public string DueDate { get; set; } = "";
    [JsonPropertyName("status")] public string Status { get; set; } = "aberto";
    [JsonPropertyName("notes")] public string? Notes { get; set; }

    [JsonIgnore] public bool IsPaid => Status == "pago";
    [JsonIgnore] public bool IsOverdue => Status == "vencido";
    [JsonIgnore] public bool CanEdit => AmountPaid <= 0;
    [JsonIgnore] public bool CanPay => !IsPaid;
    [JsonIgnore] public string DueText => DriverSettlementRules.DayToBr(DueDate);

    [JsonIgnore]
    public string StatusText => Status switch
    {
        "pago" => "Pago",
        "vencido" => AmountPaid > 0 ? "Vencida (parcial)" : "Vencida",
        _ => AmountPaid > 0 ? "Parcial" : "A vencer",
    };

    /// <summary>Linha de apoio: fornecedor, categoria, vencimento e quanto falta.</summary>
    [JsonIgnore]
    public string Summary => string.Join(" · ", new[]
    {
        SupplierName?.Trim(), Category?.Trim(), $"vence {DueText}",
        AmountPaid > 0 && !IsPaid ? $"pago {DriverSettlementRules.Money(AmountPaid)}" : null,
    }.Where(s => !string.IsNullOrWhiteSpace(s)));

    [JsonIgnore] public string AmountText => DriverSettlementRules.Money(Amount);
    [JsonIgnore] public string RemainingText => DriverSettlementRules.Money(Remaining);
}
