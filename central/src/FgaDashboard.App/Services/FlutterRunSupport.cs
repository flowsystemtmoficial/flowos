using System.Diagnostics;
using System.Text.RegularExpressions;

namespace FgaDashboard.App.Services;

/// <summary>Resultado de uma operação hot reload/restart acompanhada pelo log do Flutter.</summary>
public enum HotOpResult { None, Started, Succeeded, Failed }

/// <summary>
/// Interpreta as linhas do <c>flutter run</c> para saber se um reload/restart começou, terminou ou
/// falhou, e quanto demorou. Lógica pura (relógio injetável) para ser testada sem subir o Flutter.
/// </summary>
public sealed class HotOpTracker(Func<TimeSpan>? clock = null)
{
    private static readonly Stopwatch Shared = Stopwatch.StartNew();
    private readonly Func<TimeSpan> _clock = clock ?? (() => Shared.Elapsed);
    private TimeSpan _startedAt;

    public bool InProgress { get; private set; }
    public string Operation { get; private set; } = "";
    public TimeSpan LastDuration { get; private set; }
    public bool TimedOut { get; private set; }

    public HotOpResult Feed(string line)
    {
        if (line.Contains("Performing hot restart", StringComparison.Ordinal))
            return Begin("Restart");
        if (line.Contains("Performing hot reload", StringComparison.Ordinal))
            return Begin("Reload");

        if (!InProgress) return HotOpResult.None;

        if (line.Contains("Restarted application in", StringComparison.Ordinal) ||
            line.Contains("Reloaded ", StringComparison.Ordinal) && line.Contains("librar", StringComparison.Ordinal))
            return End(HotOpResult.Succeeded);

        if (IsFailure(line))
        {
            TimedOut = line.Contains("timed out", StringComparison.OrdinalIgnoreCase) ||
                       line.Contains("TimeoutException", StringComparison.Ordinal);
            return End(HotOpResult.Failed);
        }
        return HotOpResult.None;
    }

    public static bool IsFailure(string line) =>
        (line.Contains("Hot restart failed", StringComparison.OrdinalIgnoreCase) ||
         line.Contains("Hot reload failed", StringComparison.OrdinalIgnoreCase) ||
         line.Contains("Hot reload rejected", StringComparison.OrdinalIgnoreCase)) ||
        (line.Contains("hotRestart", StringComparison.Ordinal) && line.Contains("failed", StringComparison.OrdinalIgnoreCase));

    public void Reset()
    {
        InProgress = false;
        TimedOut = false;
        Operation = "";
    }

    /// <summary>Tempo desde o início da operação em andamento (zero se nenhuma).</summary>
    public TimeSpan Elapsed => InProgress ? _clock() - _startedAt : TimeSpan.Zero;

    private HotOpResult Begin(string operation)
    {
        InProgress = true;
        Operation = operation;
        _startedAt = _clock();
        TimedOut = false;
        return HotOpResult.Started;
    }

    private HotOpResult End(HotOpResult result)
    {
        LastDuration = _clock() - _startedAt;
        InProgress = false;
        return result;
    }

    public static string FormatDuration(TimeSpan span) =>
        span.TotalSeconds < 10 ? $"{span.TotalSeconds:F1}s"
        : span.TotalMinutes < 1 ? $"{(int)span.TotalSeconds}s"
        : $"{(int)span.TotalMinutes}min {span.Seconds:D2}s";
}

/// <summary>Decide se o dashboard deve relançar o <c>flutter run</c> depois que ele terminou.</summary>
public static class FlutterRunPolicy
{
    public const int MaxWebserverAttempts = 4;

    public static bool ShouldRelaunch(int exitCode, bool restartTimedOut, int attempt, int maxAttempts, bool cancelled) =>
        exitCode != 0 && restartTimedOut && attempt < maxAttempts && !cancelled;
}

/// <summary>Um processo que escuta uma porta TCP.</summary>
public sealed record PortOwner(int Port, int Pid, string? ProcessName);

/// <summary>Descobre quem usa as portas do dashboard (netstat) e encerra servidores Dart órfãos.</summary>
public static class PortInspector
{
    private static readonly string[] OrphanNames = ["dart", "dartaotruntime", "flutter"];

    private static readonly Regex Listening = new(
        @"^\s*TCP\s+\S+:(?<port>\d+)\s+\S+\s+LISTENING\s+(?<pid>\d+)\s*$",
        RegexOptions.Multiline | RegexOptions.IgnoreCase | RegexOptions.Compiled);

    public static IReadOnlyList<(int Port, int Pid)> ParseNetstat(string output) =>
        Listening.Matches(output)
            .Select(m => (int.Parse(m.Groups["port"].Value), int.Parse(m.Groups["pid"].Value)))
            .Distinct()
            .ToList();

    public static bool IsOrphanCandidate(string? processName) =>
        processName is not null &&
        OrphanNames.Contains(processName.Replace(".exe", "", StringComparison.OrdinalIgnoreCase), StringComparer.OrdinalIgnoreCase);

