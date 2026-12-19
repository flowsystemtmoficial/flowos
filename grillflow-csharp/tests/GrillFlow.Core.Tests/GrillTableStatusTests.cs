using GrillFlow.Core.Models;
using Xunit;

namespace GrillFlow.Core.Tests;

public class GrillTableStatusTests
{
    [Theory]
    [InlineData("livre", "Disponível", "livre")]
    [InlineData(null, "Disponível", "livre")]
    [InlineData("ocupada", "Em consumo", "ocupada")]
    [InlineData("aberta", "Em consumo", "ocupada")]
    [InlineData("fechando", "Em pagamento", "fechando")]
    [InlineData("agrupada", "Em consumo", "ocupada")]
    public void Mesa_expoe_apenas_tres_estados(string? status, string label, string displayKey)
    {
        var t = new GrillTable { TableNumber = 1, Status = status ?? "" };
        Assert.Equal(label, t.StatusLabel);
        Assert.Equal(displayKey, t.DisplayStatusKey);
    }

    [Fact]
    public void Mesa_agrupada_continua_sem_selecao()
        => Assert.False(new GrillTable { TableNumber = 2, Status = "agrupada" }.CanSelect);
}

public class GrillTableInfoTests
{
    [Fact]
    public void Mesa_le_ident_e_pessoas_do_servidor()
    {
        var t = System.Text.Json.JsonSerializer.Deserialize<GrillTable>(
            "{\"tableNumber\":11,\"status\":\"ocupada\",\"ident\":\"Grupo Saipos\",\"guestCount\":3}")!;
        Assert.Equal("Grupo Saipos", t.Ident);
        Assert.Equal(3, t.GuestCount);
    }

    [Fact]
    public void Linha_so_edita_com_lineId_e_mostra_observacao()
    {
        Assert.False(new MesaOrderLine { Nome = "X" }.CanEdit);
        var l = new MesaOrderLine { Nome = "X", LineId = "abc", Note = "sem cebola" };
        Assert.True(l.CanEdit);
        Assert.True(l.HasNote);
        Assert.False(new MesaOrderLine { Nome = "X", Note = "  " }.HasNote);
    }
}
