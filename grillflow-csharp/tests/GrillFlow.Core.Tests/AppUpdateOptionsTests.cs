using GrillFlow.Core.Config;
using Xunit;

namespace GrillFlow.Core.Tests;

public class AppUpdateOptionsTests
{
    [Fact]
    public void Defaults_AutoApply_E_QuatroHoras()
    {
        var o = new AppUpdateOptions();
        Assert.True(o.AutoApply);
        Assert.Equal(TimeSpan.FromHours(4), o.CheckInterval);
    }

    [Theory]
    [InlineData(DayOfWeek.Monday, false)]
    [InlineData(DayOfWeek.Thursday, false)]
    [InlineData(DayOfWeek.Friday, true)]
    [InlineData(DayOfWeek.Saturday, true)]
    [InlineData(DayOfWeek.Sunday, true)]
    public void IsPausedOn_SextaADomingo(DayOfWeek day, bool expected) =>
        Assert.Equal(expected, AppUpdateOptions.IsPausedOn(day));

    [Theory]
    [InlineData(0, 240)]
    [InlineData(-5, 240)]
    [InlineData(1, 15)]
    [InlineData(60, 60)]
    [InlineData(99999, 1440)]
    public void CheckInterval_Valida_E_Limita(int configured, int expectedMinutes)
    {
        var o = new AppUpdateOptions { CheckIntervalMinutes = configured };
        Assert.Equal(TimeSpan.FromMinutes(expectedMinutes), o.CheckInterval);
    }
}
