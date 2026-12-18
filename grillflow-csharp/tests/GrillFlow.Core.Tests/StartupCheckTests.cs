using GrillFlow.Core.Config;
using Xunit;

namespace GrillFlow.Core.Tests;

public class StartupCheckTests
{
    [Theory]
    [InlineData("")]
    [InlineData("   ")]
    public void Empty_OrgSlug_Is_A_Problem(string slug)
    {
        var problems = StartupCheck.Problems(new ApiOptions { OrgSlug = slug });

        var problem = Assert.Single(problems);
        Assert.Contains("OrgSlug", problem);
        Assert.Contains("run.cmd -Slug", StartupCheck.UserMessage(problems));
    }

    [Fact]
    public void Configured_OrgSlug_Has_No_Problems() =>
        Assert.Empty(StartupCheck.Problems(new ApiOptions { OrgSlug = "braga" }));
}
