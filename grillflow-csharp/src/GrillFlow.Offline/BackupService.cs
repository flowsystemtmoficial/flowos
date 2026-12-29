using System.IO.Compression;
using System.Security.Cryptography;
using System.Text.Json;
using System.Text.RegularExpressions;
using GrillFlow.Core.Logging;
using Microsoft.Data.Sqlite;

namespace GrillFlow.Offline;

public enum BackupKind
{
    Automatic,
    Manual,
    BeforeRestore,
}

/// <param name="SettingsFiles">Nome no zip (ex.: <c>printer.json</c>) → caminho do arquivo neste computador.</param>
public sealed record BackupContext(
    string OrgSlug,
    string AppVersion,
    string DeviceId,
    IReadOnlyDictionary<string, string> SettingsFiles);

public sealed class BackupManifest
{
    public int FormatVersion { get; set; }
    public string OrgSlug { get; set; } = "";
    public string AppVersion { get; set; } = "";
    public string DeviceId { get; set; } = "";
    public DateTimeOffset CreatedAt { get; set; }
    public int Pending { get; set; }
    public int Failed { get; set; }
    public Dictionary<string, string> Sha256 { get; set; } = new();
}

public sealed record RestoreResult(MergeResult Data, string SafetyBackupPath, IReadOnlyList<string> Warnings);

/// <summary>Backup recusado; a mensagem é para o operador.</summary>
public sealed class BackupException(string message, Exception? inner = null) : Exception(message, inner);

/// <summary>
/// Backup do banco local e das preferências num .zip, e recuperação a partir dele.
/// A restauração nunca troca nem apaga o banco atual: ver <see cref="LocalDatabase.MergeFrom"/>.
/// </summary>
public sealed class BackupService(LocalDatabase db)
{
    public const int FormatVersion = 1;
    public const int KeepAutomatic = 14;
    public const int KeepBeforeRestore = 5;
    public const string HeldMessage = "Restaurado de backup — revise antes de reenviar";

    private const string ManifestEntry = "manifest.json";
    private const string DatabaseEntry = "grillflow.db";

    private static readonly JsonSerializerOptions Json = new() { WriteIndented = true };

    /// <summary>Gera o backup e devolve o caminho. O zip só ganha o nome final quando está completo.</summary>
    public string Create(string folder, BackupKind kind, BackupContext context)
    {
        if (string.IsNullOrWhiteSpace(context.OrgSlug))
            throw new BackupException("Não foi possível identificar a loja deste PDV; backup não gerado.");

        Directory.CreateDirectory(folder);
        var work = CreateWorkDirectory();
        string? temp = null;
        try
        {
            var files = new Dictionary<string, string>();
            var snapshot = Path.Combine(work, DatabaseEntry);
            db.SnapshotTo(snapshot);
            files[DatabaseEntry] = snapshot;

            foreach (var (name, source) in context.SettingsFiles)
            {
                if (!File.Exists(source)) continue;
                var copy = Path.Combine(work, name);
                File.Copy(source, copy);
                files[name] = copy;
            }

            var manifest = new BackupManifest
            {
                FormatVersion = FormatVersion,
                OrgSlug = context.OrgSlug,
                AppVersion = context.AppVersion,
                DeviceId = context.DeviceId,
                CreatedAt = DateTimeOffset.Now,
                Pending = CountByStatus(snapshot, "pending"),
                Failed = CountByStatus(snapshot, "failed"),
                Sha256 = files.ToDictionary(f => f.Key, f => Hash(f.Value)),
            };
            var manifestPath = Path.Combine(work, ManifestEntry);
            File.WriteAllText(manifestPath, JsonSerializer.Serialize(manifest, Json));

            var path = NextPath(folder, kind, context);
            temp = path + ".tmp";
            using (var zip = ZipFile.Open(temp, ZipArchiveMode.Create))
            {
                zip.CreateEntryFromFile(manifestPath, ManifestEntry);
                foreach (var (name, source) in files)
                    zip.CreateEntryFromFile(source, name);
            }
            File.Move(temp, path);

            Prune(folder, kind, context, path);
            return path;
        }
        finally
        {
            if (temp != null) TryDelete(temp);
            TryDeleteDirectory(work);
        }
    }

