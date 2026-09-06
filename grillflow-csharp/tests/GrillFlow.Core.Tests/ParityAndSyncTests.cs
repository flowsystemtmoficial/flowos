using GrillFlow.Core.Models;
using GrillFlow.Core.Services;
using GrillFlow.Offline;
using Xunit;

namespace GrillFlow.Core.Tests;

public class RouteAfterAuthTests
{
    [Fact]
    public void RouteAfterAuth_NeedsPasswordChange_GoesToChangePassword()
    {
        var store = new MemorySessionStore();
        store.SetSession(new LoginResponse
        {
            Token = "t",
            User = new AuthUserDto { Email = "a@b.com", Role = "grill_admin", NeedsPasswordChange = true },
        });
        Assert.Equal("ChangePassword", GrillAccess.RouteAfterAuth(store));
    }

    [Fact]
    public void RouteAfterAuth_NormalUser_UsesHomeRoute()
    {
        var store = new MemorySessionStore();
        store.SetSession(new LoginResponse
        {
            Token = "t",
            User = new AuthUserDto { Email = "a@b.com", Role = "grill_garcom", NeedsPasswordChange = false },
        });
        Assert.Equal("Mesas", GrillAccess.RouteAfterAuth(store));
    }

    [Fact]
    public void ClearNeedsPasswordChange_UnblocksHome()
    {
        var store = new MemorySessionStore();
        store.SetSession(new LoginResponse
        {
            Token = "t",
            User = new AuthUserDto { Email = "a@b.com", Role = "grill_caixa", NeedsPasswordChange = true },
        });
        store.ClearNeedsPasswordChange();
        Assert.False(GrillAccess.NeedsPasswordChange(store));
        Assert.Equal("Caixa", GrillAccess.RouteAfterAuth(store));
    }
}

public class SyncQueueCountTests
{
    [Fact]
    public void Pending_And_Failed_Counts()
    {
        var path = Path.Combine(Path.GetTempPath(), $"grill-sync-{Guid.NewGuid():N}.db");
        try
        {
            using var db = new LocalDatabase(path);
            Assert.Equal(0, db.CountPending());
            Assert.Equal(0, db.CountFailed());

            db.EnqueueMutation("grill:openTable", "{\"tableNumber\":1}", "m1");
            db.EnqueueMutation("grill:placeOrder", "{}", "m2");
            Assert.Equal(2, db.CountPending());

            db.MarkMutation("m1", "failed", "timeout");
            Assert.Equal(1, db.CountPending());
            Assert.Equal(1, db.CountFailed());

            db.MarkMutation("m1", "pending", null);
            Assert.Equal(2, db.CountPending());
            Assert.Equal(0, db.CountFailed());
        }
        finally
        {
            Microsoft.Data.Sqlite.SqliteConnection.ClearAllPools();
            try { if (File.Exists(path)) File.Delete(path); } catch { }
            try { if (File.Exists(path + "-wal")) File.Delete(path + "-wal"); } catch { }
            try { if (File.Exists(path + "-shm")) File.Delete(path + "-shm"); } catch { }
        }
    }
}

public class CancelSalePayloadTests
{
    [Fact]
    public void CancelSale_AnonymousObject_IncludesRefundCaixa()
    {
        var saleId = "sale-1";
        var reason = "teste";
        var refundCaixa = true;
        var payload = new { saleId, reason, refundCaixa };
        var json = System.Text.Json.JsonSerializer.Serialize(payload);
        Assert.Contains("\"saleId\":\"sale-1\"", json);
        Assert.Contains("\"reason\":\"teste\"", json);
        Assert.Contains("\"refundCaixa\":true", json);
    }
}
