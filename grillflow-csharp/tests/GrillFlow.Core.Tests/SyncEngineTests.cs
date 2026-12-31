using System.Text.Json;
using GrillFlow.Core.Api;
using GrillFlow.Core.Config;
using GrillFlow.Core.Logging;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;
using GrillFlow.Offline;
using Microsoft.Data.Sqlite;
using Microsoft.Extensions.Options;
using Xunit;

namespace GrillFlow.Core.Tests;

public class SyncEngineTests : IDisposable
{
    private sealed class FakeApi : IGrillSyncApi
    {
        public Func<JsonElement, Task<object?>> OnPush { get; set; } = _ => Task.FromResult<object?>(null);
        public Func<Task<object?>> OnPull { get; set; } = () => Task.FromResult<object?>(null);
        public List<JsonElement> Pushes { get; } = new();

        public async Task<object?> SyncPushAsync(object args, CancellationToken ct = default)
        {
            var el = JsonSerializer.SerializeToElement(args);
            Pushes.Add(el);
            return await OnPush(el);
        }

        public Task<object?> SyncPullAsync(object args, CancellationToken ct = default) => OnPull();
        public Task<List<GrillTable>> GetTablesAsync(CancellationToken ct = default) => throw new HttpRequestException("sem rede");
        public Task<List<GrillOrder>> GetActiveOrdersAsync(CancellationToken ct = default) => Task.FromResult(new List<GrillOrder>());
        public Task<List<MenuItem>> GetMenuItemsAsync(string? categoria = null, bool includeInactive = false, CancellationToken ct = default) =>
            Task.FromResult(new List<MenuItem>());
    }

    private readonly string _path = Path.Combine(Path.GetTempPath(), $"grill-engine-{Guid.NewGuid():N}.db");
    private readonly LocalDatabase _db;
    private readonly FakeApi _api = new();
    private readonly SyncEngine _engine;

    public SyncEngineTests()
    {
        AppLog.Configure(Path.Combine(Path.GetTempPath(), "grill-test-logs"));
        _db = new LocalDatabase(_path);
        _engine = new SyncEngine(_db, _api, Options.Create(new OfflineOptions { DeviceId = "dev-1" }));
    }

    public void Dispose()
    {
        _db.Dispose();
        SqliteConnection.ClearAllPools();
        try { File.Delete(_path); } catch { }
    }

    private static object? Result(string json) => JsonDocument.Parse(json).RootElement.Clone();

    [Fact]
    public async Task Only_Server_Confirmed_Mutations_Are_Applied()
    {
        _db.EnqueueMutation("grill:openTable", "{\"tableNumber\":1}", "m1");
        _db.EnqueueMutation("grill:openTable", "{\"tableNumber\":2}", "m2");
        _api.OnPush = _ => Task.FromResult(Result("{\"applied\":[{\"clientMutationId\":\"m1\"}],\"rejected\":[],\"conflicts\":[]}"));

        var result = await _engine.SyncAsync();

        Assert.Equal(1, result.Pushed);
        Assert.Equal(1, _db.CountPending()); // m2 sem confirmação continua na fila
        Assert.Equal(0, _db.CountFailed());
    }

    [Fact]
    public async Task Rejected_And_Conflicts_Become_Failed()
    {
        _db.EnqueueMutation("grill:openTable", "{}", "m1");
        _db.EnqueueMutation("grill:openTable", "{}", "m2");
        _api.OnPush = _ => Task.FromResult(Result(
            "{\"applied\":[],\"rejected\":[{\"clientMutationId\":\"m1\",\"error\":\"caixa fechado\"}]," +
            "\"conflicts\":[{\"clientMutationId\":\"m2\",\"error\":\"Mesa já ocupada\"}]}"));

        var result = await _engine.SyncAsync();

        Assert.Equal(0, result.Pushed);
        Assert.Equal(0, _db.CountPending());
        Assert.Equal(2, _db.CountFailed());
        Assert.Contains(result.Conflicts, c => c.ClientMutationId == "m1" && c.Message == "caixa fechado");
    }

    [Fact]
    public async Task Null_Push_Response_Does_Not_Mark_Anything_Applied()
    {
        _db.EnqueueMutation("grill:openTable", "{}", "m1");
        _api.OnPush = _ => Task.FromResult<object?>(null);

        var result = await _engine.SyncAsync();

        Assert.Equal(0, result.Pushed);
        Assert.Equal(1, _db.CountPending());
    }

    [Fact]
    public async Task Network_Failure_Keeps_Queue_And_Does_Not_Count_Attempts()
    {
        _db.EnqueueMutation("grill:openTable", "{}", "m1");
        _api.OnPush = _ => throw new HttpRequestException("sem rede");

        for (var i = 0; i < 10; i++) await _engine.SyncAsync();

        Assert.Equal(1, _db.CountPending());
        Assert.Equal(0, _db.CountFailed());
    }

