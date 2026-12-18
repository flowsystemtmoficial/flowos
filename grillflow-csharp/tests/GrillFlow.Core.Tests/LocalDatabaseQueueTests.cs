using GrillFlow.Offline;
using Microsoft.Data.Sqlite;
using Xunit;

namespace GrillFlow.Core.Tests;

public class LocalDatabaseQueueTests
{
    private static string TempDb() => Path.Combine(Path.GetTempPath(), $"grill-db-{Guid.NewGuid():N}.db");

    private static void Cleanup(string path)
    {
        SqliteConnection.ClearAllPools();
        try { if (File.Exists(path)) File.Delete(path); } catch { }
    }

    [Fact]
    public void FailedAttempt_KeepsPending_AndCounts()
    {
        var path = TempDb();
        try
        {
            using var db = new LocalDatabase(path);
            db.EnqueueMutation("grill:openTable", "{}", "m1");

            Assert.Equal(1, db.RegisterFailedAttempt("m1", "x"));
            Assert.Equal(2, db.RegisterFailedAttempt("m1", "x"));
            Assert.Equal(1, db.CountPending());
            Assert.Equal(0, db.CountFailed());
        }
        finally { Cleanup(path); }
    }

    [Fact]
    public void Requeue_ResetsAttemptsAndStatus()
    {
        var path = TempDb();
        try
        {
            using var db = new LocalDatabase(path);
            db.EnqueueMutation("grill:openTable", "{}", "m1");
            db.RegisterFailedAttempt("m1", "x");
            db.MarkMutation("m1", "failed", "x");

            db.RequeueMutation("m1");

            Assert.Equal(1, db.CountPending());
            Assert.Equal(1, db.RegisterFailedAttempt("m1", "y"));
        }
        finally { Cleanup(path); }
    }

    [Fact]
    public void LegacyDatabase_WithoutAttemptsColumn_IsMigrated()
    {
        var path = TempDb();
        try
        {
            using (var conn = new SqliteConnection($"Data Source={path}"))
            {
                conn.Open();
                using var cmd = conn.CreateCommand();
                cmd.CommandText = """
                    CREATE TABLE sync_queue (
                        id INTEGER PRIMARY KEY AUTOINCREMENT,
                        client_mutation_id TEXT NOT NULL UNIQUE,
                        path TEXT NOT NULL, args_json TEXT NOT NULL,
                        created_at TEXT NOT NULL,
                        status TEXT NOT NULL DEFAULT 'pending', error TEXT);
                    INSERT INTO sync_queue (client_mutation_id, path, args_json, created_at)
                    VALUES ('old', 'grill:openTable', '{}', '2026-01-01');
                    """;
                cmd.ExecuteNonQuery();
            }
            SqliteConnection.ClearAllPools();

            using var db = new LocalDatabase(path);
            Assert.Equal(1, db.CountPending());
            Assert.Equal(1, db.RegisterFailedAttempt("old", "x"));
        }
        finally { Cleanup(path); }
    }

    [Fact]
    public async Task ConcurrentAccess_DoesNotThrow()
    {
        var path = TempDb();
        try
        {
            using var db = new LocalDatabase(path);
            var tasks = Enumerable.Range(0, 8).Select(t => Task.Run(() =>
            {
                for (var i = 0; i < 50; i++)
                {
                    db.EnqueueMutation("grill:placeOrder", "{}", $"m{t}-{i}");
                    db.CountPending();
                    db.SetCache("k", "{}");
                    db.GetCache("k");
                }
            }));
            await Task.WhenAll(tasks);
            Assert.Equal(400, db.CountPending());
        }
        finally { Cleanup(path); }
    }
}