    public static IReadOnlyList<PortOwner> FindOwners(IEnumerable<int> ports)
    {
        var wanted = ports.ToHashSet();
        string output;
        try
        {
            using var process = Process.Start(new ProcessStartInfo("netstat", "-ano -p tcp")
            {
                UseShellExecute = false, CreateNoWindow = true, RedirectStandardOutput = true,
            });
            if (process is null) return [];
            output = process.StandardOutput.ReadToEnd();
            process.WaitForExit(5000);
        }
        catch { return []; }

        return ParseNetstat(output)
            .Where(entry => wanted.Contains(entry.Port))
            .Select(entry => new PortOwner(entry.Port, entry.Pid, NameOf(entry.Pid)))
            .ToList();
    }

    public static string? NameOf(int pid)
    {
        try { return Process.GetProcessById(pid).ProcessName; }
        catch { return null; }
    }

    public static bool KillTree(int pid)
    {
        try
        {
            using var killer = Process.Start(new ProcessStartInfo("taskkill", $"/T /F /PID {pid}")
            {
                UseShellExecute = false, CreateNoWindow = true,
                RedirectStandardOutput = true, RedirectStandardError = true,
            });
            killer?.WaitForExit(4000);
            return killer?.ExitCode == 0;
        }
        catch { return false; }
    }

    /// <summary>
    /// Ao abrir o dashboard: servidores Dart que ficaram escutando nas portas do dashboard (de uma execução
    /// anterior que não fechou direito). Não mexe em nada se houver outra instância do dashboard aberta.
    /// </summary>
    public static IReadOnlyList<PortOwner> CleanOrphans(IEnumerable<int> dashboardPorts)
    {
        try
        {
            var self = Process.GetCurrentProcess();
            if (Process.GetProcessesByName(self.ProcessName).Count(p => p.Id != self.Id) > 0) return [];
        }
        catch { return []; }

        var killed = new List<PortOwner>();
        foreach (var owner in FindOwners(dashboardPorts))
            if (IsOrphanCandidate(owner.ProcessName) && KillTree(owner.Pid))
                killed.Add(owner);
        return killed;
    }
}

/// <summary>Preferências simples do dashboard (último dispositivo por produto), em %AppData%\FgaDashboard\settings.json.</summary>
public sealed class SettingsStore
{
    private readonly string _filePath;
    private readonly object _lock = new();
    private Dictionary<string, string> _lastDevice = [];

    public SettingsStore() : this(System.IO.Path.Combine(
        Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "FgaDashboard")) { }

    public SettingsStore(string directory)
    {
        System.IO.Directory.CreateDirectory(directory);
        _filePath = System.IO.Path.Combine(directory, "settings.json");
        try
        {
            if (System.IO.File.Exists(_filePath))
                _lastDevice = System.Text.Json.JsonSerializer.Deserialize<Dictionary<string, string>>(
                    System.IO.File.ReadAllText(_filePath)) ?? [];
        }
        catch { _lastDevice = []; }
    }

    private static string Key(string moduleKey, string actionKey) => $"{moduleKey}:{actionKey}";

    public string? GetLastDevice(string moduleKey, string actionKey)
    {
        lock (_lock) return _lastDevice.GetValueOrDefault(Key(moduleKey, actionKey));
    }

    private static string DefaultKey(string moduleKey, string actionKey) => "default:" + Key(moduleKey, actionKey);

    /// <summary>Dispositivo padrão fixado nas configurações (null = perguntar sempre).</summary>
    public string? GetDefaultDevice(string moduleKey, string actionKey)
    {
        lock (_lock) return _lastDevice.GetValueOrDefault(DefaultKey(moduleKey, actionKey));
    }

    /// <summary>Fixa (ou, com null, remove) o dispositivo padrão da ação.</summary>
    public void SetDefaultDevice(string moduleKey, string actionKey, string? device)
    {
        lock (_lock)
        {
            if (string.IsNullOrEmpty(device)) _lastDevice.Remove(DefaultKey(moduleKey, actionKey));
            else _lastDevice[DefaultKey(moduleKey, actionKey)] = device;
            Save();
        }
    }

    /// <summary>Cliente (slug) padrão ao rodar o produto; null = perguntar sempre.</summary>
    public string? GetDefaultClient(string moduleKey)
    {
        lock (_lock) return _lastDevice.GetValueOrDefault("defaultclient:" + moduleKey);
    }

    public void SetDefaultClient(string moduleKey, string? slug)
    {
        lock (_lock)
        {
            if (string.IsNullOrWhiteSpace(slug)) _lastDevice.Remove("defaultclient:" + moduleKey);
            else _lastDevice["defaultclient:" + moduleKey] = slug.Trim().ToLowerInvariant();
            Save();
        }
    }

    /// <summary>Abre a janela de console sozinha ao iniciar uma ação (padrão: não abre; o console fica na barra lateral).</summary>
    public bool AutoOpenConsole
    {
        get { lock (_lock) return _lastDevice.GetValueOrDefault("pref:autoOpenConsole") == "1"; }
        set { lock (_lock) { _lastDevice["pref:autoOpenConsole"] = value ? "1" : "0"; Save(); } }
    }

    private void Save()
    {
        try { System.IO.File.WriteAllText(_filePath, System.Text.Json.JsonSerializer.Serialize(_lastDevice)); }
        catch { /* melhor esforço */ }
    }

    public void SetLastDevice(string moduleKey, string actionKey, string device)
    {
        lock (_lock)
        {
            _lastDevice[Key(moduleKey, actionKey)] = device;
            Save();
        }
    }
}
