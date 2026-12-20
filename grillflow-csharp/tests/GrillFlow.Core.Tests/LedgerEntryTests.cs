using System.Text.Json;
using GrillFlow.Core.Models;
using Xunit;

namespace GrillFlow.Core.Tests;

public sealed class LedgerEntryTests
{
    [Fact]
    public void Maps_server_json_and_formats()
    {
        const string json = """
        {"income":100,"expense":40.5,"balance":59.5,"entries":[
          {"id":"1","type":"income","amount":100,"description":"Venda","category":"Vendas","day":"2026-12-10"},
          {"id":"2","type":"expense","amount":40.5,"description":"Luz","category":"","day":"2026-12-11"}]}
        """;
        var r = JsonSerializer.Deserialize<LedgerResult>(json)!;
        Assert.Equal(59.5m, r.Balance);
        Assert.True(r.Entries[0].IsIncome);
        Assert.StartsWith("+ ", r.Entries[0].AmountText);
        Assert.StartsWith("− ", r.Entries[1].AmountText);
        Assert.Equal("Sem categoria", r.Entries[1].CategoryText);
        Assert.Equal("11/12/2026", r.Entries[1].DayText);
    }

    [Fact]
    public void Maps_due_paid_account_and_balance()
    {
        const string json = """
        {"id":"9","type":"expense","amount":5800,"description":"Aluguel","category":"Aluguel","day":"2026-10-01",
         "dueDay":"2026-10-16","paidDay":"2026-10-15","paid":true,"bankAccountName":"Itaú","paymentMethod":"Boleto","balance":-5800}
        """;
        var e = JsonSerializer.Deserialize<LedgerEntry>(json)!;
        Assert.Equal("16/10/2026", e.DueText);
        Assert.Equal("01/10/2026", e.IssueText);
        Assert.Equal("15/10/2026", e.PaidText);
        Assert.Equal("Itaú · Aluguel", e.TitleText);
        Assert.StartsWith("-", e.ValueText);
        Assert.Equal("👍", e.PayGlyph);
        Assert.Equal(-5800m, e.Balance);
    }

    [Fact]
    public void Unpaid_has_no_payment_date_and_falls_back_to_issue_for_due()
    {
        var e = new LedgerEntry { Type = LedgerEntry.IncomeType, Amount = 10, Description = "X", Day = "2026-12-01", PaidDay = "2026-12-02" };
        Assert.Equal("", e.PaidText);
        Assert.Equal("01/12/2026", e.DueText);
        Assert.Equal("👎", e.PayGlyph);
        Assert.DoesNotContain("-", e.ValueText.Substring(0, 1));
    }

    [Fact]
    public void Transfer_leg_cannot_be_edited()
    {
        var e = JsonSerializer.Deserialize<LedgerEntry>("""{"id":"1","type":"expense","amount":10,"description":"T","isTransfer":true,"supplierName":"X"}""")!;
        Assert.True(e.IsTransfer);
        Assert.False(e.CanEdit);
        Assert.Equal("X", e.SupplierName);
        Assert.True(new LedgerEntry().CanEdit);
    }
}
