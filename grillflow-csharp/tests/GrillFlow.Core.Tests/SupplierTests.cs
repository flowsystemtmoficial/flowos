using System.Text.Json;
using GrillFlow.Core.Models;
using Xunit;

namespace GrillFlow.Core.Tests;

public sealed class SupplierTests
{
    [Theory]
    [InlineData("529.982.247-25", true)]
    [InlineData("52998224726", false)]
    [InlineData("11111111111", false)]
    public void Cpf_check_digits(string cpf, bool ok) => Assert.Equal(ok, SupplierRules.IsValidCpf(cpf));

    [Fact]
    public void Validate_requires_name_and_checks_optional_fields()
    {
        Assert.NotNull(SupplierRules.Validate(" ", "", "", ""));
        Assert.Null(SupplierRules.Validate("Padaria", "", "", ""));
        Assert.Null(SupplierRules.Validate("Silva", "11.222.333/0001-81", "(85) 3222-1234", "a@b.com"));
        Assert.NotNull(SupplierRules.Validate("A", "123", "", ""));
        Assert.NotNull(SupplierRules.Validate("A", "", "123", ""));
        Assert.NotNull(SupplierRules.Validate("A", "", "", "x@y"));
    }

    [Fact]
    public void Summary_formats_and_skips_empty_parts()
    {
        var list = JsonSerializer.Deserialize<List<Supplier>>(
            """[{"id":"s1","name":"Silva","document":"11222333000181","phone":"85999991234","email":""}]""")!;
        Assert.Equal("s1", list[0].Id);
        Assert.Equal("11.222.333/0001-81 · (85) 99999-1234", list[0].Summary);
        Assert.Equal("", new Supplier { Name = "X" }.Summary);
    }
}
