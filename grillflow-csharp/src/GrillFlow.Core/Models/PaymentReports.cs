using System.Text.Json.Serialization;

namespace GrillFlow.Core.Models;

/// <summary>Tipos de forma de pagamento aceitos pelo servidor, com o rótulo em português.</summary>
public static class PaymentTypes
{
    public static readonly IReadOnlyList<(string Code, string Label)> All =
    [
        ("cash", "Dinheiro"), ("pix", "Pix"), ("debit", "Cartão de débito"), ("credit", "Cartão de crédito"),
        ("credit_account", "Fiado (conta do cliente)"), ("voucher", "Vale / ticket"), ("other", "Outro"),
    ];

    public static string Label(string? code) =>
        All.FirstOrDefault(t => string.Equals(t.Code, code, StringComparison.OrdinalIgnoreCase)).Label ?? "Outro";

    public static string CodeOf(string? label) =>
        All.FirstOrDefault(t => t.Label == label).Code ?? "other";
}

public sealed class PaymentLine
{
    [JsonPropertyName("method")] public string Method { get; set; } = "";
    [JsonPropertyName("type")] public string Type { get; set; } = "other";
    [JsonPropertyName("count")] public int Count { get; set; }
    [JsonPropertyName("total")] public decimal Total { get; set; }
    [JsonPropertyName("percent")] public decimal Percent { get; set; }

    [JsonIgnore] public string TypeText => PaymentTypes.Label(Type);
    [JsonIgnore] public string TotalText => DriverSettlementRules.Money(Total);
    [JsonIgnore] public string PercentText => $"{Percent:0.#}%".Replace('.', ',');
}

/// <summary>Vendas recebidas por forma de pagamento (grill:reports:paymentsPeriod).</summary>
public sealed class PaymentsReport
{
    [JsonPropertyName("total")] public decimal Total { get; set; }
    [JsonPropertyName("count")] public int Count { get; set; }
    /// <summary>Quantidade e valor das vendas do filtro (inclui fiado), para o rodapé "Totais das vendas".</summary>
    [JsonPropertyName("salesCount")] public int SalesCount { get; set; }
    [JsonPropertyName("salesTotal")] public decimal SalesTotal { get; set; }
    [JsonPropertyName("rows")] public List<PaymentLine> Rows { get; set; } = [];
}

/// <summary>Um turno de caixa (frente de caixa), aberto ou fechado (grill:caixa:list).</summary>
public sealed class CaixaShift
{
    [JsonPropertyName("id")] public string Id { get; set; } = "";
    [JsonPropertyName("status")] public string Status { get; set; } = "";
    [JsonPropertyName("openedBy")] public string? OpenedBy { get; set; }
    [JsonPropertyName("closedBy")] public string? ClosedBy { get; set; }
    [JsonPropertyName("openedAt")] public long? OpenedAt { get; set; }
    [JsonPropertyName("closedAt")] public long? ClosedAt { get; set; }
    [JsonPropertyName("initialBalance")] public decimal InitialBalance { get; set; }
    [JsonPropertyName("currentBalance")] public decimal CurrentBalance { get; set; }
    [JsonPropertyName("salesTotal")] public decimal SalesTotal { get; set; }
    [JsonPropertyName("salesCount")] public int SalesCount { get; set; }

    [JsonIgnore] public bool IsOpen => string.Equals(Status, "aberto", StringComparison.OrdinalIgnoreCase);
    [JsonIgnore] public string StatusText => IsOpen ? "Aberto" : "Fechado";
    [JsonIgnore] public string OpenedText => Stamp(OpenedAt);
    [JsonIgnore] public string ClosedText => Stamp(ClosedAt);
    [JsonPropertyName("openedByName")] public string? OpenedByName { get; set; }
    [JsonPropertyName("closedByName")] public string? ClosedByName { get; set; }
    /// <summary>Dinheiro contado − saldo do sistema no fechamento; null sem contagem.</summary>
    [JsonPropertyName("cashDifference")] public decimal? CashDifference { get; set; }

    [JsonIgnore] public string OpenedByText => Person(OpenedByName, OpenedBy);
    [JsonIgnore] public string ClosedByText => IsOpen ? "—" : Person(ClosedByName, ClosedBy);
    [JsonIgnore] public bool CanDelete => !IsOpen;
    [JsonIgnore] public string CashDifferenceText => IsOpen ? "—"
        : CashDifference is not { } d ? "não conferida"
        : d == 0 ? "sem diferença"
        : $"{(d > 0 ? "sobrou" : "faltou")} {DriverSettlementRules.Money(Math.Abs(d))}";

    private static string Person(string? name, string? login) =>
        !string.IsNullOrWhiteSpace(name) ? name
        : !string.IsNullOrWhiteSpace(login) ? login
        : "não registrado";
    [JsonPropertyName("openingDifference")] public decimal? OpeningDifference { get; set; }

    [JsonIgnore] public string InitialText => OpeningDifference is { } d && d != 0
        ? $"{DriverSettlementRules.Money(InitialBalance)} (diferença {(d > 0 ? "+" : "-")}{DriverSettlementRules.Money(Math.Abs(d))})"
        : DriverSettlementRules.Money(InitialBalance);
    [JsonIgnore] public string BalanceText => DriverSettlementRules.Money(CurrentBalance);
    [JsonIgnore] public string SalesText => $"{DriverSettlementRules.Money(SalesTotal)} ({SalesCount})";

    private static string Stamp(long? ms) => ms is null
        ? "—"
        : DateTimeOffset.FromUnixTimeMilliseconds(ms.Value).ToLocalTime().ToString("dd/MM/yyyy HH:mm");
}
