using GrillFlow.Core.Services;
using Xunit;

namespace GrillFlow.Core.Tests;

public class CaixaClosingDraftTests
{
    private static CaixaClosingPreview Preview() => new()
    {
        CashExpected = 108m,
        ByPayment =
        [
            new() { Method = "Dinheiro", Type = "cash", Total = 8m },
            new() { Method = "Pix", Type = "pix", Total = 50m },
            new() { Method = "Crédito", Type = "credit", Total = 30m },
            new() { Method = "pix", Type = "pix", Total = 10m },
        ],
    };

    [Fact]
    public void Dinheiro_vem_primeiro_com_o_saldo_e_nao_repete()
    {
        var lines = CaixaClosingDraft.BuildLines(Preview());
        Assert.Equal("Dinheiro", lines[0].Method);
        Assert.True(lines[0].IsCash);
        Assert.Equal(108m, lines[0].Expected);
        Assert.Single(lines, l => l.IsCash);
    }

    [Fact]
    public void Outras_formas_somam_por_nome_ignorando_caixa_alta()
    {
        var lines = CaixaClosingDraft.BuildLines(Preview());
        Assert.Equal(3, lines.Count);
        Assert.Equal(60m, lines.Single(l => l.Method.Equals("pix", StringComparison.OrdinalIgnoreCase)).Expected);
    }

    [Fact]
    public void Offline_so_tem_dinheiro()
    {
        var lines = CaixaClosingDraft.BuildLines(CaixaClosingDraft.OfflinePreview("x", 40m, 10m, null, null));
        Assert.Single(lines);
        Assert.Equal(40m, lines[0].Expected);
    }

    [Fact]
    public void Campo_vazio_assume_o_esperado_e_diferenca_zero()
    {
        var lines = CaixaClosingDraft.BuildLines(Preview());
        var error = CaixaClosingDraft.Validate(lines, ["", null, ""], null, out var result);
        Assert.Null(error);
        Assert.Equal(0m, result!.CashDifference);
        Assert.Equal(108m, result.Counted[0].Amount);
    }

    [Fact]
    public void Diferenca_em_dinheiro_e_contado_menos_esperado()
    {
        var lines = CaixaClosingDraft.BuildLines(Preview());
        CaixaClosingDraft.Validate(lines, ["100,00", "", ""], "  faltou troco ", out var result);
        Assert.Equal(-8m, result!.CashDifference);
        Assert.Equal("faltou troco", result.Notes);
    }

    [Fact]
    public void Valor_invalido_e_rejeitado()
    {
        var lines = CaixaClosingDraft.BuildLines(Preview());
        var error = CaixaClosingDraft.Validate(lines, ["abc", "", ""], null, out var result);
        Assert.NotNull(error);
        Assert.Null(result);
    }
}

public class CaixaMovementDraftTests
{
    [Fact]
    public void Retirada_valida_usa_motivo_padrao_quando_vazio()
    {
        var error = CaixaMovementDraft.Validate(CaixaMovementKind.Retirada, "50,00", " ", 100m, out var r);
        Assert.Null(error);
        Assert.Equal(50m, r!.Amount);
        Assert.Equal("Sangria PDV", r.Description);
    }

    [Fact]
    public void Retirada_nao_pode_passar_do_saldo() =>
        Assert.NotNull(CaixaMovementDraft.Validate(CaixaMovementKind.Retirada, "150", null, 100m, out _));

    [Fact]
    public void Reforco_pode_passar_do_saldo() =>
        Assert.Null(CaixaMovementDraft.Validate(CaixaMovementKind.Reforco, "150", "troco", 100m, out _));

    [Fact]
    public void Transferencia_exige_destino_e_respeita_o_saldo()
    {
        Assert.NotNull(CaixaMovementDraft.Validate(CaixaMovementKind.Transferencia, "10", null, 100m, out _));
        Assert.NotNull(CaixaMovementDraft.Validate(CaixaMovementKind.Transferencia, "150", null, 100m, out _, "dest"));

        var error = CaixaMovementDraft.Validate(CaixaMovementKind.Transferencia, "40,00", "troco", 100m, out var r, "dest");
        Assert.Null(error);
        Assert.Equal("dest", r!.ToCaixaId);
        Assert.Equal(40m, r.Amount);
    }

    [Fact]
    public void Retirada_nao_carrega_destino()
    {
        CaixaMovementDraft.Validate(CaixaMovementKind.Retirada, "10", null, 100m, out var r, "dest");
        Assert.Null(r!.ToCaixaId);
    }

    [Theory]
    [InlineData("0")]
    [InlineData("")]
    [InlineData("x")]
    public void Valor_zero_ou_invalido_e_rejeitado(string raw) =>
        Assert.NotNull(CaixaMovementDraft.Validate(CaixaMovementKind.Reforco, raw, null, 100m, out _));
}

public class CaixaOpenedSinceFormatterTests
{
    private static readonly DateTimeOffset Now = new(2026, 12, 19, 12, 0, 0, TimeSpan.Zero);

    [Theory]
    [InlineData(22, "Aberto há 22min")]
    [InlineData(0, "Aberto há 0min")]
    [InlineData(65, "Aberto há 1h05")]
    [InlineData(60 * 26, "Aberto há 1d 2h")]
    public void Formata_tempo_aberto(int minutes, string expected) =>
        Assert.Equal(expected, CaixaOpenedSinceFormatter.Format(Now.AddMinutes(-minutes).ToUnixTimeMilliseconds(), Now));

    [Fact]
    public void Sem_data_devolve_vazio() => Assert.Equal("", CaixaOpenedSinceFormatter.Format(null, Now));
}