    [Theory]
    [InlineData(401)]
    [InlineData(500)]
    [InlineData(503)]
    public async Task Session_Or_Server_Error_Keeps_Queue_And_Does_Not_Count_Attempts(int status)
    {
        _db.EnqueueMutation("grill:openTable", "{}", "m1");
        _api.OnPush = _ => throw new ConvexApiException("boom", status);

        for (var i = 0; i < 10; i++) await _engine.SyncAsync();

        Assert.Equal(1, _db.CountPending());
        Assert.Equal(0, _db.CountFailed());
    }

    [Fact]
    public async Task Client_Error_Fails_Only_After_Max_Attempts()
    {
        _db.EnqueueMutation("grill:openTable", "{}", "m1");
        _api.OnPush = _ => throw new ConvexApiException("boom", 400);

        for (var i = 0; i < 4; i++) await _engine.SyncAsync();
        Assert.Equal(1, _db.CountPending());
        Assert.Equal(0, _db.CountFailed());

        await _engine.SyncAsync(); // 5ª tentativa
        Assert.Equal(0, _db.CountPending());
        Assert.Equal(1, _db.CountFailed());
    }

    [Fact]
    public async Task Queue_Larger_Than_One_Batch_Is_Drained_In_One_Cycle()
    {
        for (var i = 0; i < 120; i++)
            _db.EnqueueMutation("grill:placeOrder", "{}", $"m{i:000}");
        _api.OnPush = req =>
        {
            var ids = req.GetProperty("mutations").EnumerateArray()
                .Select(m => $"{{\"clientMutationId\":\"{m.GetProperty("clientMutationId").GetString()}\"}}");
            return Task.FromResult(Result($"{{\"applied\":[{string.Join(",", ids)}]}}"));
        };

        var result = await _engine.SyncAsync();

        Assert.Equal(120, result.Pushed);
        Assert.Equal(0, _db.CountPending());
        Assert.Equal(3, _api.Pushes.Count);
    }

    [Fact]
    public async Task Retry_Requeues_Failed_Mutation()
    {
        _db.EnqueueMutation("grill:openTable", "{}", "m1");
        _db.MarkMutation("m1", "failed", "x");

        _engine.RetryConflict("m1");

        Assert.Equal(1, _db.CountPending());
        Assert.Equal(0, _db.CountFailed());
        await Task.CompletedTask;
    }

    [Fact]
    public async Task ExecuteOrEnqueue_Queues_On_Network_Error_And_Applies_Optimistic()
    {
        var res = await _engine.ExecuteOrEnqueueAsync(
            "grill:openTable",
            new { tableNumber = 7, waiterName = "Ana" },
            _ => throw new HttpRequestException("sem rede"));

        Assert.True(res.QueuedOffline);
        Assert.Equal(1, _db.CountPending());
        var table = Assert.Single(_engine.GetCachedTables(), t => t.TableNumber == 7);
        Assert.Equal("ocupada", table.Status);
        Assert.Equal("Ana", table.WaiterName);
    }

    [Fact]
    public async Task ExecuteOrEnqueue_Propagates_Business_Errors_Without_Queueing()
    {
        await Assert.ThrowsAsync<ConvexApiException>(() => _engine.ExecuteOrEnqueueAsync(
            "grill:openTable",
            new { tableNumber = 7 },
            _ => throw new ConvexApiException("Mesa já ocupada", 400)));

        Assert.Equal(0, _db.CountPending());
        Assert.Empty(_engine.GetCachedTables());
    }

    [Fact]
    public async Task Optimistic_PlaceOrder_Adds_Total_And_CloseTable_Resets()
    {
        await _engine.ExecuteOrEnqueueAsync("grill:openTable", new { tableNumber = 3 }, _ => throw new HttpRequestException("x"));
        await _engine.ExecuteOrEnqueueAsync(
            "grill:placeOrder",
            new { tableNumber = 3, items = new[] { new { nome = "Picanha", quantidade = 2, preco = 50m } } },
            _ => throw new HttpRequestException("x"));

        var table = _engine.GetCachedTables().Single(t => t.TableNumber == 3);
        Assert.Equal(100m, table.CurrentTotal);
        Assert.Single(_engine.GetCachedOrders());

        await _engine.ExecuteOrEnqueueAsync("grill:closeTable", new { tableNumber = 3 }, _ => throw new HttpRequestException("x"));

        table = _engine.GetCachedTables().Single(t => t.TableNumber == 3);
        Assert.Equal("livre", table.Status);
        Assert.Equal(0m, table.CurrentTotal);
        Assert.Empty(_engine.GetCachedOrders());
    }

    [Fact]
    public async Task Pull_Failure_Offline_Keeps_Previous_Cache()
    {
        await _engine.ExecuteOrEnqueueAsync("grill:openTable", new { tableNumber = 5 }, _ => throw new HttpRequestException("x"));
        _api.OnPull = () => throw new HttpRequestException("sem rede");

        await _engine.PullAndCacheAsync();

        Assert.Single(_engine.GetCachedTables());
    }
}
