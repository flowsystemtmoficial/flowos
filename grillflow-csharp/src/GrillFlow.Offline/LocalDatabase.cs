using GrillFlow.Core.Logging;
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

        var connection = TryOpenHealthy();
        if (connection == null)
        {
            QuarantinedPath = Quarantine(fullPath);
            connection = new SqliteConnection(_connectionString);
            connection.Open();
        }
        _connection = connection;
        EnsureSchema();
    }

    /// <summary>
    /// Preenchido quando o banco estava corrompido na abertura: o arquivo antigo foi renomeado
    /// (nunca apagado) para este caminho e um banco vazio foi criado no lugar.
    /// </summary>
    public string? QuarantinedPath { get; }

    /// <summary>null = arquivo corrompido. Outros erros (disco, arquivo em uso) propagam.</summary>
    private SqliteConnection? TryOpenHealthy()
    {
        const int SqliteCorrupt = 11;
        const int SqliteNotADatabase = 26;

        var connection = new SqliteConnection(_connectionString);
        var healthy = false;
        try
        {
            connection.Open();
            using var cmd = connection.CreateCommand();
            cmd.CommandText = "PRAGMA quick_check";
            healthy = string.Equals(cmd.ExecuteScalar() as string, "ok", StringComparison.OrdinalIgnoreCase);
        }
        catch (SqliteException ex) when (ex.SqliteErrorCode is SqliteCorrupt or SqliteNotADatabase)
        {
            AppLog.Error("Database", "Banco local ilegível", ex);
        }
        finally
        {
            if (!healthy)
            {
                connection.Dispose();
                SqliteConnection.ClearAllPools();
            }
        }
        return healthy ? connection : null;
    }

    private static string Quarantine(string fullPath)
    {
        var target = $"{fullPath}.corrompido-{DateTime.Now:yyyyMMdd-HHmmss}";
        foreach (var suffix in new[] { "", "-journal", "-wal", "-shm" })
        {
            if (File.Exists(fullPath + suffix))
                File.Move(fullPath + suffix, target + suffix);
        }
        AppLog.Error("Database", $"Banco local corrompido; guardado em {target}");
        return target;
    }

    /// <summary>Cópia consistente do banco aberto (API de backup do SQLite) para um arquivo novo.</summary>
    public void SnapshotTo(string targetPath)
    {
        var options = new SqliteConnectionStringBuilder { DataSource = targetPath, Pooling = false };
        lock (_lock)
        {
            using var target = new SqliteConnection(options.ToString());
            target.Open();
            _connection.BackupDatabase(target);
        }
    }

    /// <summary>
    /// Recupera dados de uma cópia sem apagar nada do banco atual, numa única transação.
    /// Da fila entram só as mutações que não existem aqui; as que estavam pendentes entram como
    /// <c>failed</c> para revisão, então nada é enviado sozinho. Do cache entra só o que falta ou é
    /// mais novo. <c>sync_meta</c> não muda (o <c>device_id</c> continua sendo o deste computador).
    /// </summary>
    public MergeResult MergeFrom(string snapshotPath, string heldMessage)
    {
        const string Missing =
            "NOT EXISTS (SELECT 1 FROM main.sync_queue c WHERE c.client_mutation_id = b.client_mutation_id)";

        lock (_lock)
        {
            using (var attach = _connection.CreateCommand())
            {
                attach.CommandText = "ATTACH DATABASE $path AS bk";
                attach.Parameters.AddWithValue("$path", snapshotPath);
                attach.ExecuteNonQuery();
            }

            try
            {
                using var tx = _connection.BeginTransaction();

                SqliteCommand Command(string sql)
                {
                    var cmd = _connection.CreateCommand();
                    cmd.Transaction = tx;
                    cmd.CommandText = sql;
                    return cmd;
                }

                int held;
                using (var cmd = Command(
                    $"SELECT COUNT(*) FROM bk.sync_queue b WHERE b.status = 'pending' AND {Missing}"))
                {
                    held = Convert.ToInt32(cmd.ExecuteScalar());
                }

                string operatorColumn;
                using (var cmd = Command(
                    "SELECT COUNT(*) FROM pragma_table_info('sync_queue', 'bk') WHERE name = 'operator'"))
                {
                    operatorColumn = Convert.ToInt32(cmd.ExecuteScalar()) == 0 ? "NULL" : "b.operator";
                }

                int inserted;
                using (var cmd = Command($"""
                    INSERT INTO main.sync_queue
                        (client_mutation_id, path, args_json, created_at, status, error, attempts, operator)
                    SELECT b.client_mutation_id, b.path, b.args_json, b.created_at,
                           CASE WHEN b.status = 'pending' THEN 'failed' ELSE b.status END,
                           CASE WHEN b.status = 'pending' THEN $held ELSE b.error END,
                           CASE WHEN b.status = 'pending' THEN 0 ELSE b.attempts END,
                           {operatorColumn}
                    FROM bk.sync_queue b
                    WHERE {Missing}
                    ORDER BY b.id
                    """))
                {
                    cmd.Parameters.AddWithValue("$held", heldMessage);
                    inserted = cmd.ExecuteNonQuery();
                }

                int cache;
                using (var cmd = Command("""
                    INSERT INTO main.cache_blob (key, json, updated_at)
                    SELECT key, json, updated_at FROM bk.cache_blob WHERE true
                    ON CONFLICT(key) DO UPDATE SET json = excluded.json, updated_at = excluded.updated_at
                    WHERE excluded.updated_at > cache_blob.updated_at
                    """))
                {
                    cache = cmd.ExecuteNonQuery();
                }

                tx.Commit();
                return new MergeResult(held, inserted - held, cache);
            }
            finally
            {
                using var detach = _connection.CreateCommand();
                detach.CommandText = "DETACH DATABASE bk";
                detach.ExecuteNonQuery();
            }
        }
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

            // Migração aditiva: quem fez a operação.
            using var hasOperator = _connection.CreateCommand();
            hasOperator.CommandText = "SELECT COUNT(*) FROM pragma_table_info('sync_queue') WHERE name = 'operator'";
            if (Convert.ToInt32(hasOperator.ExecuteScalar()) == 0)
            {
                using var alter = _connection.CreateCommand();
                alter.CommandText = "ALTER TABLE sync_queue ADD COLUMN operator TEXT";
                alter.ExecuteNonQuery();
            }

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

    public void EnqueueMutation(
        string path, string argsJson, string? clientMutationId = null, string? operatorEmail = null)
    {
        // UUID com hífens — coluna grill_sync_log.client_mutation_id é UUID no Postgres
        var id = clientMutationId ?? Guid.NewGuid().ToString();
        lock (_lock)
        {
            using var cmd = _connection.CreateCommand();
            cmd.CommandText = """
                INSERT INTO sync_queue (client_mutation_id, path, args_json, created_at, status, operator)
                VALUES ($id, $path, $args, $created, 'pending', $operator)
                """;
            cmd.Parameters.AddWithValue("$id", id);
            cmd.Parameters.AddWithValue("$path", path);
            cmd.Parameters.AddWithValue("$args", argsJson);
            cmd.Parameters.AddWithValue("$created", DateTimeOffset.UtcNow.ToString("O"));
            cmd.Parameters.AddWithValue("$operator", (object?)operatorEmail ?? DBNull.Value);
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
                SELECT client_mutation_id, path, args_json, created_at, operator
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

    /// <summary>Desiste de uma mutação com falha: sai da lista, mas continua gravada.</summary>
    public void DiscardMutation(string clientMutationId)
    {
        lock (_lock)
        {
            using var cmd = _connection.CreateCommand();
            cmd.CommandText = """
                UPDATE sync_queue SET status = 'discarded'
                WHERE client_mutation_id = $id AND status = 'failed'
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
                reader.GetString(3),
                reader.FieldCount > 4 && !reader.IsDBNull(4) ? reader.GetString(4) : null));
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

/// <summary>Resultado de <see cref="LocalDatabase.MergeFrom"/>.</summary>
public sealed record MergeResult(int HeldForReview, int HistoryImported, int CacheEntries);

public sealed record QueuedMutation(
    string ClientMutationId,
    string Path,
    string ArgsJson,
    string CreatedOrError,
    string? Operator = null);
