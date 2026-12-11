using Microsoft.Data.Sqlite;

namespace GrillFlow.Offline;

public sealed class LocalDatabase : IDisposable
{
    private readonly string _connectionString;
    private readonly SqliteConnection _connection;

    public LocalDatabase(string databasePath)
    {
        var fullPath = Path.IsPathRooted(databasePath)
            ? databasePath
            : Path.Combine(
                Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
                "GrillFlow",
                databasePath);
        Directory.CreateDirectory(Path.GetDirectoryName(fullPath)!);
        _connectionString = $"Data Source={fullPath}";
        _connection = new SqliteConnection(_connectionString);
        _connection.Open();
        EnsureSchema();
    }

    public SqliteConnection Connection => _connection;

    private void EnsureSchema()
    {
        using var cmd = _connection.CreateCommand();
        cmd.CommandText = """
            CREATE TABLE IF NOT EXISTS sync_queue (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                client_mutation_id TEXT NOT NULL UNIQUE,
                path TEXT NOT NULL,
                args_json TEXT NOT NULL,
                created_at TEXT NOT NULL,
                status TEXT NOT NULL DEFAULT 'pending',
                error TEXT
            );
            CREATE TABLE IF NOT EXISTS sync_meta (
                key TEXT PRIMARY KEY,
                value TEXT NOT NULL
            );
            CREATE TABLE IF NOT EXISTS cache_blob (
                key TEXT PRIMARY KEY,
                json TEXT NOT NULL,
                updated_at TEXT NOT NULL
            );
            """;
        cmd.ExecuteNonQuery();
    }

    public void EnqueueMutation(string path, string argsJson, string? clientMutationId = null)
    {
        // UUID com hífens — coluna grill_sync_log.client_mutation_id é UUID no Postgres
        var id = clientMutationId ?? Guid.NewGuid().ToString();
        using var cmd = _connection.CreateCommand();
        cmd.CommandText = """
            INSERT INTO sync_queue (client_mutation_id, path, args_json, created_at, status)
            VALUES ($id, $path, $args, $created, 'pending')
            """;
        cmd.Parameters.AddWithValue("$id", id);
        cmd.Parameters.AddWithValue("$path", path);
        cmd.Parameters.AddWithValue("$args", argsJson);
        cmd.Parameters.AddWithValue("$created", DateTimeOffset.UtcNow.ToString("O"));
        cmd.ExecuteNonQuery();
    }

    public int CountPending()
    {
        using var cmd = _connection.CreateCommand();
        cmd.CommandText = "SELECT COUNT(*) FROM sync_queue WHERE status = 'pending'";
        return Convert.ToInt32(cmd.ExecuteScalar());
    }

    public int CountFailed()
    {
        using var cmd = _connection.CreateCommand();
        cmd.CommandText = "SELECT COUNT(*) FROM sync_queue WHERE status = 'failed'";
        return Convert.ToInt32(cmd.ExecuteScalar());
    }

    public IReadOnlyList<QueuedMutation> GetPendingMutations(int limit = 50)
    {
        using var cmd = _connection.CreateCommand();
        cmd.CommandText = """
            SELECT client_mutation_id, path, args_json, created_at
            FROM sync_queue
            WHERE status = 'pending'
            ORDER BY id ASC
            LIMIT $limit
            """;
        cmd.Parameters.AddWithValue("$limit", limit);
        var list = new List<QueuedMutation>();
        using var reader = cmd.ExecuteReader();
        while (reader.Read())
        {
            list.Add(new QueuedMutation(
                reader.GetString(0),
                reader.GetString(1),
                reader.GetString(2),
                reader.GetString(3)));
        }
        return list;
    }

    public void MarkMutation(string clientMutationId, string status, string? error = null)
    {
        using var cmd = _connection.CreateCommand();
        cmd.CommandText = """
            UPDATE sync_queue
            SET status = $status, error = $error
            WHERE client_mutation_id = $id
            """;
        cmd.Parameters.AddWithValue("$status", status);
        cmd.Parameters.AddWithValue("$error", (object?)error ?? DBNull.Value);
        cmd.Parameters.AddWithValue("$id", clientMutationId);
        cmd.ExecuteNonQuery();
    }

    public IReadOnlyList<QueuedMutation> GetFailedMutations()
    {
        using var cmd = _connection.CreateCommand();
        cmd.CommandText = """
            SELECT client_mutation_id, path, args_json, COALESCE(error, '')
            FROM sync_queue
            WHERE status = 'failed'
            ORDER BY id DESC
            LIMIT 100
            """;
        var list = new List<QueuedMutation>();
        using var reader = cmd.ExecuteReader();
        while (reader.Read())
        {
            list.Add(new QueuedMutation(
                reader.GetString(0),
                reader.GetString(1),
                reader.GetString(2),
                reader.GetString(3)));
        }
        return list;
    }

    public void SetMeta(string key, string value)
    {
        using var cmd = _connection.CreateCommand();
        cmd.CommandText = """
            INSERT INTO sync_meta(key, value) VALUES($k, $v)
            ON CONFLICT(key) DO UPDATE SET value = excluded.value
            """;
        cmd.Parameters.AddWithValue("$k", key);
        cmd.Parameters.AddWithValue("$v", value);
        cmd.ExecuteNonQuery();
    }

    public string? GetMeta(string key)
    {
        using var cmd = _connection.CreateCommand();
        cmd.CommandText = "SELECT value FROM sync_meta WHERE key = $k";
        cmd.Parameters.AddWithValue("$k", key);
        return cmd.ExecuteScalar() as string;
    }

    public void SetCache(string key, string json)
    {
        using var cmd = _connection.CreateCommand();
        cmd.CommandText = """
            INSERT INTO cache_blob(key, json, updated_at) VALUES($k, $j, $t)
            ON CONFLICT(key) DO UPDATE SET json = excluded.json, updated_at = excluded.updated_at
            """;
        cmd.Parameters.AddWithValue("$k", key);
        cmd.Parameters.AddWithValue("$j", json);
        cmd.Parameters.AddWithValue("$t", DateTimeOffset.UtcNow.ToString("O"));
        cmd.ExecuteNonQuery();
    }

    public string? GetCache(string key)
    {
        using var cmd = _connection.CreateCommand();
        cmd.CommandText = "SELECT json FROM cache_blob WHERE key = $k";
        cmd.Parameters.AddWithValue("$k", key);
        return cmd.ExecuteScalar() as string;
    }

    public void Dispose()
    {
        _connection.Dispose();
        SqliteConnection.ClearAllPools();
    }
}

public sealed record QueuedMutation(
    string ClientMutationId,
    string Path,
    string ArgsJson,
    string CreatedOrError);
