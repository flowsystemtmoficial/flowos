using System.Text.Json;
using GrillFlow.Core.Models;
using Xunit;

namespace GrillFlow.Core.Tests;

public sealed class PaymentReportsTests
{
    [Fact]
    public void Payment_types_round_trip_between_code_and_label()
    {
        Assert.Equal("Pix", PaymentTypes.Label("PIX"));
        Assert.Equal("Outro", PaymentTypes.Label("xpto"));
        Assert.Equal("credit_account", PaymentTypes.CodeOf("Fiado (conta do cliente)"));
        Assert.Equal("other", PaymentTypes.CodeOf("?"));
        Assert.All(PaymentTypes.All, t => Assert.Equal(t.Code, PaymentTypes.CodeOf(t.Label)));
    }

    [Fact]
    public void Maps_payments_report()
    {
        var r = JsonSerializer.Deserialize<PaymentsReport>(
            """{"total":100,"count":3,"rows":[{"method":"PIX","type":"pix","count":3,"total":100,"percent":100}]}""")!;
        Assert.Equal("Pix", r.Rows[0].TypeText);
        Assert.Equal("100%", r.Rows[0].PercentText);
    }

    [Fact]
    public void Caixa_shift_formats_status_and_operator()
    {
        var open = JsonSerializer.Deserialize<CaixaShift>(
            """{"id":"1","status":"aberto","openedBy":"ana","openedAt":1766000000000,"initialBalance":50,"currentBalance":80,"salesTotal":30,"salesCount":2}""")!;
        Assert.True(open.IsOpen);
        Assert.Equal("Aberto", open.StatusText);
        Assert.Equal("ana", open.OpenedByText);
        Assert.Equal("—", open.ClosedByText);
        Assert.Equal("—", open.ClosedText);
        var closed = new CaixaShift { Status = "fechado", OpenedBy = "ana", ClosedBy = "bia", ClosedByName = "Bia Souza" };
        Assert.Equal("ana", closed.OpenedByText);
        Assert.Equal("Bia Souza", closed.ClosedByText);
    }
}
