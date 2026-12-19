using System.Text.Json;
using GrillFlow.Core.Models;
using Xunit;

namespace GrillFlow.Core.Tests;

public sealed class StockEntryTests
{
    [Fact]
    public void Maps_entry_and_formats()
    {
        var e = JsonSerializer.Deserialize<StockEntry>(
            "{\"id\":\"1\",\"number\":\"123\",\"supplierName\":\"Silva\",\"issueDate\":\"2026-12-10\",\"total\":50,\"status\":\"lancada\",\"itemCount\":2}")!;
        Assert.Equal("Nota 123", e.Title);
        Assert.Equal("10/12/2026", e.DateText);
        Assert.True(e.CanCancel);
        Assert.Contains("Silva", e.Summary);
        Assert.Contains("2 itens", e.Summary);
    }

    [Fact]
    public void Cancelled_entry_and_missing_number()
    {
        var e = new StockEntry { Status = "cancelada", ItemCount = 1 };
        Assert.False(e.CanCancel);
        Assert.Equal("Cancelada", e.StatusText);
        Assert.Equal("Nota sem número", e.Title);
        Assert.Contains("Sem fornecedor", e.Summary);
    }

    [Fact]
    public void Item_line_shows_total()
    {
        var i = new StockEntryItem { Name = "Picanha", Unit = "kg", Quantity = 2m, UnitCost = 40m };
        Assert.Contains("2 kg", i.Line);
        Assert.Contains("80", i.Line);
    }
}
