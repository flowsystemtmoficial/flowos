using System.Globalization;
using System.Text.Json.Serialization;

namespace GrillFlow.Core.Models;

/// <summary>Resposta de grill:reports:salesPeriod: pedidos do período e o resumo.</summary>
public sealed class SalesPeriodReport
{
    [JsonPropertyName("orders")] public List<SalesPeriodOrder> Orders { get; set; } = [];
    [JsonPropertyName("summary")] public SalesPeriodSummary Summary { get; set; } = new();
}

public sealed class SalesPeriodOrder
{
    [JsonPropertyName("id")] public string Id { get; set; } = "";
    [JsonPropertyName("number")] public string Number { get; set; } = "";
    [JsonPropertyName("soldAt")] public string? SoldAt { get; set; }
    [JsonPropertyName("consumer")] public string Consumer { get; set; } = "";
    [JsonPropertyName("payment")] public string Payment { get; set; } = "";
    [JsonPropertyName("shift")] public string Shift { get; set; } = "";
    [JsonPropertyName("origin")] public string Origin { get; set; } = "";
    [JsonPropertyName("originLabel")] public string OriginLabel { get; set; } = "";
    [JsonPropertyName("channel")] public string Channel { get; set; } = "";
    [JsonPropertyName("status")] public string Status { get; set; } = "closed";
    [JsonPropertyName("items")] public int Items { get; set; }
    [JsonPropertyName("delivery")] public decimal Delivery { get; set; }
    [JsonPropertyName("surcharge")] public decimal Surcharge { get; set; }
    [JsonPropertyName("discount")] public decimal Discount { get; set; }
    [JsonPropertyName("service")] public decimal Service { get; set; }
    [JsonPropertyName("total")] public decimal Total { get; set; }
    /// <summary>Só vem nos cancelados sem venda (mesa/pedido): não há venda para buscar os itens.</summary>
    [JsonPropertyName("itemList")] public List<SaleItemDetail>? ItemList { get; set; }

    [JsonIgnore] public bool IsCancelled => Status == "cancelled";
}

public sealed class SalesPeriodChannel
{
    [JsonPropertyName("channel")] public string Channel { get; set; } = "";
    [JsonPropertyName("count")] public int Count { get; set; }
    [JsonPropertyName("total")] public decimal Total { get; set; }
}

public sealed class SalesPeriodSummary
{
    [JsonPropertyName("count")] public int Count { get; set; }
    [JsonPropertyName("cancelledCount")] public int CancelledCount { get; set; }
    [JsonPropertyName("total")] public decimal Total { get; set; }
    [JsonPropertyName("cancelledTotal")] public decimal CancelledTotal { get; set; }
    [JsonPropertyName("items")] public int Items { get; set; }
    [JsonPropertyName("deliveryFees")] public decimal DeliveryFees { get; set; }
    [JsonPropertyName("serviceFees")] public decimal ServiceFees { get; set; }
    [JsonPropertyName("surcharges")] public decimal Surcharges { get; set; }
    [JsonPropertyName("discounts")] public decimal Discounts { get; set; }
    [JsonPropertyName("ticketDelivery")] public decimal TicketDelivery { get; set; }
    [JsonPropertyName("ticketCounter")] public decimal TicketCounter { get; set; }
    [JsonPropertyName("ticketTable")] public decimal TicketTable { get; set; }
    [JsonPropertyName("ticketFicha")] public decimal TicketFicha { get; set; }
    [JsonPropertyName("countDelivery")] public int CountDelivery { get; set; }
    [JsonPropertyName("countCounter")] public int CountCounter { get; set; }
    [JsonPropertyName("countFicha")] public int CountFicha { get; set; }
    [JsonPropertyName("countTable")] public int CountTable { get; set; }
    [JsonPropertyName("tableOrders")] public int TableOrders { get; set; }
    [JsonPropertyName("couponsIssued")] public int CouponsIssued { get; set; }
    [JsonPropertyName("channels")] public List<SalesPeriodChannel> Channels { get; set; } = [];
}

/// <summary>Regras puras da tela "Vendas por período" (sem WPF, testáveis).</summary>
public static class SalesPeriodRules
{
    private static readonly CultureInfo PtBr = new("pt-BR");

    public static readonly IReadOnlyList<(string Value, string Label)> Turns =
    [
        ("", "O dia todo"),
        ("manha", "Manhã"),
        ("almoco", "Almoço"),
        ("jantar", "Jantar"),
    ];

