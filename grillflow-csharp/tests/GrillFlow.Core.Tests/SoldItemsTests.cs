using System.Text.Json;
using GrillFlow.Core.Models;
using Xunit;

namespace GrillFlow.Core.Tests;

public sealed class SoldItemsTests
{
    private const string Json = """
    {"items":[{"category":"Burgers","name":"Burger Bacon","qty":3,"revenue":90,"percent":78.261},
              {"category":"Bebidas","name":"Água","qty":3,"revenue":15,"percent":13.043}],
     "categories":[{"name":"Burgers","qty":3,"revenue":90,"percent":78.261,
                    "items":[{"category":"Burgers","name":"Burger Bacon","qty":3,"revenue":90,"percent":78.261}]}],
     "options":[{"name":"Borda","qty":2,"revenue":10,"percent":100,
                 "children":[{"name":"Cheddar","qty":2,"revenue":10,"percent":100,"children":[]}]}],
     "totals":{"qty":6,"revenue":105,"count":2}}
    """;

    private static SoldItemsReport Report() => JsonSerializer.Deserialize<SoldItemsReport>(Json)!;

    [Fact]
    public void Le_o_json_do_servidor()
    {
        var r = Report();
        Assert.Equal(2, r.Items.Count);
        Assert.Equal("Burger Bacon", r.Categories[0].Items[0].Name);
        Assert.Equal("Cheddar", r.Options[0].Children[0].Name);
        Assert.Equal(105m, r.Totals.Revenue);
    }

    [Fact]
    public void PercentText_usa_tres_casas_e_virgula()
    {
        Assert.Equal("47,742%", SoldItemsRules.PercentText(47.742m));
        Assert.Equal("0,000%", SoldItemsRules.PercentText(0m));
    }

    [Theory]
    [InlineData(3, 3, 0)]   // todas marcadas: sem filtro
    [InlineData(0, 3, 0)]   // nenhuma marcada: trata como todas
    [InlineData(2, 3, 2)]
    public void CategoriesArg_so_filtra_quando_ha_desmarcadas(int selected, int total, int expected)
    {
        var names = Enumerable.Range(0, selected).Select(i => $"c{i}").ToList();
        Assert.Equal(expected, SoldItemsRules.CategoriesArg(names, total).Count);
    }

    [Fact]
    public void ItemNodes_agrupa_por_categoria_ou_lista_plana()
    {
        var r = Report();
        var grouped = SoldItemsRules.ItemNodes(r, groupByCategory: true);
        Assert.Single(grouped);
        Assert.True(grouped[0].HasChildren);
        Assert.Equal("Burger Bacon", grouped[0].Children[0].Name);

        var flat = SoldItemsRules.ItemNodes(r, groupByCategory: false);
        Assert.Equal(2, flat.Count);
        Assert.False(flat[0].HasChildren);
        Assert.Contains("90,00", flat[0].ValueText);
    }

    [Fact]
    public void OptionNodes_escondem_adicional_zerado()
    {
        var r = Report();
        r.Options[0].Children[0].Revenue = 0;
        var nodes = SoldItemsRules.OptionNodes(r);
        Assert.Equal("", nodes[0].Children[0].ValueText);
    }

    [Fact]
    public void ToCsv_tem_itens_e_opcoes()
    {
        var csv = SoldItemsRules.ToCsv(Report());
        Assert.Contains("Categoria;Item;Qtde;Valor;Percentual", csv);
        Assert.Contains("\"Burgers\";\"Burger Bacon\";3;90,00;78,261", csv);
        Assert.Contains("\"Borda\";\"Cheddar\";2;10,00;100,000", csv);
    }
}
