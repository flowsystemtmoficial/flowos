using FgaDashboard.App.Models;
using FgaDashboard.App.Services;
using Microsoft.Extensions.Configuration;
using Xunit;

namespace FgaDashboard.Tests;

public class JobRunnerTests
{
    [Fact]
    public async Task Runner_HandlesStdinRestartReloadAndExit()
    {
        var directory = Path.Combine(Path.GetTempPath(), "flowos-restart-" + Guid.NewGuid().ToString("N"));
        Directory.CreateDirectory(directory);
        var paths = new AppPaths(new ConfigurationBuilder().AddInMemoryCollection(
            new Dictionary<string, string?> { ["Repo:RootOverride"] = directory }).Build());
        var runner = new ProcessJobRunner(paths, new HistoryStore(directory));
        var windowsDirectory = FlutterRunWorkspace.WindowsDirectory(paths.RootDir, "alinhamento");
        Assert.True(windowsDirectory == FlutterRunWorkspace.WindowsDirectory(paths.RootDir.ToLowerInvariant(), "alinhamento"),
            "Windows workspace must be stable across path casing");
        Assert.True(windowsDirectory != FlutterRunWorkspace.WindowsDirectory(paths.RootDir, "fitflow"),
            "Products must retain independent Windows workspaces");
        Assert.True(windowsDirectory != FlutterRunWorkspace.WindowsDirectory(Path.Combine(paths.RootDir, "other"), "alinhamento"),
            "Repositories must retain independent Windows workspaces");
        Assert.True(Path.Combine(windowsDirectory, "build", "windows", "x64", "plugins", "flutter_secure_storage_windows",
            "flutter_secure_storage_windows_plugin.dir", "Debug", "flutter_.9C4CEE4F.tlog",
            "flutter_secure_storage_windows_plugin.lastbuildstate").Length < 260,
            "Windows tracking files must fit the legacy MSBuild path limit");
        var started = new TaskCompletionSource(TaskCreationOptions.RunContinuationsAsynchronously);
        var exited = new TaskCompletionSource(TaskCreationOptions.RunContinuationsAsynchronously);
        var updates = 0;
        runner.JobUpdated += _ => Interlocked.Increment(ref updates);
        runner.JobExited += _ => exited.TrySetResult();
        JobContext? context = null;
        var script = Path.Combine(directory, "stdin.ps1");
        await File.WriteAllTextAsync(script, """
            Write-Output 'started'
            for ($i = 0; $i -lt 2; $i++) {
                $key = [Console]::In.Read()
                Write-Output "received:$key"
            }
            """);
        var job = runner.Start("test", "run", "Restart regression", [], null, true, async ctx =>
        {
            context = ctx;
            return await ctx.RunProcessAsync("powershell.exe", $"-NoProfile -ExecutionPolicy Bypass -File \"{script}\"", directory,
                markActive: true, onOutputLine: line =>
                {
                    if (line == "started") started.TrySetResult();
                });
        });
        await started.Task.WaitAsync(TimeSpan.FromSeconds(15));
        Assert.True(!job.CanSendStdin, "Startup must not enable commands before Flutter is ready");
        await runner.SendStdinAsync(job.Id, "r");
        context!.SetStdinReady(true);
        Assert.True(job.CanSendStdin, "Ready must enable commands");
        await runner.SendStdinAsync(job.Id, "R");
        Assert.True(!job.CanSendStdin, "Restart must block further commands until acknowledgement");
        await runner.SendStdinAsync(job.Id, "r");
        await WaitForOutput("received:82");
        Assert.True(!runner.GetBuffer(job.Id).Contains("received:114"), "Busy command must not reach stdin");
        context.SetStdinReady(true);
        await runner.SendStdinAsync(job.Id, "r");
        await exited.Task.WaitAsync(TimeSpan.FromSeconds(15));
        Assert.True(job.Status == JobStatus.Ok, "Process must finish successfully");
        Assert.True(runner.GetBuffer(job.Id).Contains("[tempo] powershell.exe"), "Completed processes must report their duration");
        Assert.True(!job.CanSendStdin, "Exited process must disable commands");
        Assert.True(runner.GetBuffer(job.Id).Contains("received:114"), "Reload must reach stdin after acknowledgement");
        Assert.True(updates >= 5, "Both views must receive readiness changes");
        Assert.True(!await context.SendStdinAsync("R"), "Sending to an exited process must report failure");
        async Task WaitForOutput(string expected)
        {
            using var timeout = new CancellationTokenSource(TimeSpan.FromSeconds(15));
            while (!runner.GetBuffer(job.Id).Contains(expected))
                await Task.Delay(20, timeout.Token);
        }
    }
}
