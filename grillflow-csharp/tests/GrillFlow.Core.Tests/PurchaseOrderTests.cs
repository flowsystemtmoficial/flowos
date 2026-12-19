using System.Text.Json;
using GrillFlow.Core.Models;
using Xunit;

namespace GrillFlow.Core.Tests;

public sealed class PurchaseOrderTests
{
    [Theory]
    [InlineData("rascunho", true, true, false, true)]
    [InlineData("enviada", false, false, true, true)]
    [InlineData("recebida", false, false, false, false)]
    [InlineData("cancelada", false, false, false, false)]
    public void Status_drives_available_actions(string status, bool edit, bool send, bool receive, bool cancel)
    {
        var o = new PurchaseOrder { Status = status };
        Assert.Equal(edit, o.CanEdit);
        Assert.Equal(send, o.CanSend);
        Assert.Equal(receive, o.CanReceive);
        Assert.Equal(cancel, o.CanCancel);
    }

    [Fact]
    public void Maps_and_formats()
    {
        var o = JsonSerializer.Deserialize<PurchaseOrder>(
            "{\"id\":\"1\",\"number\":7,\"supplierName\":\"Silva\",\"status\":\"enviada\",\"total\":90,\"expectedDate\":\"2026-12-20\",\"itemCount\":3}")!;
        Assert.Equal("Ordem #7", o.Title);
        Assert.Equal("Enviada", o.StatusText);
        Assert.Contains("entrega prevista 20/12/2026", o.Summary);
        Assert.Contains("3 itens", o.Summary);
    }
}
