using GrillFlow.Core.Models;
using Xunit;

namespace GrillFlow.Core.Tests;

public sealed class FiscalProfileTests
{
    [Theory]
    [InlineData("11.222.333/0001-81", true)]
    [InlineData("11222333000181", true)]
    [InlineData("11222333000182", false)]
    [InlineData("00000000000000", false)]
    [InlineData("123", false)]
    [InlineData("", false)]
    public void Cnpj_check_digits(string cnpj, bool ok) => Assert.Equal(ok, FiscalProfileRules.IsValidCnpj(cnpj));

    private static FiscalProfile Ok() => new() { LegalName = "Braga LTDA", Cnpj = "11.222.333/0001-81" };

    [Fact]
    public void Minimal_profile_is_valid() => Assert.Null(FiscalProfileRules.Validate(Ok()));

    [Fact]
    public void Requires_legal_name_and_cnpj()
    {
        var p = Ok(); p.LegalName = " ";
        Assert.NotNull(FiscalProfileRules.Validate(p));
        p = Ok(); p.Cnpj = "";
        Assert.NotNull(FiscalProfileRules.Validate(p));
    }

    [Theory]
    [InlineData("ISENTO", true)]
    [InlineData("06.123.456-7", true)]
    [InlineData("abc", false)]
    public void State_registration(string ie, bool ok)
    {
        var p = Ok(); p.StateRegistration = ie;
        Assert.Equal(ok, FiscalProfileRules.Validate(p) is null);
    }
}
