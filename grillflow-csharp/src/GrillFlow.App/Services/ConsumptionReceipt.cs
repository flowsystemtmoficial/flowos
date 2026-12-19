using System.Globalization;
using System.Text;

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
    public string? PaymentMethodName { get; init; }
    public bool OfflinePending { get; init; }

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

/// <summary>Monta cupom de consumo estilo churrascaria — 42 colunas, monoespaçado.</summary>
public static class ConsumptionReceiptFormatter
{
    private const int Width = 42;
    private static readonly CultureInfo Pt = CultureInfo.GetCultureInfo("pt-BR");

    private static readonly string[] Taglines =
    [
        "A brasa apaga. O sabor, nunca.",
        "Voce nao pediu comida — pediu uma historia.",
        "Volte: a grelha ja sente a sua falta.",
        "Fogo, ferro e boa companhia.",
        "Hoje a noite teve cheiro de espeto.",
        "Obrigado por aquecer nossa casa.",
    ];

    public static IReadOnlyList<string> BuildLines(ConsumptionReceipt r)
    {
        var lines = new List<string>();
        var tag = Taglines[Math.Abs(HashCode.Combine(r.TableNumber, r.ClosedAt.Minute)) % Taglines.Length];

        lines.Add(Center("  )   )  "));
        lines.Add(Center(" (   (   "));
        lines.Add(Center("  )   )  "));
        lines.Add(Center("~~~~~~~~~~~"));
        lines.Add(Center("★ CRONICA DA BRASA ★"));
        lines.Add(Center(Truncate(r.StoreName.ToUpperInvariant(), Width)));
        lines.Add(Rule('─'));
        lines.Add(Center("RELATORIO DE CONSUMO"));
        lines.Add(Center(r.Label ?? $"Mesa {r.TableNumber:00}"));
        lines.Add(Rule('─'));

        lines.Add(KeyValue("Abertura", FormatTime(r.OpenedAt) ?? "—"));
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
        if (!string.IsNullOrWhiteSpace(r.PaymentMethodName))
            lines.Add(KeyValue("Pagamento", r.PaymentMethodName!));
        if (r.OfflinePending)
            lines.Add(Center("(sync offline pendente)"));

        lines.Add(Rule('─'));
        lines.Add(Center("\"\"\""));
        foreach (var part in Wrap(tag, Width - 4))
            lines.Add(Center(part));
        lines.Add(Center("\"\"\""));
        lines.Add(Rule('─'));
        lines.Add(Center("*** NAO E DOCUMENTO FISCAL ***"));
        lines.Add(Center("Cupom de cortesia ao cliente"));
        lines.Add(Center("Sem valor fiscal / tributario"));
        lines.Add(Rule('─'));
        lines.Add(Center("Obrigado pela visita!"));
        lines.Add(Center("A brasa continua acesa."));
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

    private static IEnumerable<string> Wrap(string text, int max)
    {
        if (string.IsNullOrWhiteSpace(text)) yield break;
        var sb = new StringBuilder();
        foreach (var word in text.Split(' ', StringSplitOptions.RemoveEmptyEntries))
        {
            if (sb.Length == 0)
            {
                sb.Append(word);
                continue;
            }
            if (sb.Length + 1 + word.Length <= max)
            {
                sb.Append(' ').Append(word);
            }
            else
            {
                yield return sb.ToString();
                sb.Clear();
                sb.Append(word);
            }
        }
        if (sb.Length > 0) yield return sb.ToString();
    }
}
