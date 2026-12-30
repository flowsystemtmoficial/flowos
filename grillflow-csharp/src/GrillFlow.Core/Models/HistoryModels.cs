using System.Globalization;
using System.Text.Json;
using System.Text.Json.Serialization;

namespace GrillFlow.Core.Models;

/// <summary>Linha das telas Finalizadas/Canceladas: duas colunas próprias de cada tela e o turno do caixa.</summary>
public interface IHistoryRow
{
    string Col2Text { get; }
    string Col3Text { get; }
    string? ShiftId { get; }
    string ShiftLabel { get; }
}

/// <summary>Venda de mesa finalizada (grill:sales:list).</summary>
public sealed class MesaSaleSummary : IHistoryRow
{
    private static readonly CultureInfo Pt = CultureInfo.GetCultureInfo("pt-BR");

    [JsonPropertyName("_id")]
    public string Id { get; set; } = "";

    [JsonPropertyName("tableNumber")]
    public int? TableNumber { get; set; }

    [JsonPropertyName("comandaNumber")]
    public int? ComandaNumber { get; set; }

    [JsonPropertyName("subtotal")]
    public decimal Subtotal { get; set; }

    [JsonPropertyName("serviceFee")]
    public decimal ServiceFee { get; set; }

    [JsonPropertyName("discount")]
    public decimal Discount { get; set; }

    [JsonPropertyName("total")]
    public decimal Total { get; set; }

    [JsonPropertyName("createdAt")]
    public long? CreatedAt { get; set; }

    [JsonPropertyName("notes")]
    public string? Notes { get; set; }

    [JsonPropertyName("waiterName")]
    public string? WaiterName { get; set; }

    [JsonPropertyName("paymentMethodName")]
    public string? PaymentMethodName { get; set; }

    [JsonPropertyName("shiftId")]
    public string? ShiftId { get; set; }

    [JsonPropertyName("shiftOpenedAt")]
    public long? ShiftOpenedAt { get; set; }

    [JsonPropertyName("shiftOperator")]
    public string? ShiftOperator { get; set; }

    [JsonIgnore] public string Col2Text => HistoryFormat.OrDash(WaiterName);
    [JsonIgnore] public string Col3Text => HistoryFormat.OrDash(PaymentMethodName);
    [JsonIgnore] public string ShiftLabel => HistoryFormat.Shift(ShiftOpenedAt, ShiftOperator);

    [JsonIgnore] public string PedidoText => TableNumber is int t ? $"Mesa: {t}" : ComandaNumber is int c ? $"Comanda: {c}" : "Venda";
    [JsonIgnore] public string MesaText => TableNumber?.ToString(Pt) ?? "";
    [JsonIgnore] public string ComandaText => ComandaNumber?.ToString(Pt) ?? "";
    [JsonIgnore] public string DateText => HistoryFormat.DateTime(CreatedAt);
    [JsonIgnore] public string Consumidor => HistoryFormat.Consumer(Notes);
    [JsonIgnore] public string SubtotalText => HistoryFormat.Money(Subtotal);
    [JsonIgnore] public string ServiceFeeText => HistoryFormat.Money(ServiceFee);
    [JsonIgnore] public string DiscountText => HistoryFormat.Money(Discount);
    [JsonIgnore] public string TotalText => HistoryFormat.Money(Total);
}

public sealed class SaleItemDetail
{
    [JsonPropertyName("productName")]
    public string ProductName { get; set; } = "";

    [JsonPropertyName("quantity")]
    public decimal Quantity { get; set; } = 1;

    [JsonPropertyName("unitPrice")]
    public decimal UnitPrice { get; set; }

    [JsonIgnore]
    public string Line =>
        $"{Quantity.ToString("0.##", CultureInfo.GetCultureInfo("pt-BR"))}× {ProductName} — {HistoryFormat.Money(Quantity * UnitPrice)}";
}

public sealed class SaleDetail
{
    [JsonPropertyName("items")]
    public List<SaleItemDetail> Items { get; set; } = [];
}

/// <summary>Pedido de mesa cancelado (grill:orders:listCancelled).</summary>
public sealed class CancelledTableOrder
{
    [JsonPropertyName("_id")]
    public string Id { get; set; } = "";

    [JsonPropertyName("tableNumber")]
    public int? TableNumber { get; set; }

    [JsonPropertyName("items")]
    public JsonElement Items { get; set; }

    [JsonPropertyName("ident")]
    public string? Ident { get; set; }

    [JsonPropertyName("waiterName")]
    public string? WaiterName { get; set; }

    [JsonPropertyName("cancelReason")]
    public string? CancelReason { get; set; }

    [JsonPropertyName("createdAt")]
    public long? CreatedAt { get; set; }

    [JsonPropertyName("cancelledAt")]
    public long? CancelledAt { get; set; }

    [JsonPropertyName("cancelledBy")]
    public string? CancelledBy { get; set; }

    [JsonPropertyName("shiftId")]
    public string? ShiftId { get; set; }

    [JsonPropertyName("shiftOpenedAt")]
    public long? ShiftOpenedAt { get; set; }

