using System.Collections.ObjectModel;
using System.Windows;
using System.Windows.Threading;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using FgaDashboard.App.Models;
using FgaDashboard.App.Services;

namespace FgaDashboard.App.ViewModels;

public sealed partial class RunningItemVm : ObservableObject
{
    public required JobRecord Job { get; init; }
    public string Title => Job.Label;
    public string ModuleKey => Job.ModuleKey;
    [ObservableProperty] private string _elapsed = "";
    [ObservableProperty] private bool _canHot;
    [ObservableProperty] private bool _canRestart;

    public void Tick()
    {
        Elapsed = HotOpTracker.FormatDuration(DateTimeOffset.Now - Job.StartedAt);
        CanHot = Job.Status == JobStatus.Running && Job.CanSendStdin;
        CanRestart = CanHot || ProcessJobRunner.CanRestartProcess(Job);
    }
}

/// <summary>Barra lateral fixa: tudo que está em execução agora, com console, hot reload e parar.</summary>
public sealed partial class RunningSidebarViewModel : ObservableObject, IDisposable
{
    private readonly ProcessJobRunner _jobs;
    private readonly IUiDialogService _dialogs;
    private readonly Action<string> _openModule;
    private readonly DispatcherTimer _timer = new() { Interval = TimeSpan.FromSeconds(1) };
    private readonly Action<JobRecord> _changed;

    public ObservableCollection<RunningItemVm> Items { get; } = [];
    public bool IsEmpty => Items.Count == 0;
    public string Header => $"Em execução ({Items.Count})";

    public RunningSidebarViewModel(ProcessJobRunner jobs, IUiDialogService dialogs, Action<string> openModule)
    {
        _jobs = jobs;
        _dialogs = dialogs;
        _openModule = openModule;
        _changed = _ => RunOnUi(Reload);
        _jobs.JobStarted += _changed;
        _jobs.JobExited += _changed;
        _jobs.JobUpdated += _changed;
        _timer.Tick += (_, _) => { foreach (var i in Items) i.Tick(); };
        _timer.Start();
        Reload();
    }

    private static void RunOnUi(Action action)
    {
        var d = Application.Current?.Dispatcher;
        if (d is null || d.CheckAccess()) action();
        else d.BeginInvoke(action);
    }

    private void Reload()
    {
        var running = _jobs.RunningJobs.OrderBy(j => j.StartedAt).ToList();
        for (var i = Items.Count - 1; i >= 0; i--)
            if (!running.Any(j => j.Id == Items[i].Job.Id)) Items.RemoveAt(i);
        foreach (var job in running)
            if (!Items.Any(i => i.Job.Id == job.Id)) Items.Add(new RunningItemVm { Job = job });
        foreach (var item in Items) item.Tick();
        OnPropertyChanged(nameof(IsEmpty));
        OnPropertyChanged(nameof(Header));
    }

    [RelayCommand] private void ShowConsole(RunningItemVm item) => _dialogs.ShowConsole(item.Job.Id);
    [RelayCommand] private void OpenProduct(RunningItemVm item) => _openModule(item.ModuleKey);
    [RelayCommand] private void Stop(RunningItemVm item) => _jobs.Kill(item.Job.Id);
    [RelayCommand] private async Task Reload_(RunningItemVm item) => await _jobs.SendStdinAsync(item.Job.Id, "r");

    [RelayCommand]
    private async Task Restart(RunningItemVm item)
    {
        if (!ProcessJobRunner.CanRestartProcess(item.Job))
        {
            await _jobs.SendStdinAsync(item.Job.Id, "R");
            return;
        }

        try
        {
            if (await _jobs.RestartProcessAsync(item.Job.Id) is { } job && _dialogs.AutoOpenConsole)
                _dialogs.ShowConsole(job.Id);
        }
        catch (Exception ex)
        {
            _dialogs.Alert($"Erro ao reiniciar: {ex.Message}");
        }
    }

    public void Dispose()
    {
        _timer.Stop();
        _jobs.JobStarted -= _changed;
        _jobs.JobExited -= _changed;
        _jobs.JobUpdated -= _changed;
    }
}