    /// <summary>Valida o backup inteiro sem mudar nada e devolve o manifesto.</summary>
    public BackupManifest Inspect(string zipPath, string expectedOrgSlug)
    {
        var work = CreateWorkDirectory();
        try
        {
            return Extract(zipPath, expectedOrgSlug, work);
        }
        finally
        {
            TryDeleteDirectory(work);
        }
    }

    /// <summary>
    /// Valida, gera um backup do estado atual e só então recupera os dados.
    /// Qualquer falha antes da gravação deixa tudo como estava.
    /// </summary>
    public RestoreResult Restore(string zipPath, string safetyFolder, BackupContext context)
    {
        var work = CreateWorkDirectory();
        try
        {
            var manifest = Extract(zipPath, context.OrgSlug, work);
            var safety = Create(safetyFolder, BackupKind.BeforeRestore, context);
            var data = db.MergeFrom(Path.Combine(work, DatabaseEntry), HeldMessage);

            var warnings = new List<string>();
            foreach (var (name, target) in context.SettingsFiles)
            {
                if (!manifest.Sha256.ContainsKey(name)) continue;
                try
                {
                    Directory.CreateDirectory(Path.GetDirectoryName(target)!);
                    File.Copy(Path.Combine(work, name), target + ".tmp", overwrite: true);
                    File.Move(target + ".tmp", target, overwrite: true);
                }
                catch (Exception ex) when (ex is IOException or UnauthorizedAccessException)
                {
                    // Os dados já foram recuperados: preferência que não gravou vira aviso, não erro.
                    AppLog.Warn("Backup", $"Não foi possível restaurar {name}", ex);
                    warnings.Add($"Não foi possível restaurar {name}: {ex.Message}");
                }
            }

            AppLog.Info("Backup",
                $"Restaurado {Path.GetFileName(zipPath)}: {data.HeldForReview} retida(s), " +
                $"{data.HistoryImported} do histórico, {data.CacheEntries} de cache");
            return new RestoreResult(data, safety, warnings);
        }
        finally
        {
            TryDeleteDirectory(work);
        }
    }

    /// <summary>Extrai só os arquivos conhecidos (nunca o caminho que vier no zip) e confere tudo.</summary>
    private static BackupManifest Extract(string zipPath, string expectedOrgSlug, string work)
    {
        try
        {
            using var zip = ZipFile.OpenRead(zipPath);
            var manifestEntry = zip.GetEntry(ManifestEntry)
                ?? throw new BackupException("Este arquivo não é um backup do GrillFlow.");

            BackupManifest? manifest;
            using (var stream = manifestEntry.Open())
                manifest = JsonSerializer.Deserialize<BackupManifest>(stream, Json);

            if (manifest?.Sha256 == null || !manifest.Sha256.ContainsKey(DatabaseEntry))
                throw new BackupException("Este arquivo não é um backup do GrillFlow.");
            if (manifest.FormatVersion > FormatVersion)
                throw new BackupException("Backup feito por uma versão mais nova do PDV. Atualize este computador.");
            if (string.IsNullOrWhiteSpace(expectedOrgSlug) ||
                !string.Equals(manifest.OrgSlug, expectedOrgSlug, StringComparison.OrdinalIgnoreCase))
                throw new BackupException(
                    $"Este backup é da loja \"{manifest.OrgSlug}\" e este PDV é da loja \"{expectedOrgSlug}\".");

            foreach (var name in new[] { DatabaseEntry, "printer.json", "ui.json" })
            {
                if (!manifest.Sha256.TryGetValue(name, out var expected)) continue;
                var entry = zip.GetEntry(name) ?? throw Damaged();
                var target = Path.Combine(work, name);
                entry.ExtractToFile(target);
                if (!string.Equals(Hash(target), expected, StringComparison.OrdinalIgnoreCase))
                    throw Damaged();
            }

            VerifyDatabase(Path.Combine(work, DatabaseEntry));
            return manifest;
        }
        catch (Exception ex) when (ex is InvalidDataException or JsonException or SqliteException)
        {
            throw Damaged(ex);
        }
    }

