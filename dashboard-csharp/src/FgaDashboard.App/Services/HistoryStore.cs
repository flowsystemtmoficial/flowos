using System.IO;
using System.Text.Json;
using FgaDashboard.App.Models;

namespace FgaDashboard.App.Services;

/// <summary>
/// Histórico dos últimos comandos, persistido em disco — porta dashboard/server.js:248-281
/// (history.json), trocando a pasta do dashboard por %AppData%\FgaDashboard.
/// </summary>
public sealed class HistoryStore
{
    private const int MaxEntries = 80;
    private readonly string _filePath;
    private readonly string _logsDirectory;
    private readonly List<HistoryEntry> _entries = [];
    private readonly object _lock = new();
    private readonly Dictionary<string, StreamWriter> _openLogs = [];
    private static readonly JsonSerializerOptions JsonOptions = new() { WriteIndented = true };

    public event Action? Changed;

    public HistoryStore() : this(Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "FgaDashboard")) { }

    public HistoryStore(string directory)
    {
        Directory.CreateDirectory(directory);
        _filePath = Path.Combine(directory, "history.json");
        _logsDirectory = Path.Combine(directory, "logs");
        Load();
        PruneOrphanLogs();
    }

    private string LogPath(string id)
    {
        if (!System.Text.RegularExpressions.Regex.IsMatch(id, "^[a-zA-Z0-9_-]+$"))
            throw new ArgumentException("Identificador de execução inválido.");
        return Path.Combine(_logsDirectory, id + ".log");
    }

    /// <summary>Escreve no log do job reaproveitando o arquivo aberto (evita reabrir a cada chunk de saída).</summary>
    public bool AppendLog(string id, string chunk)
    {
        try
        {
            lock (_lock)
            {
                if (!_openLogs.TryGetValue(id, out var writer))
                {
                    var path = LogPath(id);
                    Directory.CreateDirectory(_logsDirectory);
                    var stream = new FileStream(path, FileMode.Append, FileAccess.Write, FileShare.ReadWrite | FileShare.Delete);
                    writer = new StreamWriter(stream, new System.Text.UTF8Encoding(false)) { AutoFlush = true };
                    _openLogs[id] = writer;
                }
                writer.Write(chunk);
            }
            return true;
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException)
        {
            CloseLog(id);
            return false;
        }
    }

    /// <summary>Fecha o arquivo de log de um job que terminou.</summary>
    public void CloseLog(string id)
    {
        lock (_lock)
        {
            if (!_openLogs.Remove(id, out var writer)) return;
            try { writer.Dispose(); } catch (IOException) { }
        }
    }

    public string ReadLog(string id)
    {
        try
        {
            lock (_lock)
            {
                var file = LogPath(id);
                if (!File.Exists(file)) return "";
                using var stream = new FileStream(file, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete);
                using var reader = new StreamReader(stream, System.Text.Encoding.UTF8);
                return reader.ReadToEnd();
            }
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException) { return ""; }
    }

    private void DeleteLog(string id)
    {
        CloseLog(id);
        try { File.Delete(LogPath(id)); }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException or ArgumentException) { }
    }

    /// <summary>Remove .log que não pertencem mais a nenhuma entrada do histórico (o histórico guarda só as últimas 80).</summary>
    private void PruneOrphanLogs()
    {
        try
        {
            if (!Directory.Exists(_logsDirectory)) return;
            HashSet<string> keep;
            lock (_lock) keep = _entries.Select(e => e.Id).ToHashSet();
            foreach (var file in Directory.EnumerateFiles(_logsDirectory, "*.log"))
            {
                if (!keep.Contains(Path.GetFileNameWithoutExtension(file)))
                {
                    try { File.Delete(file); } catch (Exception ex) when (ex is IOException or UnauthorizedAccessException) { }
                }
            }
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException) { }
    }

    public IReadOnlyList<HistoryEntry> Entries
    {
        get { lock (_lock) return _entries.ToList(); }
    }

    private void Load()
    {
        try
        {
            if (!File.Exists(_filePath)) return;
            var json = File.ReadAllText(_filePath);
            var data = JsonSerializer.Deserialize<List<HistoryEntry>>(json);
            if (data is not null)
            {
                // Nenhum job "Running" sobrevive a um restart do app (sem resume — ver plano);
                // reconcilia igual ao resumeOnBoot() de dashboard/server.js:602-623.
                foreach (var entry in data.Where(e => e.Status == JobStatus.Running))
                {
                    entry.Status = JobStatus.Interrupted;
                    entry.FinishedAt ??= DateTimeOffset.Now;
                }
                lock (_lock)
                {
                    _entries.Clear();
                    _entries.AddRange(data);
                }
            }
        }
        catch
        {
            // histórico corrompido não deve impedir o app de abrir
        }
    }

    private void Save()
    {
        try
        {
            List<HistoryEntry> snapshot;
            lock (_lock) snapshot = _entries.ToList();
            File.WriteAllText(_filePath, JsonSerializer.Serialize(snapshot, JsonOptions));
        }
        catch
        {
            // melhor esforço
        }
    }

    public void Push(HistoryEntry entry)
    {
        List<HistoryEntry> dropped = [];
        lock (_lock)
        {
            _entries.Insert(0, entry);
            if (_entries.Count > MaxEntries)
            {
                dropped = _entries.GetRange(MaxEntries, _entries.Count - MaxEntries);
                _entries.RemoveRange(MaxEntries, _entries.Count - MaxEntries);
            }
        }
        foreach (var old in dropped) DeleteLog(old.Id);
        Save();
        Changed?.Invoke();
    }

    public void Update(string id, Action<HistoryEntry> patch)
    {
        lock (_lock)
        {
            var entry = _entries.FirstOrDefault(e => e.Id == id);
            if (entry is null) return;
            patch(entry);
        }
        Save();
        Changed?.Invoke();
    }

    public void Clear()
    {
        List<string> ids;
        lock (_lock)
        {
            ids = _entries.Select(e => e.Id).ToList();
            _entries.Clear();
        }
        foreach (var id in ids) DeleteLog(id);
        Save();
        Changed?.Invoke();
    }
}