    [JsonPropertyName("shiftOperator")]
    public string? ShiftOperator { get; set; }

    public IReadOnlyList<OrderLineItem> ParsedItems() => GrillOrder.ParseItems(Items);
}

/// <summary>Uma mesa cancelada (pedidos do mesmo cancelamento agrupados) pronta para a tabela.</summary>
public sealed class CancelledTableRow : IHistoryRow
{
    public string? CancelledBy { get; init; }
    public string? ShiftId { get; init; }
    public long? ShiftOpenedAt { get; init; }
    public string? ShiftOperator { get; init; }
    public string Col2Text => HistoryFormat.OrDash(CancelReason);
    public string Col3Text => HistoryFormat.OrDash(CancelledBy);
    public string ShiftLabel => HistoryFormat.Shift(ShiftOpenedAt, ShiftOperator);

    public int? TableNumber { get; init; }
    public string? Ident { get; init; }
    public string? WaiterName { get; init; }
    public string? CancelReason { get; init; }
    public long? CancelledAt { get; init; }
    public int ItemCount { get; init; }
    public decimal Total { get; init; }
    public IReadOnlyList<OrderLineItem> Lines { get; init; } = [];

    public string PedidoText => TableNumber is int t ? $"Mesa: {t}" : "Mesa";

    /// <summary>"Motivo: …" para a tabela; vazio quando o cancelamento não teve motivo.</summary>
    public string ReasonLine => string.IsNullOrWhiteSpace(CancelReason) ? "" : $"Motivo: {CancelReason!.Trim()}";
    public string MesaText => TableNumber?.ToString(CultureInfo.InvariantCulture) ?? "";
    public string DateText => HistoryFormat.DateTime(CancelledAt);
    public string Consumidor => string.IsNullOrWhiteSpace(Ident) ? "Consumidor não identificado" : Ident!;
    public string TotalText => HistoryFormat.Money(Total);
    public string SubtotalText => HistoryFormat.Money(Total);
    public string ServiceFeeText => HistoryFormat.Money(0);
    public string DiscountText => HistoryFormat.Money(0);

    public string DetailText =>
        string.Join(Environment.NewLine, Lines.Select(l => $"{l.EffectiveQty}× {l.Nome} — {HistoryFormat.Money(l.LineTotal)}"));

    /// <summary>Pedidos cancelados da mesma mesa no mesmo minuto viram uma linha só.</summary>
    public static List<CancelledTableRow> Group(IEnumerable<CancelledTableOrder> orders) =>
        orders
            .GroupBy(o => (o.TableNumber, Minute: (o.CancelledAt ?? 0) / 60000))
            .Select(g =>
            {
                var lines = g.SelectMany(o => o.ParsedItems()).ToList();
                var first = g.First();
                return new CancelledTableRow
                {
                    TableNumber = g.Key.TableNumber,
                    Ident = g.Select(o => o.Ident).FirstOrDefault(s => !string.IsNullOrWhiteSpace(s)),
                    WaiterName = first.WaiterName,
                    CancelReason = g.Select(o => o.CancelReason).FirstOrDefault(r => !string.IsNullOrWhiteSpace(r)),
                    CancelledAt = g.Max(o => o.CancelledAt),
                    CancelledBy = first.CancelledBy,
                    ShiftId = first.ShiftId,
                    ShiftOpenedAt = first.ShiftOpenedAt,
                    ShiftOperator = first.ShiftOperator,
                    ItemCount = lines.Sum(l => l.EffectiveQty),
                    Total = lines.Sum(l => l.LineTotal),
                    Lines = lines,
                };
            })
            .OrderByDescending(r => r.CancelledAt)
            .ToList();
}

public static class HistoryFormat
{
    private static readonly CultureInfo Pt = CultureInfo.GetCultureInfo("pt-BR");

    public static string Money(decimal v) => v.ToString("C", Pt);

    public static string DateTime(long? ms) =>
        ms is long m
            ? DateTimeOffset.FromUnixTimeMilliseconds(m).ToLocalTime().ToString("dd/MM/yyyy, HH:mm:ss", Pt)
            : "";

    public static string OrDash(string? v) => string.IsNullOrWhiteSpace(v) ? "—" : v.Trim();

    /// <summary>"18:02 · Marcio": hora de abertura do caixa e quem abriu.</summary>
    public static string Shift(long? openedMs, string? operatorName)
    {
        if (openedMs is not long ms) return "";
        var time = DateTimeOffset.FromUnixTimeMilliseconds(ms).ToLocalTime().ToString("HH:mm", Pt);
        return string.IsNullOrWhiteSpace(operatorName) ? time : $"{time} · {operatorName.Trim()}";
    }

    /// <summary>Dia do movimento de agora: antes das 5h ainda é a noite anterior.</summary>
    public static System.DateTime CurrentBusinessDay() => System.DateTime.Now.AddHours(-5).Date;

    /// <summary>Notas das vendas de mesa vêm como "Garçom: Nome"; sem cliente identificado.</summary>
    public static string Consumer(string? notes) => "Consumidor não identificado";
}
