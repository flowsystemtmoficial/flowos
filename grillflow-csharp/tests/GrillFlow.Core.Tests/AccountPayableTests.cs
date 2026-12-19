using System.Text.Json;
using GrillFlow.Core.Models;
using Xunit;

namespace GrillFlow.Core.Tests;

public sealed class AccountPayableTests
{
    private static AccountPayable Parse(string json) => JsonSerializer.Deserialize<AccountPayable>(json)!;

    [Fact]
    public void Maps_server_json_and_formats()
    {
        var a = Parse("""{"id":"p1","supplierName":"Silva","description":"Gás","category":"Energia","amount":120,"amountPaid":20,"remaining":100,"dueDate":"2026-12-30","status":"aberto"}""");
        Assert.Equal("p1", a.Id);
        Assert.Equal("Parcial", a.StatusText);
        Assert.Equal("30/12/2026", a.DueText);
        Assert.False(a.CanEdit);
        Assert.True(a.CanPay);
        Assert.Contains("Silva", a.Summary);
        Assert.Contains("vence 30/12/2026", a.Summary);
    }

    [Theory]
    [InlineData("pago", 10, "Pago")]
    [InlineData("vencido", 0, "Vencida")]
    [InlineData("vencido", 5, "Vencida (parcial)")]
    [InlineData("aberto", 0, "A vencer")]
    public void Status_text(string status, decimal paid, string expected)
    {
        var a = new AccountPayable { Status = status, AmountPaid = paid, DueDate = "2026-12-30" };
        Assert.Equal(expected, a.StatusText);
    }

    [Fact]
    public void Paid_account_cannot_be_paid_again() =>
        Assert.False(new AccountPayable { Status = "pago", AmountPaid = 10 }.CanPay);
}
