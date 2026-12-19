using GrillFlow.Core.Models;
using Xunit;

namespace GrillFlow.Core.Tests;

public sealed class CashFlowTests
{
    [Fact]
    public void Cell_formata_em_pt_br_sem_simbolo()
    {
        Assert.Equal("1.234,50", CashFlowRules.Cell(1234.5m));
        Assert.Equal("0,00", CashFlowRules.Cell(0m));
        Assert.Equal("-80,30", CashFlowRules.Cell(-80.3m));
    }

    [Fact]
    public void Visible_esconde_filhos_de_grupo_recolhido()
    {
        var rows = new List<CashFlowRow>
        {
            new() { Key = "a", Label = "Contas a pagar", Group = true },
            new() { Key = "a1", Label = "Fornecedor", Parent = "a" },
            new() { Key = "b", Label = "Aluguel" },
        };

        Assert.Equal(["a", "b"], CashFlowRules.Visible(rows, new HashSet<string>()).Select(r => r.Key));
        Assert.Equal(["a", "a1", "b"], CashFlowRules.Visible(rows, new HashSet<string> { "a" }).Select(r => r.Key));
    }

    [Fact]
    public void Mes_atual_so_no_ano_atual()
    {
        var today = new DateTime(2026, 12, 19);
        Assert.Equal(11, CashFlowRules.CurrentMonthIndex(2026, today));
        Assert.Equal(-1, CashFlowRules.CurrentMonthIndex(2025, today));
    }

    [Fact]
    public void Doze_meses_e_tres_contas()
    {
        Assert.Equal(12, CashFlowRules.MonthHeaders.Count);
        Assert.Equal(["todas", "caixa", "banco"], CashFlowRules.Accounts.Select(a => a.Value));
    }
}
