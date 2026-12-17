using System.Collections.ObjectModel;
using System.Windows;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using FgaDashboard.App.Models;
using FgaDashboard.App.Services;

namespace FgaDashboard.App.ViewModels;

public sealed partial class ActionItemVm : ObservableObject
{
    public required ActionDef Action { get; init; }
    public required IRelayCommand<ActionDef> RunCommand { get; init; }
    public bool IsPhase2 => Action.Phase == 2;
    public bool IsPrimary => Action.Key is "run" or "dev";

    [ObservableProperty] private bool _isBlocked;
}

public sealed partial class HistoryItemVm : ObservableObject
{
    public required HistoryEntry Entry { get; init; }
    public required string Icon { get; init; }
    public required string ActionLabel { get; init; }
    public string ActionLabelComDevice => ActionLabel +
        (Entry.Slug is null ? "" : $" · {Entry.Slug}") +
        (Entry.Device is null ? "" : $" · {Entry.Device}");
    public bool CanRepeat => Entry.Status != JobStatus.Running;
    public bool IsRunning => Entry.Status == JobStatus.Running;

    /// <summary>Job vivo que aceita "r"/"R" pelo stdin (flutter run pronto e sem operação em andamento).</summary>
    [ObservableProperty] private bool _canHot;
    public string ExitCodeLabel => Entry.ExitCode is { } code ? $"Código de saída: {code}" : "";
    public string StatusLabel => Entry.Status switch
    {
        JobStatus.Running => "Rodando",
        JobStatus.Ok => "OK",
        JobStatus.Fail => "Falhou",
        JobStatus.Killed => "Parado",
        JobStatus.Interrupted => "Interrompido",
        _ => Entry.Status.ToString(),
    };

    /// <summary>Duração da execução (início → fim), vazia enquanto roda.</summary>
    public string DurationLabel => Entry.FinishedAt is { } end && Entry.Status != JobStatus.Running
        ? " · durou " + HotOpTracker.FormatDuration(end - Entry.StartedAt)
        : "";
    public string TimeAndDuration => TimeAgo + DurationLabel;

    public string TimeAgo
    {
        get
        {
            var s = (DateTimeOffset.Now - Entry.StartedAt).TotalSeconds;
            if (s < 5) return "agora";
            if (s < 60) return $"há {(int)s}s";
            var m = s / 60;
            if (m < 60) return $"há {(int)m}min";
            var h = m / 60;
            if (h < 24) return $"há {(int)h}h";
            return $"há {(int)(h / 24)}d";
        }
    }
}

public sealed partial class RunningBarVm : ObservableObject
{
    public required JobRecord Job { get; init; }
    public required string Label { get; init; }
    public required bool IsMine { get; init; }
    public required bool CanSendStdin { get; init; }
    public bool PodeRecarregar => IsMine && CanSendStdin;
}

/// <summary>Página do produto — porta renderProductPage em dashboard/public/index.html:722-756.</summary>
public sealed partial class ProductViewModel : ObservableObject, IDisposable
{
    private readonly ModuleDef _module;
    private readonly ProcessJobRunner _jobs;
    private readonly HistoryStore _history;
    private readonly ActionDispatcher _dispatcher;
    private readonly IUiDialogService _dialogs;
    private readonly Action _goHome;
    private readonly Action<JobRecord> _onJobStarted;
    private readonly Action<JobRecord> _onJobExited;
    private readonly Action _onHistoryChanged;

    public string Label => _module.Label;
    public string Icon => _module.Icon;
    public string? LogoPath { get; }
    /// <summary>Emoji do título só quando não há logo (com logo, a imagem ocupa o lugar).</summary>
    public string HeaderEmoji => LogoPath is null ? _module.Icon + " " : "";
    public ObservableCollection<ActionItemVm> Actions { get; } = [];
    public ObservableCollection<HistoryItemVm> History { get; } = [];

    [ObservableProperty] private RunningBarVm? _runningBar;

    public ProductViewModel(
        ModuleDef module, ProcessJobRunner jobs, HistoryStore history,
        ActionDispatcher dispatcher, IUiDialogService dialogs, Action goHome, AppPaths paths)
    {
        LogoPath = paths.ResolveLogo(module.Logo);
        _module = module;
        _jobs = jobs;
        _history = history;
        _dispatcher = dispatcher;
        _dialogs = dialogs;
        _goHome = goHome;

        var runCommand = new RelayCommand<ActionDef>(a => Run(a!));
        foreach (var action in module.Actions.Where(action => action.Phase == 1))
        {
            Actions.Add(new ActionItemVm { Action = action, RunCommand = runCommand });
        }

        // JobStarted/JobExited/Changed disparam de background threads (o corpo do job e o
        // save do histórico não rodam na UI thread) — sempre volta pra UI thread antes de
        // mexer nas ObservableCollection/propriedades ligadas ao XAML.
        _onJobStarted = _ => RunOnUiThread(Refresh);
        _onJobExited = _ => RunOnUiThread(Refresh);
        _onHistoryChanged = () => RunOnUiThread(ReloadHistory);
        _jobs.JobStarted += _onJobStarted;
        _jobs.JobExited += _onJobExited;
        _jobs.JobUpdated += _onJobExited;
        _history.Changed += _onHistoryChanged;

        ReloadHistory();
        Refresh();
    }

    private static void RunOnUiThread(Action action)
    {
        var dispatcher = Application.Current?.Dispatcher;
        if (dispatcher is null || dispatcher.CheckAccess()) action();
        else dispatcher.Invoke(action);
    }

