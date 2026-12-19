using System.Globalization;
using System.Text.Json.Serialization;

namespace GrillFlow.Core.Models;

/// <summary>Resposta de grill:reports:dre: quadro mensal do período (regime de competência).</summary>
public sealed class DreReport
{
    /// <summary>Meses do período, "AAAA-MM".</summary>
    [JsonPropertyName("months")] public List<string> Months { get; set; } = [];
    [JsonPropertyName("rows")] public List<DreRow> Rows { get; set; } = [];
}

public sealed class DreRow
{
    [JsonPropertyName("key")] public string Key { get; set; } = "";
    [JsonPropertyName("label")] public string Label { get; set; } = "";
    /// <summary>"+" receita, "-" dedução/despesa, "=" subtotal.</summary>
    [JsonPropertyName("sign")] public string Sign { get; set; } = "=";
    /// <summary>income | expense | subtotal.</summary>
    [JsonPropertyName("kind")] public string Kind { get; set; } = "subtotal";
    [JsonPropertyName("values")] public List<decimal> Values { get; set; } = [];
    [JsonPropertyName("total")] public decimal Total { get; set; }
    /// <summary>Linha-pai que se expande para mostrar os filhos.</summary>
    [JsonPropertyName("group")] public bool Group { get; set; }
    [JsonPropertyName("parent")] public string? Parent { get; set; }
}

/// <summary>Regras puras da tela "DRE" (sem WPF, testáveis).</summary>
public static class DreRules
{
    private static readonly CultureInfo PtBr = new("pt-BR");

    private static readonly string[] MonthAbbr =
        ["JAN", "FEV", "MAR", "ABR", "MAI", "JUN", "JUL", "AGO", "SET", "OUT", "NOV", "DEZ"];

    /// <summary>Janelas de meses oferecidas na tela.</summary>
    public static readonly IReadOnlyList<int> WindowOptions = [1, 3, 6, 12];

    public const int DefaultWindow = 3;

    /// <summary>Grupos que uma categoria financeira pode ter ("" = padrão: despesa → administrativas, receita → operacional).</summary>
    public static readonly IReadOnlyList<(string Value, string Label)> Groups =
    [
        ("", "Padrão (administrativas / operacional)"),
        ("operacional", "Receita operacional"),
        ("impostos", "Impostos"),
        ("custo_vendas", "Custo com vendas"),
        ("administrativas", "Despesas administrativas"),
        ("financeiras", "Despesas financeiras"),
        ("nao_operacional", "Receita não operacional"),
        ("ir", "IR"),
        ("pro_labore", "Pró-labore"),
        ("ignorar", "Fora do DRE"),
    ];

    public static string GroupLabel(string? value) =>
        string.IsNullOrEmpty(value) ? "" : Groups.FirstOrDefault(g => g.Value == value).Label ?? value;

    /// <summary>"2026-08" → "AGOSTO" (cabeçalho em maiúsculas, como no quadro de referência).</summary>
    public static string MonthHeader(string ym) =>
        TryParse(ym, out var d) ? PtBr.DateTimeFormat.GetMonthName(d.Month).ToUpper(PtBr) : ym;

    /// <summary>"01 AGO À 31 OUT" para os meses do período.</summary>
    public static string PeriodLabel(IReadOnlyList<string> months)
    {
        if (months.Count == 0 || !TryParse(months[0], out var first) || !TryParse(months[^1], out var last)) return "";
        var lastDay = DateTime.DaysInMonth(last.Year, last.Month);
        var label = $"01 {MonthAbbr[first.Month - 1]} À {lastDay:00} {MonthAbbr[last.Month - 1]}";
        return first.Year == last.Year ? label : $"{label} {last.Year}";
    }

    /// <summary>Mês inicial ("AAAA-MM") da janela de <paramref name="count"/> meses que termina no mês de <paramref name="today"/>.</summary>
    public static string DefaultStart(DateTime today, int count) => Shift(today.ToString("yyyy-MM", CultureInfo.InvariantCulture), -(count - 1));

    /// <summary>Soma (ou subtrai) meses a um "AAAA-MM".</summary>
    public static string Shift(string ym, int months) =>
        TryParse(ym, out var d) ? d.AddMonths(months).ToString("yyyy-MM", CultureInfo.InvariantCulture) : ym;

    private static bool TryParse(string ym, out DateTime date) =>
        DateTime.TryParseExact(ym, "yyyy-MM", CultureInfo.InvariantCulture, DateTimeStyles.None, out date);
}
