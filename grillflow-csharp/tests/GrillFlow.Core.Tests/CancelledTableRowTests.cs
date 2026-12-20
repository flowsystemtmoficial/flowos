using System.Text.Json;
using GrillFlow.Core.Models;
using Xunit;

namespace GrillFlow.Core.Tests;

public class CancelledTableRowTests
{
    private static CancelledTableOrder Order(int mesa, long at, string itemsJson) => new()
    {
        TableNumber = mesa,
        CancelledAt = at,
        Items = JsonDocument.Parse(itemsJson).RootElement.Clone(),
    };

    [Fact]
    public void Group_JuntaPedidosDaMesmaMesaNoMesmoMinuto()
    {
        var t = 1_700_000_000_000L;
        var rows = CancelledTableRow.Group(new[]
        {
            Order(3, t, "[{\"nome\":\"Burger\",\"quantidade\":2,\"preco\":10}]"),
            Order(3, t + 5_000, "[{\"nome\":\"Suco\",\"quantidade\":1,\"preco\":5}]"),
            Order(4, t, "[{\"nome\":\"Pizza\",\"quantidade\":1,\"preco\":30}]"),
        });

        Assert.Equal(2, rows.Count);
        var mesa3 = rows.Single(r => r.TableNumber == 3);
        Assert.Equal(3, mesa3.ItemCount);
        Assert.Equal(25m, mesa3.Total);
    }

    [Fact]
    public void Group_MesasCanceladasEmMinutosDiferentesViramLinhasSeparadas()
    {
        var t = 1_700_000_000_000L;
        var rows = CancelledTableRow.Group(new[]
        {
            Order(3, t, "[]"),
            Order(3, t + 10 * 60_000, "[]"),
        });
        Assert.Equal(2, rows.Count);
    }

    [Fact]
    public void Group_CarregaOMotivoDoCancelamento()
    {
        var t = 1_700_000_000_000L;
        var comMotivo = Order(5, t, "[]");
        comMotivo.CancelReason = "  Desistência do cliente ";
        var semMotivo = Order(6, t, "[]");

        var rows = CancelledTableRow.Group(new[] { semMotivo, comMotivo });

        Assert.Equal("Motivo: Desistência do cliente", rows.Single(r => r.TableNumber == 5).ReasonLine);
        Assert.Equal("", rows.Single(r => r.TableNumber == 6).ReasonLine);
    }
}
