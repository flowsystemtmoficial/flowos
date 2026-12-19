using System.Globalization;
using System.Text.Json.Serialization;

namespace GrillFlow.Core.Models;

/// <summary>Resposta de grill:reports:cashFlow: matriz de 12 meses do ano.</summary>
public sealed class CashFlowReport
{
    [JsonPropertyName("year")] public int Year { get; set; }
    [JsonPropertyName("account")] public string Account { get; set; } = "todas";
    [JsonPropertyName("includeForecast")] public bool IncludeForecast { get; set; }
    [JsonPropertyName("months")] public List<string> Months { get; set; } = [];
    [JsonPropertyName("rows")] public List<CashFlowRow> Rows { get; set; } = [];
}

public sealed class CashFlowRow
{
    [JsonPropertyName("key")] public string Key { get; set; } = "";
    [JsonPropertyName("label")] public string Label { get; set; } = "";
    /// <summary>saldo | receitas | despesas | resultado.</summary>
    [JsonPropertyName("section")] public string Section { get; set; } = "";
    /// <summary>opening | item | total | forecast | result | closing.</summary>
    [JsonPropertyName("kind")] public string Kind { get; set; } = "item";
    [JsonPropertyName("values")] public List<decimal> Values { get; set; } = [];
    [JsonPropertyName("total")] public decimal Total { get; set; }
    /// <summary>Linha-pai que se expande para mostrar os filhos (ex.: Contas a pagar).</summary>
    [JsonPropertyName("group")] public bool Group { get; set; }
    /// <summary>Chave do pai quando é uma linha-filha.</summary>
    [JsonPropertyName("parent")] public string? Parent { get; set; }
}

/// <summary>Regras puras da tela "Fluxo de caixa" (sem WPF, testáveis).</summary>
public static class CashFlowRules
{
    private static readonly CultureInfo PtBr = new("pt-BR");

    public static readonly IReadOnlyList<string> MonthHeaders =
        ["JANEIRO", "FEVEREIRO", "MARÇO", "ABRIL", "MAIO", "JUNHO", "JULHO", "AGOSTO", "SETEMBRO", "OUTUBRO", "NOVEMBRO", "DEZEMBRO"];

    public static readonly IReadOnlyList<(string Value, string Label)> Accounts =
    [
        ("todas", "Todas as contas"),
        ("caixa", "Caixa (dinheiro)"),
        ("banco", "Banco (Pix e cartão)"),
    ];

    /// <summary>"1.234,50", "-80,30" e "0,00" (sem símbolo de moeda, como no quadro de referência).</summary>
    public static string Cell(decimal value) => value.ToString("N2", PtBr);

    /// <summary>Linhas visíveis: filhos somem quando o pai está recolhido.</summary>
    public static List<CashFlowRow> Visible(IEnumerable<CashFlowRow> rows, ISet<string> expanded) =>
        rows.Where(r => r.Parent is null || expanded.Contains(r.Parent)).ToList();

    /// <summary>Índice (0–11) do mês de hoje se o ano exibido for o atual; senão -1.</summary>
    public static int CurrentMonthIndex(int year, DateTime today) => today.Year == year ? today.Month - 1 : -1;
}
