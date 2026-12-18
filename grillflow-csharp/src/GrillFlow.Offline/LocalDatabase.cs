using Microsoft.Data.Sqlite;

namespace GrillFlow.Offline;

/// <summary>
/// SQLite local. Uma única conexão é compartilhada entre UI, timers e sync;
/// <see cref="SqliteConnection"/> não é thread-safe, então todo acesso passa por <c>_lock</c>.
/// </summary>
public sealed class LocalDatabase : IDisposable
{
    private readonly string _connectionString;
    private readonly SqliteConnection _connection;
    private readonly object _lock = new();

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

    private void EnsureSchema()
    {
        lock (_lock)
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

            // Migração aditiva: contador de tentativas (bancos antigos não têm a coluna).
            using var check = _connection.CreateCommand();
            check.CommandText = "SELECT COUNT(*) FROM pragma_table_info('sync_queue') WHERE name = 'attempts'";
            if (Convert.ToInt32(check.ExecuteScalar()) == 0)
            {
                using var alter = _connection.CreateCommand();
                alter.CommandText = "ALTER TABLE sync_queue ADD COLUMN attempts INTEGER NOT NULL DEFAULT 0";
                alter.ExecuteNonQuery();
            }
        }
    }

    public void EnqueueMutation(string path, string argsJson, string? clientMutationId = null)
    {
        // UUID com hífens — coluna grill_sync_log.client_mutation_id é UUID no Postgres
        var id = clientMutationId ?? Guid.NewGuid().ToString();
        lock (_lock)
        {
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
    }

    public int CountPending() => CountByStatus("pending");

    public int CountFailed() => CountByStatus("failed");

    private int CountByStatus(string status)
    {
        lock (_lock)
        {
            using var cmd = _connection.CreateCommand();
            cmd.CommandText = "SELECT COUNT(*) FROM sync_queue WHERE status = $s";
            cmd.Parameters.AddWithValue("$s", status);
            return Convert.ToInt32(cmd.ExecuteScalar());
        }
    }

    public IReadOnlyList<QueuedMutation> GetPendingMutations(int limit = 50)
    {
        lock (_lock)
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
            return ReadMutations(cmd);
        }
    }

    public void MarkMutation(string clientMutationId, string status, string? error = null)
    {
        lock (_lock)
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
    }

    /// <summary>
    /// Soma uma tentativa falha e devolve o total. A mutação continua <c>pending</c>;
    /// quem chama decide quando desistir (ver <see cref="SyncEngine"/>).
    /// </summary>
    public int RegisterFailedAttempt(string clientMutationId, string error)
    {
        lock (_lock)
        {
            using var cmd = _connection.CreateCommand();
            cmd.CommandText = """
                UPDATE sync_queue
                SET attempts = attempts + 1, error = $error
                WHERE client_mutation_id = $id;
                SELECT attempts FROM sync_queue WHERE client_mutation_id = $id;
                """;
            cmd.Parameters.AddWithValue("$error", error);
            cmd.Parameters.AddWithValue("$id", clientMutationId);
            return Convert.ToInt32(cmd.ExecuteScalar());
        }
    }

    /// <summary>Recoloca uma mutação com falha de volta na fila, zerando tentativas.</summary>
    public void RequeueMutation(string clientMutationId)
    {
        lock (_lock)
        {
            using var cmd = _connection.CreateCommand();
            cmd.CommandText = """
                UPDATE sync_queue SET status = 'pending', error = NULL, attempts = 0
                WHERE client_mutation_id = $id
                """;
            cmd.Parameters.AddWithValue("$id", clientMutationId);
            cmd.ExecuteNonQuery();
        }
    }

    public IReadOnlyList<QueuedMutation> GetFailedMutations()
    {
        lock (_lock)
        {
            using var cmd = _connection.CreateCommand();
            cmd.CommandText = """
                SELECT client_mutation_id, path, args_json, COALESCE(error, '')
                FROM sync_queue
                WHERE status = 'failed'
                ORDER BY id DESC
                LIMIT 100
                """;
            return ReadMutations(cmd);
        }
    }

    private static List<QueuedMutation> ReadMutations(SqliteCommand cmd)
    {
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
        lock (_lock)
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
    }

    public string? GetMeta(string key)
    {
        lock (_lock)
        {
            using var cmd = _connection.CreateCommand();
            cmd.CommandText = "SELECT value FROM sync_meta WHERE key = $k";
            cmd.Parameters.AddWithValue("$k", key);
            return cmd.ExecuteScalar() as string;
        }
    }

    public void SetCache(string key, string json)
    {
        lock (_lock)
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
    }

    public string? GetCache(string key)
    {
        lock (_lock)
        {
            using var cmd = _connection.CreateCommand();
            cmd.CommandText = "SELECT json FROM cache_blob WHERE key = $k";
            cmd.Parameters.AddWithValue("$k", key);
            return cmd.ExecuteScalar() as string;
        }
    }

    public void Dispose()
    {
        lock (_lock)
        {
            _connection.Dispose();
            SqliteConnection.ClearAllPools();
        }
    }
}

public sealed record QueuedMutation(
    string ClientMutationId,
    string Path,
    string ArgsJson,
    string CreatedOrError);
