using System.Globalization;

namespace GrillFlow.App.Services;

public sealed record ConsumptionLine(
    string Name,
    int Qty,
    decimal UnitPrice,
    decimal LineTotal);

public sealed class ConsumptionReceipt
{
    public string StoreName { get; init; } = "GrillFlow";
    public int TableNumber { get; init; }
    /// <summary>Rótulo no lugar de "Mesa NN" (ex.: "Comanda #12").</summary>
    public string? Label { get; init; }
    public string? CustomerName { get; init; }
    public string? WaiterName { get; init; }
    public DateTime? OpenedAt { get; init; }
    public DateTime ClosedAt { get; init; } = DateTime.Now;
    public int GuestCount { get; init; } = 1;
    public IReadOnlyList<ConsumptionLine> Lines { get; init; } = [];
    public decimal Subtotal { get; init; }
    public decimal ServiceFee { get; init; }
    public decimal Discount { get; init; }
    public decimal Total { get; init; }
    /// <summary>Já recebido em pagamentos parciais: a conta mostra quanto falta.</summary>
    public decimal Paid { get; init; }
    public string? PaymentMethodName { get; init; }
    public bool OfflinePending { get; set; }

    public decimal PerPerson =>
        GuestCount > 0 ? Math.Round(Total / GuestCount, 2, MidpointRounding.AwayFromZero) : Total;

    public TimeSpan StayDuration
    {
        get
        {
            if (OpenedAt is null) return TimeSpan.Zero;
            var span = ClosedAt - OpenedAt.Value;
            return span < TimeSpan.Zero ? TimeSpan.Zero : span;
        }
    }
}

/// <summary>Monta o cupom de consumo — 42 colunas, monoespaçado. Vale para qualquer restaurante (white-label).</summary>
public static class ConsumptionReceiptFormatter
{
    private const int Width = 42;
    private static readonly CultureInfo Pt = CultureInfo.GetCultureInfo("pt-BR");

    public static IReadOnlyList<string> BuildLines(ConsumptionReceipt r)
    {
        var lines = new List<string>();

        lines.Add(Center(Truncate(r.StoreName.ToUpperInvariant(), Width)));
        lines.Add(Rule('─'));
        lines.Add(Center("RELATORIO DE CONSUMO"));
        lines.Add(Center(r.Label ?? $"Mesa {r.TableNumber:00}"));
        lines.Add(Rule('─'));

        lines.Add(KeyValue("Abertura", FormatTime(r.OpenedAt) ?? "-"));
        lines.Add(KeyValue("Fechamento", r.ClosedAt.ToString("dd/MM/yyyy HH:mm", Pt)));
        lines.Add(KeyValue("Permanencia", FormatStay(r.StayDuration)));
        if (!string.IsNullOrWhiteSpace(r.WaiterName))
            lines.Add(KeyValue("Atendente", r.WaiterName!));
        if (!string.IsNullOrWhiteSpace(r.CustomerName))
            lines.Add(KeyValue("Cliente", r.CustomerName!));
        lines.Add(KeyValue("Pessoas", r.GuestCount.ToString()));

        lines.Add(Rule('═'));
        lines.Add(PadCols("ITEM", "QTD", "VL UN", "TOTAL"));
        lines.Add(Rule('─'));

        if (r.Lines.Count == 0)
        {
            lines.Add(Center("(nenhum item lancado)"));
        }
        else
        {
            foreach (var item in r.Lines)
            {
                var name = Truncate(item.Name, 18);
                lines.Add(PadCols(
                    name,
                    item.Qty.ToString(),
                    Money(item.UnitPrice),
                    Money(item.LineTotal)));
            }
        }

        lines.Add(Rule('─'));
        lines.Add(KeyValue("Subtotal", Money(r.Subtotal)));
        if (r.ServiceFee > 0)
            lines.Add(KeyValue("Taxa de servico", Money(r.ServiceFee)));
        if (r.Discount > 0)
            lines.Add(KeyValue("Desconto", $"-{Money(r.Discount)}"));
        lines.Add(Rule('═'));
        lines.Add(KeyValue("TOTAL", Money(r.Total), boldLabel: true));
        lines.Add(KeyValue($"Por pessoa ({r.GuestCount})", Money(r.PerPerson)));
        if (r.Paid > 0 && r.Paid < r.Total)
        {
            lines.Add(KeyValue("Ja pago", Money(r.Paid)));
            lines.Add(KeyValue("FALTA", Money(r.Total - r.Paid), boldLabel: true));
        }
        if (!string.IsNullOrWhiteSpace(r.PaymentMethodName))
            lines.Add(KeyValue("Pagamento", r.PaymentMethodName!));
        if (r.OfflinePending)
            lines.Add(Center("(sync offline pendente)"));

        lines.Add(Rule('─'));
        lines.Add(Center("*** NAO E DOCUMENTO FISCAL ***"));
        lines.Add(Center("Cupom de cortesia ao cliente"));
        lines.Add(Center("Sem valor fiscal / tributario"));
        lines.Add(Rule('─'));
        lines.Add(Center("Obrigado pela visita!"));
        lines.Add("");
        lines.Add(Center($"{(r.Label ?? $"#{r.TableNumber:00}")} · {r.ClosedAt:HHmmss}"));

        return lines;
    }

    private static string Money(decimal v) => v.ToString("N2", Pt);

    private static string? FormatTime(DateTime? dt) =>
        dt?.ToString("dd/MM/yyyy HH:mm", Pt);

    private static string FormatStay(TimeSpan span)
    {
        if (span.TotalSeconds < 60) return "menos de 1 min";
        if (span.TotalHours < 1) return $"{(int)span.TotalMinutes} min";
        return $"{(int)span.TotalHours}h {span.Minutes:D2}min";
    }

    private static string Rule(char c) => new(c, Width);

    private static string Center(string text)
    {
        text = Truncate(text, Width);
        if (text.Length >= Width) return text;
        var pad = (Width - text.Length) / 2;
        return text.PadLeft(pad + text.Length).PadRight(Width);
    }

    private static string KeyValue(string key, string value, bool boldLabel = false)
    {
        var left = boldLabel ? key.ToUpperInvariant() : key;
        left = Truncate(left, Width - value.Length - 1);
        var dots = Width - left.Length - value.Length;
        if (dots < 1) dots = 1;
        return left + new string('.', dots) + value;
    }

    private static string PadCols(string a, string b, string c, string d)
    {
        // 18 | 4 | 9 | 9  ≈ 42 com espaços
        return $"{Truncate(a, 18).PadRight(18)} {b.PadLeft(3)} {c.PadLeft(8)} {d.PadLeft(9)}";
    }

    private static string Truncate(string text, int max)
    {
        if (string.IsNullOrEmpty(text)) return "";
        text = text.Trim();
        return text.Length <= max ? text : text[..Math.Max(0, max - 3)] + "...";
    }
}