    /// <summary>Origens marcadas na tela, no formato "entrega,retirada,salao,ficha". Todas marcadas = sem filtro.</summary>
    public static string OriginsArg(bool delivery, bool pickup, bool hall, bool ficha) =>
        delivery && pickup && hall && ficha
            ? ""
            : string.Join(",", new[]
            {
                delivery ? "entrega" : null,
                pickup ? "retirada" : null,
                hall ? "salao" : null,
                ficha ? "ficha" : null,
            }.Where(s => s is not null));

    /// <summary>"2026-12-18T13:44:00" -> "18/12/2026, 13:44:00".</summary>
    public static string SoldAtText(string? iso) =>
        DateTime.TryParse(iso, CultureInfo.InvariantCulture, DateTimeStyles.None, out var d)
            ? d.ToString("dd/MM/yyyy, HH:mm:ss", PtBr)
            : "";

    /// <summary>Zero vira vazio, como na tela de referência (só mostra o que existe).</summary>
    public static string MoneyOrBlank(decimal value) => value == 0 ? "" : DriverSettlementRules.Money(value);

    /// <summary>Linhas do detalhe do pedido (janela de prévia).</summary>
    public static IReadOnlyList<string> DetailLines(SalesPeriodOrder order, SaleDetail? detail)
    {
        var lines = new List<string>
        {
            $"Pedido {order.Number} · {order.OriginLabel}",
            SoldAtText(order.SoldAt),
            $"Consumidor: {order.Consumer}",
            $"Pagamento: {(string.IsNullOrWhiteSpace(order.Payment) ? "-" : order.Payment)}",
            $"Turno: {order.Shift}",
        };
        if (!string.IsNullOrWhiteSpace(order.Channel)) lines.Add($"Canal: {order.Channel}");
        if (order.IsCancelled) lines.Add("PEDIDO CANCELADO");
        lines.Add("");
        lines.Add("ITENS");
        if (detail is { Items.Count: > 0 })
        {
            foreach (var i in detail.Items) lines.Add(i.Line);
        }
        else lines.Add("(sem itens registrados)");
        lines.Add("");
        if (order.Delivery != 0) lines.Add($"Entrega: {DriverSettlementRules.Money(order.Delivery)}");
        if (order.Service != 0) lines.Add($"Serviço: {DriverSettlementRules.Money(order.Service)}");
        if (order.Surcharge != 0) lines.Add($"Acréscimo: {DriverSettlementRules.Money(order.Surcharge)}");
        if (order.Discount != 0) lines.Add($"Desconto: -{DriverSettlementRules.Money(order.Discount)}");
        lines.Add($"TOTAL: {DriverSettlementRules.Money(order.Total)}");
        return lines;
    }

    /// <summary>Valor do filtro para vendas fora dos turnos cadastrados (mesmo texto do servidor).</summary>
    public const string NoShift = "Fora de turno";

    /// <summary>CSV (separador ';', UTF-8) com a grade de pedidos.</summary>
    public static string ToCsv(IEnumerable<SalesPeriodOrder> orders)
    {
        // Texto começando com =, +, - ou @ vira fórmula no Excel: o apóstrofo mantém como texto.
        static string Q(string s)
        {
            if (s.Length > 0 && "=+-@\t\r".Contains(s[0])) s = "'" + s;
            return "\"" + s.Replace("\"", "\"\"") + "\"";
        }
        // Sem vírgula entre data e hora, para o Excel reconhecer como data.
        static string D(string? iso) =>
            DateTime.TryParse(iso, CultureInfo.InvariantCulture, DateTimeStyles.None, out var d)
                ? d.ToString("dd/MM/yyyy HH:mm:ss", CultureInfo.InvariantCulture)
                : "";
        static string N(decimal v) => v.ToString("0.00", CultureInfo.GetCultureInfo("pt-BR"));
        var sb = new System.Text.StringBuilder();
        sb.AppendLine("Pedido;Data da venda;Consumidor;Pagamento;Turno;Origem;Canal;Itens;Entrega;Acréscimo;Desconto;Serviço;Total;Situação");
        foreach (var o in orders)
        {
            sb.AppendLine(string.Join(';', Q(o.Number), Q(D(o.SoldAt)), Q(o.Consumer), Q(o.Payment), Q(o.Shift),
                Q(o.OriginLabel), Q(o.Channel),
                o.Items, N(o.Delivery), N(o.Surcharge), N(o.Discount), N(o.Service), N(o.Total),
                o.IsCancelled ? "Cancelado" : "Fechado"));
        }
        return sb.ToString();
    }
}
