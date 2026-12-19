using GrillFlow.Core.Models;
using Xunit;

namespace GrillFlow.Core.Tests;

public sealed class StoreProfileTests
{
    [Fact]
    public void Requires_name() => Assert.NotNull(StoreProfileRules.Validate(new StoreProfile { Name = " " }));

    [Fact]
    public void Minimal_profile_is_valid() => Assert.Null(StoreProfileRules.Validate(new StoreProfile { Name = "Braga" }));

    [Theory]
    [InlineData("(85) 99999-1234", true)]
    [InlineData("8532221234", true)]
    [InlineData("123", false)]
    public void Phone_needs_ddd_and_number(string phone, bool ok) =>
        Assert.Equal(ok, StoreProfileRules.Validate(new StoreProfile { Name = "A", Phone = phone }) is null);

    [Theory]
    [InlineData("a@b.com", true)]
    [InlineData("a@b", false)]
    [InlineData("@b.com", false)]
    public void Email_shape(string email, bool ok) =>
        Assert.Equal(ok, StoreProfileRules.Validate(new StoreProfile { Name = "A", Email = email }) is null);

    [Fact]
    public void Zip_and_state_are_checked()
    {
        Assert.NotNull(StoreProfileRules.Validate(new StoreProfile { Name = "A", Zip = "123" }));
        Assert.Null(StoreProfileRules.Validate(new StoreProfile { Name = "A", Zip = "62600-000", State = "CE" }));
        Assert.NotNull(StoreProfileRules.Validate(new StoreProfile { Name = "A", State = "CEA" }));
    }
}
