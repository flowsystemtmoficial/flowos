using GrillFlow.Core.Models;
using Xunit;

namespace GrillFlow.Core.Tests;

public sealed class DreTests
{
    [Fact]
    public void Rotulo_do_periodo_como_no_quadro_de_referencia()
    {
        Assert.Equal("01 AGO À 31 OUT", DreRules.PeriodLabel(["2026-08", "2026-09", "2026-10"]));
        Assert.Equal("01 FEV À 28 FEV", DreRules.PeriodLabel(["2026-02"]));
        Assert.Equal("01 NOV À 31 JAN 2027", DreRules.PeriodLabel(["2026-11", "2026-12", "2027-01"]));
        Assert.Equal("", DreRules.PeriodLabel([]));
    }

    [Fact]
    public void Cabecalho_do_mes_em_maiusculas()
    {
        Assert.Equal("AGOSTO", DreRules.MonthHeader("2026-08"));
        Assert.Equal("MARÇO", DreRules.MonthHeader("2026-03"));
    }

    [Fact]
    public void Janela_padrao_termina_no_mes_atual_e_navega_por_meses()
    {
        var today = new DateTime(2026, 12, 19);
        Assert.Equal("2026-10", DreRules.DefaultStart(today, 3));
        Assert.Equal("2026-12", DreRules.DefaultStart(today, 1));
        Assert.Equal("2026-07", DreRules.Shift("2026-10", -3));
        Assert.Equal("2027-01", DreRules.Shift("2026-10", 3));
    }

    [Fact]
    public void Grupos_da_categoria_tem_padrao_vazio_e_rotulo()
    {
        Assert.Equal("", DreRules.Groups[0].Value);
        Assert.Equal("Impostos", DreRules.GroupLabel("impostos"));
        Assert.Equal("", DreRules.GroupLabel(null));
    }

    [Fact]
    public void Filhos_somem_quando_o_pai_esta_recolhido()
    {
        var rows = new List<CashFlowRow>
        {
            new() { Key = "adm" },
            new() { Key = "adm|Aluguel", Parent = "adm" },
        };
        Assert.Equal(["adm"], CashFlowRules.Visible(rows, new HashSet<string>()).Select(r => r.Key));
        Assert.Equal(["adm", "adm|Aluguel"], CashFlowRules.Visible(rows, new HashSet<string> { "adm" }).Select(r => r.Key));
    }
}
