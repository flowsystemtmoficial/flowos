using GrillFlow.Core.Models;
using Xunit;

namespace GrillFlow.Core.Tests;

public class BankAccountTests
{
    [Fact]
    public void Validate_RecusaNomeVazioOuLongo()
    {
        Assert.NotNull(BankAccount.Validate("  "));
        Assert.NotNull(BankAccount.Validate(new string('a', 61)));
        Assert.Null(BankAccount.Validate("Itaú"));
    }

    [Fact]
    public void ContaPadrao_NaoPodeSerApagada()
    {
        Assert.False(new BankAccount { Name = "Cofre", IsDefault = true }.CanDelete);
        Assert.True(new BankAccount { Name = "BB" }.CanDelete);
    }

    [Fact]
    public void StatusEIcone()
    {
        var a = new BankAccount { Name = "Banco", Icon = "cartao" };
        Assert.Equal("Ativa", a.StatusText);
        Assert.Equal("💳", a.IconGlyph);
        Assert.Equal("🏦", BankAccount.IconGlyphFor("desconhecido"));
    }
}