    public void Dispose()
    {
        _jobs.JobStarted -= _onJobStarted;
        _jobs.JobExited -= _onJobExited;
        _jobs.JobUpdated -= _onJobExited;
        _history.Changed -= _onHistoryChanged;
    }

    [RelayCommand]
    private void GoBack() => _goHome();

    private void Refresh()
    {
        var blocking = _jobs.FindBlocking(_module.Resources);
        foreach (var item in Actions)
            item.IsBlocked = _jobs.FindBlocking(FlutterRunWorkspace.Resources(_module.Key, item.Action.Key, _module.Resources)) is not null || item.Action.Phase == 2;

        blocking = _jobs.FindBlocking(FlutterRunWorkspace.Resources(_module.Key, "run", _module.Resources)) ?? blocking;

        RunningBar = blocking is null ? null : new RunningBarVm
        {
            Job = blocking,
            Label = blocking.Label,
            IsMine = blocking.ModuleKey == _module.Key,
            CanSendStdin = blocking.CanSendStdin,
        };
    }

    private void ReloadHistory()
    {
        History.Clear();
        foreach (var entry in _history.Entries.Where(e => e.ModuleKey == _module.Key))
        {
            var action = _module.Actions.FirstOrDefault(a => a.Key == entry.ActionKey);
            History.Add(new HistoryItemVm
            {
                Entry = entry,
                Icon = _module.Icon,
                ActionLabel = action?.Label ?? entry.ActionKey,
            });
        }
    }

    private void Run(ActionDef action)
    {
        if (action.Phase == 2)
        {
            _dialogs.Alert("Essa ação ainda não foi portada pra este app (branding white-label) — fase 2.");
            return;
        }

        string? device = null;
        string? slug = null;
        if (FitflowBackend.AsksClient(_module.Key, action.Key))
        {
            slug = _dialogs.AskFitflowClient(_module.Key);
            if (slug is null) return;
            if (slug.Length == 0) slug = null; // ImobGrowth: app padrão, sem cliente
        }
        if (_module.Key == "grillflow-pdv" && action.Key is "publish" or "pack")
        {
            // A versão viaja no campo "device" (ver ActionDispatcher) e fica visível no histórico.
            device = _dialogs.AskText($"{_module.Label} — {action.Label}", $"Versão do app para o restaurante {slug} (ex.: 1.0.1):", "1.0.0");
            if (device is null) return;
        }
        if (action.DeviceOptions is { Length: > 0 })
        {
            device = _dialogs.AskDevice(_module.Label, action, slug, _module.Key);
            if (device is null) return; // cancelado
        }

        if (action.Danger && !_dialogs.Confirm($"Confirmar: {_module.Label} — {action.Label}?"))
            return;

        Execute(action.Key, device, slug);
    }

    public void Execute(string actionKey, string? device, string? slug = null)
    {
        var action = _module.Actions.FirstOrDefault(a => a.Key == actionKey);
        var label = $"{_module.Icon} {_module.Label} — {action?.Label ?? actionKey}";
        try
        {
            var body = _dispatcher.Build(_module.Key, actionKey, device, slug);
            // Só o "flutter run" entende r/R pelo stdin (hot reload/restart).
            var canSendStdin = actionKey == "run";
            if (device is not null) label += $" ({device})";
            if (slug is not null) label += $" — {slug}";
            var resources = FlutterRunWorkspace.Resources(_module.Key, actionKey, _module.Resources);
            var job = _jobs.Start(_module.Key, actionKey, label, resources, slug, canSendStdin, body, device);
            _dialogs.ShowConsole(job.Id);
        }
        catch (JobBusyException ex)
        {
            _dialogs.Alert(ex.Message);
        }
        catch (Exception ex)
        {
            _dialogs.Alert($"Erro: {ex.Message}");
        }
    }

    [RelayCommand]
    private void ViewRunningConsole()
    {
        if (RunningBar is not null) _dialogs.ShowConsole(RunningBar.Job.Id);
    }

    [RelayCommand]
    private void KillRunning()
    {
        if (RunningBar is { IsMine: true } bar) _jobs.Kill(bar.Job.Id);
    }

    [RelayCommand]
    private async Task ReloadRunningAsync()
    {
        if (RunningBar is { IsMine: true, CanSendStdin: true } bar)
            await _jobs.SendStdinAsync(bar.Job.Id, "r");
    }

    [RelayCommand]
    private async Task RestartRunningAsync()
    {
        if (RunningBar is { IsMine: true, CanSendStdin: true } bar)
            await _jobs.SendStdinAsync(bar.Job.Id, "R");
    }

    [RelayCommand]
    private void OpenHistoryItem(HistoryItemVm item)
    {
        _dialogs.ShowConsole(item.Entry.Id);
    }

    [RelayCommand]
    private void RepeatHistoryItem(HistoryItemVm item)
    {
        if (!item.CanRepeat) return;

        var action = _module.Actions.FirstOrDefault(a => a.Key == item.Entry.ActionKey);
        if (action is null) return;
        if (action.Danger && !_dialogs.Confirm($"Rodar de novo: {_module.Label} — {action.Label}?")) return;
        // Repete no mesmo dispositivo da vez anterior (antes sempre caía em "web").
        var slug = item.Entry.Slug;
        if (_module.Key is "fitflow" or "grillflow-pdv" && item.Entry.ActionKey == "run" && slug is null)
        {
            slug = _dialogs.AskFitflowClient();
            if (slug is null) return;
        }
        Execute(item.Entry.ActionKey, item.Entry.Device, slug);
    }

    [RelayCommand]
    private void ClearHistory()
    {
        if (!_dialogs.Confirm("Limpar todo o histórico de comandos (de todos os produtos)?")) return;
        _history.Clear();
    }
}
