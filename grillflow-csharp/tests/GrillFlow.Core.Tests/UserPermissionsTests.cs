using GrillFlow.Core.Services;
using Xunit;

namespace GrillFlow.Core.Tests;

public class UserPermissionsTests
{
    [Fact]
    public void NullPermissions_KeepsRoleDefaults()
    {
        Assert.True(GrillAccess.CanAccessModule(GrillAccess.RoleCaixa, "Caixa", null));
        Assert.False(GrillAccess.CanAccessModule(GrillAccess.RoleCaixa, "Financeiro", null));
        Assert.False(GrillAccess.CanAccessModule(GrillAccess.RoleGarcom, "Contas", null));
    }

    [Fact]
    public void Permissions_ExtendBeyondRole()
    {
        string[] perms = ["Mesas", "RelVendasPeriodo"];
        Assert.True(GrillAccess.CanAccessModule(GrillAccess.RoleGarcom, "RelVendasPeriodo", perms));
        Assert.True(GrillAccess.CanAccessModule(GrillAccess.RoleGarcom, "Mesas", perms));
    }

    [Fact]
    public void Permissions_RestrictWithinRole()
    {
        string[] perms = ["Mesas"];
        Assert.False(GrillAccess.CanAccessModule(GrillAccess.RoleCaixa, "Caixa", perms));
        Assert.True(GrillAccess.CanAccessModule(GrillAccess.RoleCaixa, "mesas", perms));
    }

    [Fact]
    public void Permissions_NeverBlockBasicRoutes()
    {
        string[] perms = [];
        foreach (var key in new[] { "CommandCenter", "Login", "Support", "ChangePassword" })
            Assert.True(GrillAccess.CanAccessModule(GrillAccess.RoleGarcom, key, perms), key);
    }

    [Fact]
    public void Admin_IgnoresPermissionList()
    {
        string[] perms = [];
        Assert.True(GrillAccess.CanAccessModule(GrillAccess.RoleAdmin, "Usuarios", perms));
    }

    [Fact]
    public void Catalog_HasNoDuplicateKeys_AndCoversAllStoreAdminModules()
    {
        var keys = GrillAccess.PermissionGroups.SelectMany(g => g.Items.Select(i => i.Key)).ToList();
        Assert.Equal(keys.Count, keys.Distinct(StringComparer.OrdinalIgnoreCase).Count());
        foreach (var admin in GrillAccess.StoreAdminModules)
            Assert.Contains(admin, keys, StringComparer.OrdinalIgnoreCase);
    }
}