    private static void VerifyDatabase(string path)
    {
        using var connection = OpenReadOnly(path);
        using var check = connection.CreateCommand();
        check.CommandText = "PRAGMA integrity_check";
        if (!string.Equals(check.ExecuteScalar() as string, "ok", StringComparison.OrdinalIgnoreCase))
            throw Damaged();

        // Falha (SqliteException) se faltar tabela ou coluna que a restauração usa.
        using var schema = connection.CreateCommand();
        schema.CommandText = """
            SELECT id, client_mutation_id, path, args_json, created_at, status, error, attempts
            FROM sync_queue LIMIT 0;
            SELECT key, json, updated_at FROM cache_blob LIMIT 0;
            """;
        using var reader = schema.ExecuteReader();
        while (reader.NextResult()) { }
    }

    private static BackupException Damaged(Exception? inner = null) =>
        new("O arquivo de backup está danificado ou foi alterado. Nada foi restaurado.", inner);

    private static SqliteConnection OpenReadOnly(string path)
    {
        var options = new SqliteConnectionStringBuilder
        {
            DataSource = path,
            Mode = SqliteOpenMode.ReadOnly,
            Pooling = false,
        };
        var connection = new SqliteConnection(options.ToString());
        connection.Open();
        return connection;
    }

    private static int CountByStatus(string databasePath, string status)
    {
        using var connection = OpenReadOnly(databasePath);
        using var cmd = connection.CreateCommand();
        cmd.CommandText = "SELECT COUNT(*) FROM sync_queue WHERE status = $s";
        cmd.Parameters.AddWithValue("$s", status);
        return Convert.ToInt32(cmd.ExecuteScalar());
    }

    private static string KindTag(BackupKind kind) => kind switch
    {
        BackupKind.Automatic => "auto",
        BackupKind.Manual => "manual",
        _ => "antes-restauracao",
    };

    /// <summary>Loja + computador: dois PDVs na mesma pasta (nuvem) não apagam os backups um do outro.</summary>
    private static string Prefix(BackupKind kind, BackupContext context)
    {
        var slug = Regex.Replace(context.OrgSlug.ToLowerInvariant(), "[^a-z0-9-]", "");
        var device = Regex.Replace(context.DeviceId.ToLowerInvariant(), "[^a-z0-9]", "");
        if (device.Length > 8) device = device[..8];
        return $"grillflow-{slug}-{device}-{KindTag(kind)}-";
    }

    private static string NextPath(string folder, BackupKind kind, BackupContext context)
    {
        var name = Prefix(kind, context) + DateTime.Now.ToString("yyyyMMdd-HHmmss");
        var path = Path.Combine(folder, name + ".zip");
        for (var n = 2; File.Exists(path); n++)
            path = Path.Combine(folder, $"{name}-{n}.zip");
        return path;
    }

    /// <summary>Apaga os automáticos e os de antes de restauração mais antigos. Os manuais ficam.</summary>
    private static void Prune(string folder, BackupKind kind, BackupContext context, string justCreated)
    {
        if (kind == BackupKind.Manual) return;
        var keep = kind == BackupKind.Automatic ? KeepAutomatic : KeepBeforeRestore;
        var pattern = new Regex($"^{Regex.Escape(Prefix(kind, context))}\\d{{8}}-\\d{{6}}(-\\d+)?\\.zip$");

        var old = Directory.EnumerateFiles(folder)
            .Where(f => pattern.IsMatch(Path.GetFileName(f)) &&
                        Path.GetFileName(f) != Path.GetFileName(justCreated))
            .OrderByDescending(Path.GetFileNameWithoutExtension, StringComparer.Ordinal)
            .Skip(keep - 1)
            .ToList();
        foreach (var file in old)
            TryDelete(file);
    }

    private static string Hash(string path)
    {
        using var stream = File.OpenRead(path);
        return Convert.ToHexString(SHA256.HashData(stream));
    }

    private static string CreateWorkDirectory() =>
        Directory.CreateTempSubdirectory("grillflow-backup-").FullName;

    private static void TryDelete(string path)
    {
        try
        {
            if (File.Exists(path)) File.Delete(path);
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException)
        {
            AppLog.Warn("Backup", $"Não foi possível apagar {path}", ex);
        }
    }

    private static void TryDeleteDirectory(string path)
    {
        try
        {
            Directory.Delete(path, recursive: true);
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException)
        {
            AppLog.Warn("Backup", $"Não foi possível apagar a pasta temporária {path}", ex);
        }
    }
}
