using System.Text.Json;

namespace GrillFlow.Core.Telemetry;

/// <summary>Um aviso ou erro do <c>AppLog</c> a enviar ao servidor (Triforce › Growth Restaurante PDV).</summary>
public sealed record TelemetryEntry(string Level, string Source, string Message, string? Stack, DateTimeOffset OccurredAt);

/// <summary>
/// Fila em arquivo (uma linha JSON por registro) dos erros ainda não enviados. Sobrevive a fechar o app,
/// a queda de rede e a travamento: o que não foi enviado sai na próxima abertura. Limitada a
/// <see cref="MaxEntries"/>; ao estourar, descarta os mais antigos. Tudo é best-effort e nunca lança.
/// </summary>
public sealed class TelemetrySpool
{
    public const int MaxEntries = 500;

    private readonly string _path;
    private readonly object _gate = new();

    public TelemetrySpool(string path) => _path = path;

    public static string DefaultPath => Path.Combine(
        Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
        "GrillFlow",
        "telemetry-pending.jsonl");

    public int Count
    {
        get
        {
            lock (_gate) return ReadAll().Count;
        }
    }

    public void Enqueue(TelemetryEntry entry)
    {
        try
        {
            lock (_gate)
            {
                Directory.CreateDirectory(Path.GetDirectoryName(_path)!);
                File.AppendAllText(_path, JsonSerializer.Serialize(entry) + Environment.NewLine);
                var all = ReadAll();
                if (all.Count > MaxEntries) Write(all.Skip(all.Count - MaxEntries));
            }
        }
        catch
        {
            // telemetria nunca pode derrubar o app
        }
    }

    /// <summary>Os registros mais antigos (até <paramref name="max"/>), sem removê-los.</summary>
    public IReadOnlyList<TelemetryEntry> Peek(int max)
    {
        try
        {
            lock (_gate) return ReadAll().Take(max).ToList();
        }
        catch
        {
            return Array.Empty<TelemetryEntry>();
        }
    }

    /// <summary>Remove os <paramref name="count"/> mais antigos (os que acabaram de ser enviados).</summary>
    public void Discard(int count)
    {
        try
        {
            lock (_gate) Write(ReadAll().Skip(count));
        }
        catch
        {
            // idem
        }
    }

    private List<TelemetryEntry> ReadAll()
    {
        var list = new List<TelemetryEntry>();
        if (!File.Exists(_path)) return list;
        foreach (var line in File.ReadAllLines(_path))
        {
            if (string.IsNullOrWhiteSpace(line)) continue;
            try
            {
                var e = JsonSerializer.Deserialize<TelemetryEntry>(line);
                if (e != null) list.Add(e);
            }
            catch (JsonException)
            {
                // linha cortada por queda de energia: ignora
            }
        }
        return list;
    }

    private void Write(IEnumerable<TelemetryEntry> entries)
    {
        var lines = entries.Select(e => JsonSerializer.Serialize(e)).ToArray();
        if (lines.Length == 0)
        {
            if (File.Exists(_path)) File.Delete(_path);
            return;
        }
        File.WriteAllLines(_path, lines);
    }
}
