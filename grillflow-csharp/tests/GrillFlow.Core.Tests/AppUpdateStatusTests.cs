using Xunit;
using GrillFlow.Core.Config;

namespace GrillFlow.Core.Tests;

public class AppUpdateStatusTests
{
    private static AppUpdateStatus Make(AppUpdateState state, string? next = null, DateTimeOffset? at = null, string? detail = null) =>
        new(state, "1.0.8", next, at, detail);

    [Theory]
    [InlineData(AppUpdateState.Checking, true)]
    [InlineData(AppUpdateState.Downloading, true)]
    [InlineData(AppUpdateState.Ready, false)]
    [InlineData(AppUpdateState.UpToDate, false)]
    [InlineData(AppUpdateState.Error, false)]
    [InlineData(AppUpdateState.Unavailable, false)]
    public void IsBusy_so_durante_verificacao_e_download(AppUpdateState state, bool busy) =>
        Assert.Equal(busy, Make(state).IsBusy);

    [Fact]
    public void Headline_cita_a_versao_nova_quando_baixando_ou_pronta()
    {
        Assert.Contains("1.0.9", Make(AppUpdateState.Downloading, "1.0.9").Headline);
        var ready = Make(AppUpdateState.Ready, "1.0.9").Headline;
        Assert.Contains("1.0.9", ready);
        Assert.Contains("fechar", ready);
    }

    [Fact]
    public void Headline_indisponivel_usa_o_motivo()
    {
        Assert.Equal("fora do instalador", Make(AppUpdateState.Unavailable, detail: "fora do instalador").Headline);
        Assert.Contains("indisponível", Make(AppUpdateState.Unavailable).Headline);
    }

    [Fact]
    public void Headline_erro_nao_expoe_mensagem_tecnica()
    {
        var h = Make(AppUpdateState.Error, detail: "System.Net.Http.HttpRequestException: boom").Headline;
        Assert.DoesNotContain("HttpRequestException", h);
    }

    [Fact]
    public void LastCheckText_formata_data_local_ou_avisa()
    {
        Assert.Equal("ainda não verificado", Make(AppUpdateState.Idle).LastCheckText);
        var t = new DateTimeOffset(2026, 12, 18, 15, 30, 0, TimeSpan.Zero);
        Assert.Equal(t.ToLocalTime().ToString("dd/MM/yyyy HH:mm"), Make(AppUpdateState.UpToDate, at: t).LastCheckText);
    }
}
