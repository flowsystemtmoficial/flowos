using System.Text.Json;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;
using Xunit;

namespace GrillFlow.Core.Tests;

public sealed class StoreCatalogTests
{
    [Theory]
    [InlineData("Entregadores")]
    [InlineData("Garcons")]
    [InlineData("MesasCadastro")]
    [InlineData("MotivosCancelamento")]
    [InlineData("StatusVenda")]
    [InlineData("Turnos")]
    [InlineData("Usuarios")]
    public void New_store_options_are_admin_only(string key)
    {
        Assert.True(GrillAccess.IsStoreAdminModule(key));
        Assert.True(GrillAccess.CanAccessModule(GrillAccess.RoleAdmin, key));
        Assert.False(GrillAccess.CanAccessModule(GrillAccess.RoleCaixa, key));
        Assert.False(GrillAccess.CanAccessModule(GrillAccess.RoleGarcom, key));
        Assert.False(GrillAccess.CanAccessModule(GrillAccess.RoleCozinheiro, key));
    }

    [Theory]
    [InlineData("9:05", "09:05")]
    [InlineData("18:30", "18:30")]
    [InlineData(" 00:00 ", "00:00")]
    public void Shift_time_is_normalized(string input, string expected) =>
        Assert.Equal(expected, Shift.NormalizeTime(input));

    [Theory]
    [InlineData("")]
    [InlineData("25:00")]
    [InlineData("12:60")]
    [InlineData("abc")]
    [InlineData("1230")]
    public void Shift_time_rejects_invalid(string input) => Assert.Null(Shift.NormalizeTime(input));

    [Fact]
    public void Maps_server_json()
    {
        var shift = JsonSerializer.Deserialize<Shift>("""{"_id":"1","name":"Almoço","startTime":"11:00","endTime":"15:00","isDefault":false}""")!;
        Assert.Equal("11:00 – 15:00", shift.Range);
        var status = JsonSerializer.Deserialize<SaleStatus>("""{"_id":"2","name":"Aberta","color":"#3B82F6","isDefault":true}""")!;
        Assert.True(status.IsDefault);
        Assert.Equal("#3B82F6", status.Color);
    }
}
