using System.Text.Json;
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

// --- timeout do restart (log real do ImobGrowth)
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
    Check(store.GetLastDevice("imobgrowth", "run") is null, "No preference at first");
    store.SetLastDevice("imobgrowth", "run", "webserver");
    store.SetLastDevice("fitflow", "run", "mobile");
    var reloaded = new SettingsStore(dir);
    Check(reloaded.GetLastDevice("imobgrowth", "run") == "webserver", "Preference persists across restarts");
    Check(reloaded.GetLastDevice("fitflow", "run") == "mobile", "Preferences are per product");
}
finally { Directory.Delete(dir, true); }

// --- White-label: ImobGrowth usa o mesmo contrato do FitFlow, com marca completa
using (var doc = JsonDocument.Parse("{\"organizations\":[{\"slug\":\"Assis-Almeida\",\"name\":\"Assis\"},{\"slug\":\"x y\",\"name\":\"Invalido\"}]}"))
{
    var clients = FitflowBackend.ParseClients(doc.RootElement);
    Check(clients.Length == 1 && clients[0].Slug == "assis-almeida", "Org list is normalized and invalid slugs dropped");
}
using (var doc = JsonDocument.Parse("{\"app_name\":\"Assis App\",\"primary_color\":\"0EA5E9\",\"secondary_color\":\"0B0C10\",\"logo_url\":\"https://x/l.png\",\"login_video_url\":\"https://x/v.mp4\",\"theme_mode\":\"light\"}"))
{
    var imob = FitflowBackend.ParseDefines("imobgrowth", "assis", "https://api", doc.RootElement);
    Check(imob["ORG_SLUG"] == "assis" && imob["APP_NAME"] == "Assis App" && imob["THEME_MODE"] == "light"
          && imob["LOGIN_VIDEO_URL"] == "https://x/v.mp4" && imob["SECONDARY_COLOR"] == "0B0C10", "ImobGrowth defines carry full brand");
    var fit = FitflowBackend.ParseDefines("fitflow", "ct", "https://api", doc.RootElement);
    Check(!fit.ContainsKey("THEME_MODE") && !fit.ContainsKey("LOGIN_VIDEO_URL"), "FitFlow defines stay unchanged");
}
Check(FitflowBackend.AsksClient("imobgrowth", "apk") && FitflowBackend.AsksClient("fitflow", "run")
      && !FitflowBackend.AsksClient("fitflow", "apk") && !FitflowBackend.AsksClient("barber", "run"), "Client prompt only for white-label actions");

Console.WriteLine("PASS: hot-op tracking, relaunch policy, netstat parsing, orphan safety, last-device settings, white-label defines.");

static void Check(bool condition, string message)
{
    if (!condition) throw new InvalidOperationException(message);
}
