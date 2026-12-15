using System.Text.Json;
using FgaDashboard.App.Services;
using Xunit;

namespace FgaDashboard.Tests;

public class FlutterSupportTests
{
    [Fact]
    public void HotOpTracker_TracksRestartReloadAndTimeout()
    {
        var now = TimeSpan.Zero;
        var tracker = new HotOpTracker(() => now);
        Assert.True(tracker.Feed("Flutter run key commands.") == HotOpResult.None, "Unrelated lines are ignored");
        Assert.True(tracker.Feed("Performing hot restart...") == HotOpResult.Started, "Restart start must be detected");
        Assert.True(tracker.InProgress && tracker.Operation == "Restart", "Restart must be in progress");
        now = TimeSpan.FromSeconds(4);
        Assert.True(tracker.Elapsed == TimeSpan.FromSeconds(4), "Elapsed follows the clock");
        Assert.True(tracker.Feed("Restarted application in 3.987ms.") == HotOpResult.Succeeded, "Restart end must be detected");
        Assert.True(tracker.LastDuration == TimeSpan.FromSeconds(4) && !tracker.InProgress, "Duration measured and op closed");

        // --- reload com sucesso
        Assert.True(tracker.Feed("Performing hot reload...") == HotOpResult.Started, "Reload start must be detected");
        Assert.True(tracker.Feed("Reloaded 3 libraries in 320ms (compile: 100 ms).") == HotOpResult.Succeeded, "Reload end must be detected");

        // --- timeout do restart (log real do ImobGrowth)
        now = TimeSpan.Zero;
        tracker.Feed("Performing hot restart...");
        now = TimeSpan.FromSeconds(15);
        var failed = tracker.Feed("Hot restart failed: TimeoutException after 0:00:15.000000: Hot restart timed out - received 0/1 responses");
        Assert.True(failed == HotOpResult.Failed && tracker.TimedOut, "Timeout failure must be flagged as timed out");
        Assert.True(tracker.Feed("Performing hot restart...") == HotOpResult.Started && !tracker.TimedOut, "New operation clears the timeout flag");
        tracker.Feed("Hot restart failed: Some compile error");
        Assert.True(!tracker.TimedOut, "Non-timeout failure must not be flagged as timeout");
        tracker.Reset();
        Assert.True(!tracker.InProgress && !tracker.TimedOut, "Reset clears state");

        var shortText = HotOpTracker.FormatDuration(TimeSpan.FromSeconds(3.25)).Replace(",", ".");
        Assert.True(shortText is "3.2s" or "3.3s", "Short duration has one decimal");
        Assert.True(HotOpTracker.FormatDuration(TimeSpan.FromSeconds(45)) == "45s", "Seconds format");
        Assert.True(HotOpTracker.FormatDuration(TimeSpan.FromSeconds(335)) == "5min 35s", "Minutes format");
    }

    [Fact]
    public void RunPolicy_RelaunchesOnlyOnTimeout()
    {
        Assert.True(FlutterRunPolicy.ShouldRelaunch(1, true, 1, 4, false), "Timeout failure must relaunch");
        Assert.True(!FlutterRunPolicy.ShouldRelaunch(0, true, 1, 4, false), "Success must not relaunch");
        Assert.True(!FlutterRunPolicy.ShouldRelaunch(1, false, 1, 4, false), "Unrelated failure must not relaunch");
        Assert.True(!FlutterRunPolicy.ShouldRelaunch(1, true, 4, 4, false), "Attempts must be capped");
        Assert.True(!FlutterRunPolicy.ShouldRelaunch(1, true, 1, 4, true), "User stop must not relaunch");
    }

    [Fact]
    public void PortInspector_ParsesNetstatAndProtectsOtherProcesses()
    {
        const string netstat = """
              Proto  Endereço local        Endereço externo       Estado          PID
              TCP    0.0.0.0:135            0.0.0.0:0              LISTENING       1100
              TCP    127.0.0.1:5058         0.0.0.0:0              LISTENING       4242
              TCP    [::]:5058              [::]:0                 LISTENING       4242
              TCP    127.0.0.1:5058         127.0.0.1:60000        ESTABLISHED     4242
            """;
        var parsed = PortInspector.ParseNetstat(netstat);
        Assert.True(parsed.Contains((5058, 4242)) && parsed.Contains((135, 1100)), "Listening ports must be parsed");
        Assert.True(parsed.Count(p => p.Port == 5058) == 1, "Duplicates and non-listening rows are removed");
        Assert.True(PortInspector.IsOrphanCandidate("dart") && PortInspector.IsOrphanCandidate("dart.exe") && PortInspector.IsOrphanCandidate("DartAotRuntime"), "Dart servers are orphan candidates");
        Assert.True(!PortInspector.IsOrphanCandidate("chrome") && !PortInspector.IsOrphanCandidate(null), "Other programs must never be killed");
    }

    [Fact]
    public void SettingsStore_PersistsLastDevicePerProduct()
    {
        var dir = Path.Combine(Path.GetTempPath(), "flowos-settings-" + Guid.NewGuid().ToString("N"));
        try
        {
            var store = new SettingsStore(dir);
            Assert.True(store.GetLastDevice("imobgrowth", "run") is null, "No preference at first");
            store.SetLastDevice("imobgrowth", "run", "webserver");
            store.SetLastDevice("fitflow", "run", "mobile");
            var reloaded = new SettingsStore(dir);
            Assert.True(reloaded.GetLastDevice("imobgrowth", "run") == "webserver", "Preference persists across restarts");
            Assert.True(reloaded.GetLastDevice("fitflow", "run") == "mobile", "Preferences are per product");
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void FitflowBackend_ParsesWhiteLabelContract()
    {
        using (var doc = JsonDocument.Parse("{\"organizations\":[{\"slug\":\"Assis-Almeida\",\"name\":\"Assis\"},{\"slug\":\"x y\",\"name\":\"Invalido\"}]}"))
        {
            var clients = FitflowBackend.ParseClients(doc.RootElement);
            Assert.True(clients.Length == 1 && clients[0].Slug == "assis-almeida", "Org list is normalized and invalid slugs dropped");
        }
        using (var doc = JsonDocument.Parse("{\"app_name\":\"Assis App\",\"primary_color\":\"0EA5E9\",\"secondary_color\":\"0B0C10\",\"logo_url\":\"https://x/l.png\",\"login_video_url\":\"https://x/v.mp4\",\"theme_mode\":\"light\"}"))
        {
            var imob = FitflowBackend.ParseDefines("imobgrowth", "assis", "https://api", doc.RootElement);
            Assert.True(imob["ORG_SLUG"] == "assis" && imob["APP_NAME"] == "Assis App" && imob["THEME_MODE"] == "light"
                  && imob["LOGIN_VIDEO_URL"] == "https://x/v.mp4" && imob["SECONDARY_COLOR"] == "0B0C10", "ImobGrowth defines carry full brand");
            var fit = FitflowBackend.ParseDefines("fitflow", "ct", "https://api", doc.RootElement);
            Assert.True(!fit.ContainsKey("THEME_MODE") && !fit.ContainsKey("LOGIN_VIDEO_URL"), "FitFlow defines stay unchanged");
        }
        Assert.True(FitflowBackend.AsksClient("imobgrowth", "apk") && FitflowBackend.AsksClient("fitflow", "run")
              && !FitflowBackend.AsksClient("fitflow", "apk") && !FitflowBackend.AsksClient("barber", "run"), "Client prompt only for white-label actions");
    }
}
