using System.Globalization;
using System.Text.Json.Serialization;

namespace GrillFlow.Core.Models;

/// <summary>Resposta de grill:reports:soldItems: painéis "Itens" e "Opções".</summary>
public sealed class SoldItemsReport
{
    [JsonPropertyName("items")] public List<SoldItemRow> Items { get; set; } = [];
    [JsonPropertyName("categories")] public List<SoldItemGroup> Categories { get; set; } = [];
    [JsonPropertyName("options")] public List<SoldOptionNode> Options { get; set; } = [];
    [JsonPropertyName("totals")] public SoldItemsTotals Totals { get; set; } = new();
}

public sealed class SoldItemsTotals
{
    [JsonPropertyName("qty")] public int Qty { get; set; }
    [JsonPropertyName("revenue")] public decimal Revenue { get; set; }
    [JsonPropertyName("count")] public int Count { get; set; }
}

public sealed class SoldItemRow
{
    [JsonPropertyName("category")] public string Category { get; set; } = "";
    [JsonPropertyName("name")] public string Name { get; set; } = "";
    [JsonPropertyName("qty")] public int Qty { get; set; }
    [JsonPropertyName("revenue")] public decimal Revenue { get; set; }
    [JsonPropertyName("percent")] public decimal Percent { get; set; }
}

public sealed class SoldItemGroup
{
    [JsonPropertyName("name")] public string Name { get; set; } = "";
    [JsonPropertyName("qty")] public int Qty { get; set; }
    [JsonPropertyName("revenue")] public decimal Revenue { get; set; }
    [JsonPropertyName("percent")] public decimal Percent { get; set; }
    [JsonPropertyName("items")] public List<SoldItemRow> Items { get; set; } = [];
}

public sealed class SoldOptionNode
{
    [JsonPropertyName("name")] public string Name { get; set; } = "";
    [JsonPropertyName("qty")] public int Qty { get; set; }
    [JsonPropertyName("revenue")] public decimal Revenue { get; set; }
    [JsonPropertyName("percent")] public decimal Percent { get; set; }
    [JsonPropertyName("children")] public List<SoldOptionNode> Children { get; set; } = [];
}

/// <summary>Nó da árvore exibida na tela (texto já formatado; filhos vazios = folha).</summary>
public sealed record SoldNode(string Name, string QtyText, string ValueText, string PercentText, IReadOnlyList<SoldNode> Children)
{
    public bool HasChildren => Children.Count > 0;
}

/// <summary>Regras puras da tela "Itens vendidos" (sem WPF, testáveis).</summary>
public static class SoldItemsRules
{
    private static readonly CultureInfo PtBr = new("pt-BR");

    /// <summary>47.742 -> "47,742%".</summary>
    public static string PercentText(decimal percent) => percent.ToString("0.000", PtBr) + "%";

    /// <summary>Categorias marcadas no formato do servidor. Todas marcadas (ou nenhuma) = sem filtro (lista vazia).</summary>
    public static IReadOnlyList<string> CategoriesArg(IReadOnlyCollection<string> selected, int total) =>
        selected.Count == 0 || selected.Count >= total ? [] : selected.ToList();

    private static SoldNode ItemNode(SoldItemRow i) =>
        new(i.Name, i.Qty.ToString(CultureInfo.InvariantCulture), DriverSettlementRules.Money(i.Revenue), PercentText(i.Percent), []);

    /// <summary>Árvore do painel Itens: categorias com itens dentro, ou a lista plana.</summary>
    public static IReadOnlyList<SoldNode> ItemNodes(SoldItemsReport report, bool groupByCategory) =>
        groupByCategory
            ? report.Categories
                .Select(c => new SoldNode(c.Name, c.Qty.ToString(CultureInfo.InvariantCulture),
                    DriverSettlementRules.Money(c.Revenue), PercentText(c.Percent), c.Items.Select(ItemNode).ToList()))
                .ToList()
            : report.Items.Select(ItemNode).ToList();

    /// <summary>Árvore do painel Opções: grupo (ou produto) com as opções dentro.</summary>
    public static IReadOnlyList<SoldNode> OptionNodes(SoldItemsReport report)
    {
        static SoldNode Node(SoldOptionNode n) =>
            new(n.Name, n.Qty.ToString(CultureInfo.InvariantCulture),
                n.Revenue == 0 ? "" : DriverSettlementRules.Money(n.Revenue), PercentText(n.Percent),
                n.Children.Select(Node).ToList());
        return report.Options.Select(Node).ToList();
    }

    /// <summary>CSV (separador ';', UTF-8): itens e, se houver, as opções.</summary>
    public static string ToCsv(SoldItemsReport report)
    {
        static string Q(string s) => "\"" + s.Replace("\"", "\"\"") + "\"";
        static string N(decimal v) => v.ToString("0.00", CultureInfo.GetCultureInfo("pt-BR"));
        static string P(decimal v) => v.ToString("0.000", CultureInfo.GetCultureInfo("pt-BR"));
        var sb = new System.Text.StringBuilder();
        sb.AppendLine("Categoria;Item;Qtde;Valor;Percentual");
        foreach (var i in report.Items)
            sb.AppendLine(string.Join(';', Q(i.Category), Q(i.Name), i.Qty, N(i.Revenue), P(i.Percent)));
        if (report.Options.Count > 0)
        {
            sb.AppendLine();
            sb.AppendLine("Grupo;Opção;Qtde;Valor adicional;Percentual");
            foreach (var g in report.Options)
                foreach (var o in g.Children)
                    sb.AppendLine(string.Join(';', Q(g.Name), Q(o.Name), o.Qty, N(o.Revenue), P(o.Percent)));
        }
        return sb.ToString();
    }
}
