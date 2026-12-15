using FgaDashboard.App.Models;
using FgaDashboard.App.Services;
using Xunit;

namespace FgaDashboard.Tests;

public sealed class HistoryStoreTests : IDisposable
{
    private readonly string _dir = Path.Combine(Path.GetTempPath(), "flowos-history-" + Guid.NewGuid().ToString("N"));

    public void Dispose()
    {
        try { Directory.Delete(_dir, true); } catch (IOException) { }
    }

    private static HistoryEntry Entry(string id) => new()
    {
        Id = id, ModuleKey = "barber", ActionKey = "run", Label = id, StartedAt = DateTimeOffset.Now,
    };

    [Fact]
    public void Entries_PersistAndRunningBecomesInterrupted()
    {
        var store = new HistoryStore(_dir);
        store.Push(Entry("job1"));
        var reloaded = new HistoryStore(_dir);
        var entry = Assert.Single(reloaded.Entries);
        Assert.Equal(JobStatus.Interrupted, entry.Status);
    }

    [Fact]
    public void Log_CanBeReadWhileWriterIsOpen()
    {
        var store = new HistoryStore(_dir);
        Assert.True(store.AppendLog("job1", "olá "));
        Assert.True(store.AppendLog("job1", "mundo"));
        Assert.Equal("olá mundo", store.ReadLog("job1"));
        store.CloseLog("job1");
        Assert.True(store.AppendLog("job1", "!"));
        Assert.Equal("olá mundo!", store.ReadLog("job1"));
    }

    [Fact]
    public void Push_BeyondLimit_DeletesLogsOfDroppedEntries()
    {
        var store = new HistoryStore(_dir);
        store.Push(Entry("old"));
        store.AppendLog("old", "x");
        store.CloseLog("old");
        for (var i = 0; i < 80; i++) store.Push(Entry("e" + i));
        Assert.Equal("", store.ReadLog("old"));
    }

    [Fact]
    public void Startup_PrunesOrphanLogs_AndClearDeletesLogs()
    {
        var store = new HistoryStore(_dir);
        store.Push(Entry("keep"));
        store.AppendLog("keep", "a");
        store.AppendLog("orphan", "b");
        store.CloseLog("keep");
        store.CloseLog("orphan");
        var reloaded = new HistoryStore(_dir);
        Assert.Equal("a", reloaded.ReadLog("keep"));
        Assert.Equal("", reloaded.ReadLog("orphan"));
        reloaded.Clear();
        Assert.Equal("", reloaded.ReadLog("keep"));
    }
}
