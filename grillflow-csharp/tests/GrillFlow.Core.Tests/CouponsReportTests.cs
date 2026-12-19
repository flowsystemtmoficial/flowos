using GrillFlow.Core.Models;
using Xunit;

namespace GrillFlow.Core.Tests;

public sealed class CouponsReportTests
{
    private static readonly DateOnly Today = new(2026, 12, 19);

    private static CouponUsageRow Row(string code, bool active = true, int used = 0, int? max = null,
        string? from = null, string? until = null, int periodUses = 0) =>
        new() { Code = code, Active = active, UsedCount = used, MaxUses = max, ValidFrom = from, ValidUntil = until, PeriodUses = periodUses };

    [Fact]
    public void StatusOf_segue_a_regra_do_cadastro()
    {
        Assert.Equal("Inativo", CouponsReportRules.StatusOf(Row("A", active: false), Today));
        Assert.Equal("Expirado", CouponsReportRules.StatusOf(Row("A", until: "2026-12-18"), Today));
        Assert.Equal("Agendado", CouponsReportRules.StatusOf(Row("A", from: "2026-12-20"), Today));
        Assert.Equal("Esgotado", CouponsReportRules.StatusOf(Row("A", used: 5, max: 5), Today));
        Assert.Equal("Ativo", CouponsReportRules.StatusOf(Row("A", used: 1, max: 5, until: "2026-12-19"), Today));
    }

    [Fact]
    public void Filter_por_validade_mantem_so_quem_vence_no_periodo_e_ordena_por_usos()
    {
        var rows = new[]
        {
            Row("SEM", until: null),
            Row("DENTRO", until: "2026-12-30", periodUses: 1),
            Row("FORA", until: "2027-02-01"),
            Row("MAIS", until: "2026-12-25", periodUses: 4),
        };
        var result = CouponsReportRules.Filter(rows, CouponsReportRules.AllStatuses, CouponsReportRules.PeriodValidity,
            "2026-12-01", "2026-12-31");
        Assert.Equal(["MAIS", "DENTRO"], result.Select(r => r.Code));
    }

    [Fact]
    public void Filter_por_status_e_periodo_do_pedido_nao_corta_por_validade()
    {
        var rows = new[] { Row("INATIVO", active: false), Row("OK", until: "2030-01-01") };
        var all = CouponsReportRules.Filter(rows, CouponsReportRules.AllStatuses, CouponsReportRules.PeriodOrder, "2026-12-01", "2026-12-31");
        Assert.Equal(2, all.Count);
        var inactive = CouponsReportRules.Filter(rows, "Inativo", CouponsReportRules.PeriodOrder, "2026-12-01", "2026-12-31");
        Assert.Equal(["INATIVO"], inactive.Select(r => r.Code));
    }

    [Fact]
    public void Page_fatia_e_limita_o_numero_da_pagina()
    {
        var items = Enumerable.Range(1, 35).ToList();
        Assert.Equal(3, CouponsReportRules.PageCount(items.Count, 15));
        Assert.Equal(1, CouponsReportRules.PageCount(0, 15));
        Assert.Equal(5, CouponsReportRules.Page(items, 3, 15).Count);
        Assert.Equal(5, CouponsReportRules.Page(items, 99, 15).Count);
        Assert.Equal(15, CouponsReportRules.Page(items, 0, 15).Count);
    }

    [Fact]
    public void Textos_formatam_valor_usos_e_validade()
    {
        var pct = new CouponUsageRow { Type = "percent", Value = 10, UsedCount = 3, MaxUses = 10, ValidUntil = "2026-12-31" };
        Assert.Equal("10%", CouponsReportRules.TypeValueText(pct));
        Assert.Equal("3/10", CouponsReportRules.UsesText(pct));
        Assert.Equal("… a 31/12/2026", CouponsReportRules.ValidityText(pct));
        Assert.Equal("Sem validade", CouponsReportRules.ValidityText(new CouponUsageRow()));
    }
}
