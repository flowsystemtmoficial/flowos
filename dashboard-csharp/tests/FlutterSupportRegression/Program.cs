using FgaDashboard.App.Services;

// --- HotOpTracker: restart com sucesso mede a duração
var now = TimeSpan.Zero;
var tracker = new HotOpTracker(() => now);
Check(tracker.Feed("Flutter run key commands.") == HotOpResult.None, "Unrelated lines are ignored");
Check(tracker.Feed("Performing hot restart...") == HotOpResult.Started, "Restart start must be detected");
Check(tracker.InProgress && tracker.Operation == "Restart", "Restart must be in progress");
now = TimeSpan.FromSeconds(4);
Check(tracker.Elapsed == TimeSpan.FromSeconds(4), "Elapsed follows the clock");
Check(tracker.Feed("Restarted application in 3.987ms.") == HotOpResult.Succeeded, "Restart end must be detected");
Check(tracker.LastDuration == TimeSpan.FromSeconds(4) && !tracker.InProgress, "Duration measured and op closed");

// --- reload com sucesso
Check(tracker.Feed("Performing hot reload...") == HotOpResult.Started, "Reload start must be detected");
Check(tracker.Feed("Reloaded 3 libraries in 320ms (compile: 100 ms).") == HotOpResult.Succeeded, "Reload end must be detected");

// --- timeout do restart (log real do CorretorLink)
now = TimeSpan.Zero;
tracker.Feed("Performing hot restart...");
now = TimeSpan.FromSeconds(15);
var failed = tracker.Feed("Hot restart failed: TimeoutException after 0:00:15.000000: Hot restart timed out - received 0/1 responses");
Check(failed == HotOpResult.Failed && tracker.TimedOut, "Timeout failure must be flagged as timed out");
Check(tracker.Feed("Performing hot restart...") == HotOpResult.Started && !tracker.TimedOut, "New operation clears the timeout flag");
tracker.Feed("Hot restart failed: Some compile error");
Check(!tracker.TimedOut, "Non-timeout failure must not be flagged as timeout");
tracker.Reset();
Check(!tracker.InProgress && !tracker.TimedOut, "Reset clears state");

var shortText = HotOpTracker.FormatDuration(TimeSpan.FromSeconds(3.25)).Replace(",", ".");
Check(shortText is "3.2s" or "3.3s", "Short duration has one decimal");
Check(HotOpTracker.FormatDuration(TimeSpan.FromSeconds(45)) == "45s", "Seconds format");
Check(HotOpTracker.FormatDuration(TimeSpan.FromSeconds(335)) == "5min 35s", "Minutes format");

// --- política de relançamento
Check(FlutterRunPolicy.ShouldRelaunch(1, true, 1, 4, false), "Timeout failure must relaunch");
Check(!FlutterRunPolicy.ShouldRelaunch(0, true, 1, 4, false), "Success must not relaunch");
Check(!FlutterRunPolicy.ShouldRelaunch(1, false, 1, 4, false), "Unrelated failure must not relaunch");
Check(!FlutterRunPolicy.ShouldRelaunch(1, true, 4, 4, false), "Attempts must be capped");
Check(!FlutterRunPolicy.ShouldRelaunch(1, true, 1, 4, true), "User stop must not relaunch");

// --- netstat
const string netstat = """
      Proto  Endereço local        Endereço externo       Estado          PID
      TCP    0.0.0.0:135            0.0.0.0:0              LISTENING       1100
      TCP    127.0.0.1:5058         0.0.0.0:0              LISTENING       4242
      TCP    [::]:5058              [::]:0                 LISTENING       4242
      TCP    127.0.0.1:5058         127.0.0.1:60000        ESTABLISHED     4242
    """;
var parsed = PortInspector.ParseNetstat(netstat);
Check(parsed.Contains((5058, 4242)) && parsed.Contains((135, 1100)), "Listening ports must be parsed");
Check(parsed.Count(p => p.Port == 5058) == 1, "Duplicates and non-listening rows are removed");
Check(PortInspector.IsOrphanCandidate("dart") && PortInspector.IsOrphanCandidate("dart.exe") && PortInspector.IsOrphanCandidate("DartAotRuntime"), "Dart servers are orphan candidates");
Check(!PortInspector.IsOrphanCandidate("chrome") && !PortInspector.IsOrphanCandidate(null), "Other programs must never be killed");

// --- último dispositivo por produto
var dir = Path.Combine(Path.GetTempPath(), "flowos-settings-" + Guid.NewGuid().ToString("N"));
try
{
    var store = new SettingsStore(dir);
    Check(store.GetLastDevice("corretorlink", "run") is null, "No preference at first");
    store.SetLastDevice("corretorlink", "run", "webserver");
    store.SetLastDevice("fitflow", "run", "mobile");
    var reloaded = new SettingsStore(dir);
    Check(reloaded.GetLastDevice("corretorlink", "run") == "webserver", "Preference persists across restarts");
    Check(reloaded.GetLastDevice("fitflow", "run") == "mobile", "Preferences are per product");
}
finally { Directory.Delete(dir, true); }

Console.WriteLine("PASS: hot-op tracking, relaunch policy, netstat parsing, orphan safety, last-device settings.");

static void Check(bool condition, string message)
{
    if (!condition) throw new InvalidOperationException(message);
}
