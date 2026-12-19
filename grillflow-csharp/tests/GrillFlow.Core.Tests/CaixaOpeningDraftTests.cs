using GrillFlow.Core.Services;
using Xunit;

namespace GrillFlow.Core.Tests;

public class CaixaOpeningDraftTests
{
    [Theory]
    [InlineData("100,00", 100)]
    [InlineData("R$ 10,50", 10.5)]
    [InlineData(" 0 ", 0)]
    [InlineData("1.250,75", 1250.75)]
    public void Valor_valido_e_interpretado(string raw, double expected)
    {
        Assert.True(CaixaOpeningDraft.TryParseBalance(raw, out var balance));
        Assert.Equal((decimal)expected, balance);
    }

    [Theory]
    [InlineData("")]
    [InlineData(null)]
    [InlineData("abc")]
    [InlineData("-5")]
    public void Valor_invalido_e_rejeitado(string? raw) =>
        Assert.False(CaixaOpeningDraft.TryParseBalance(raw, out _));

    [Fact]
    public void Formata_saldo_do_ultimo_caixa_para_o_campo() =>
        Assert.Equal("10,00", CaixaOpeningDraft.FormatBalance(10m));

    [Fact]
    public void Observacao_vazia_vira_nula_e_texto_e_aparado()
    {
        Assert.Null(CaixaOpeningDraft.NormalizeNotes("   "));
        Assert.Equal("troco do turno", CaixaOpeningDraft.NormalizeNotes("  troco do turno "));
    }

    [Fact]
    public void Observacao_longa_e_cortada() =>
        Assert.Equal(CaixaOpeningDraft.MaxNotesLength,
            CaixaOpeningDraft.NormalizeNotes(new string('a', 900))!.Length);

    [Fact]
    public void Validate_devolve_valor_e_observacao()
    {
        var error = CaixaOpeningDraft.Validate("100,00", " abertura ", out var result);
        Assert.Null(error);
        Assert.Equal(100m, result!.Balance);
        Assert.Equal("abertura", result.Notes);
    }

    [Fact]
    public void Validate_com_valor_invalido_informa_erro()
    {
        Assert.NotNull(CaixaOpeningDraft.Validate("x", null, out var result));
        Assert.Null(result);
    }
}
