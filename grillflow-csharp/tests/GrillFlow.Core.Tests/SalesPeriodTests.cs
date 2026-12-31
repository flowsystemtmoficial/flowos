using System.Text.Json;
using GrillFlow.Core.Models;
using Xunit;

namespace GrillFlow.Core.Tests;

public sealed class SalesPeriodTests
{
    [Theory]
    [InlineData(true, true, true, true, "")]
    [InlineData(true, false, false, false, "entrega")]
    [InlineData(false, true, true, false, "retirada,salao")]
    [InlineData(false, false, false, false, "")]
    public void OriginsArg_junta_as_marcadas(bool d, bool p, bool h, bool f, string expected)
    {
        // Nenhuma marcada não filtra nada além de "todas": o servidor trata vazio como todas.
        Assert.Equal(expected, SalesPeriodRules.OriginsArg(d, p, h, f));
    }

    [Fact]
    public void SoldAtText_formata_data_e_hora()
    {
        Assert.Equal("18/12/2026, 13:44:05", SalesPeriodRules.SoldAtText("2026-12-18T13:44:05"));
        Assert.Equal("", SalesPeriodRules.SoldAtText(null));
    }

    [Fact]
    public void MoneyOrBlank_esconde_zero()
    {
        Assert.Equal("", SalesPeriodRules.MoneyOrBlank(0m));
        Assert.Contains("7,00", SalesPeriodRules.MoneyOrBlank(7m));
    }

    [Fact]
    public void Relatorio_le_o_json_do_servidor()
    {
        const string json = """
        {"orders":[{"id":"a","number":"Mesa: 18","soldAt":"2026-12-18T16:56:15","consumer":"Consumidor não identificado",
          "payment":"Fiado, Crédito","shift":"Jantar","origin":"salao","originLabel":"Mesa","channel":"","status":"closed",
          "items":4,"delivery":0,"surcharge":0,"discount":0,"service":4.88,"total":53.78}],
         "summary":{"count":1,"cancelledCount":0,"total":53.78,"channels":[{"channel":"Telefone","count":1,"total":53.78}]}}
        """;
        var report = JsonSerializer.Deserialize<SalesPeriodReport>(json)!;
        Assert.Single(report.Orders);
        Assert.Equal(4.88m, report.Orders[0].Service);
        Assert.False(report.Orders[0].IsCancelled);
        Assert.Equal("Telefone", report.Summary.Channels[0].Channel);
    }

    [Fact]
    public void Csv_tem_cabecalho_e_escapa_aspas()
    {
        var csv = SalesPeriodRules.ToCsv([new SalesPeriodOrder { Number = "1", Consumer = "Ana \"A\"", Total = 10m, Status = "cancelled" }]);
        var lines = csv.Split(Environment.NewLine, StringSplitOptions.RemoveEmptyEntries);
        Assert.StartsWith("Pedido;Data da venda", lines[0]);
        Assert.Contains("\"Ana \"\"A\"\"\"", lines[1]);
        Assert.EndsWith("Cancelado", lines[1]);
    }

    [Fact]
    public void Csv_neutraliza_formula_e_data_sem_virgula()
    {
        var csv = SalesPeriodRules.ToCsv([new SalesPeriodOrder { Consumer = "=1+1", SoldAt = "2026-12-18T13:44:05" }]);
        Assert.Contains("\"'=1+1\"", csv);
        Assert.Contains("\"18/12/2026 13:44:05\"", csv);
    }

    [Fact]
    public void Detalhe_lista_itens_e_total()
    {
        var order = new SalesPeriodOrder { Number = "1213", OriginLabel = "Entrega", Consumer = "Anderson", Shift = "Almoço", Delivery = 7m, Total = 115m };
        var detail = new SaleDetail { Items = [new SaleItemDetail { ProductName = "X-Burger", Quantity = 2, UnitPrice = 20m }] };
        var lines = SalesPeriodRules.DetailLines(order, detail);
        Assert.Contains(lines, l => l.Contains("X-Burger"));
        Assert.Contains(lines, l => l.StartsWith("Entrega:"));
        Assert.Contains(lines, l => l.StartsWith("TOTAL:"));
    }
}
