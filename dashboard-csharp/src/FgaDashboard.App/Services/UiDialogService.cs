using System.Windows;
using FgaDashboard.App.Models;
using FgaDashboard.App.ViewModels;
using FgaDashboard.App.Views;

namespace FgaDashboard.App.Services;

public sealed class UiDialogService : IUiDialogService
{
    private readonly ProcessJobRunner _jobs;
    private readonly AppPaths _paths;
    private readonly FitflowBackend _fitflowBackend;
    private readonly Dictionary<string, ConsoleWindow> _openConsoles = [];

    private readonly SettingsStore _settings;

    public UiDialogService(ProcessJobRunner jobs, AppPaths paths, FitflowBackend fitflowBackend, SettingsStore settings)
    {
        _settings = settings;
        _jobs = jobs;
        _paths = paths;
        _fitflowBackend = fitflowBackend;
    }

    public string? AskFitflowClient(string product = "fitflow")
    {
        // Clientes locais (frontend/clients/*) só existem para o FitFlow.
        var local = product == "fitflow" ? FitflowClients.Load(_paths) : [];
        var dialog = new FitflowClientDialog(local, _fitflowBackend, product) { Owner = Owner };
        return dialog.ShowDialog() == true ? dialog.SelectedSlug : null;
    }

    private static Window? Owner => Application.Current?.MainWindow;

    public string? AskDevice(string moduleLabel, ActionDef action, string? presetSlug = null, string? moduleKey = null)
    {
        var header = presetSlug is null
            ? $"{moduleLabel} — {action.Label}"
            : $"{moduleLabel} — cliente {presetSlug} — {action.Label}";
        var preferred = moduleKey is null ? null : _settings.GetLastDevice(moduleKey, action.Key);
        var dialog = new OptionsDialog(header, action.DeviceOptions ?? [], preferred) { Owner = Owner };
        if (dialog.ShowDialog() != true) return null;
        if (moduleKey is not null && dialog.SelectedDevice is { } chosen)
            _settings.SetLastDevice(moduleKey, action.Key, chosen);
        return dialog.SelectedDevice;
    }

    public bool Confirm(string message)
    {
        var result = Owner is { } owner
            ? MessageBox.Show(owner, message, "FGA OS Dashboard", MessageBoxButton.YesNo, MessageBoxImage.Question)
            : MessageBox.Show(message, "FGA OS Dashboard", MessageBoxButton.YesNo, MessageBoxImage.Question);
        return result == MessageBoxResult.Yes;
    }

    public void Alert(string message)
    {
        if (Owner is { } owner) MessageBox.Show(owner, message, "FGA OS Dashboard", MessageBoxButton.OK, MessageBoxImage.Warning);
        else MessageBox.Show(message, "FGA OS Dashboard", MessageBoxButton.OK, MessageBoxImage.Warning);
    }

    public void ShowConsole(string jobId)
    {
        if (_openConsoles.TryGetValue(jobId, out var existing))
        {
            existing.Activate();
            return;
        }

        var vm = new ConsoleViewModel(_jobs, jobId);
        var window = new ConsoleWindow(vm, jobId) { Owner = Owner };
        window.Closed += (_, _) => _openConsoles.Remove(jobId);
        _openConsoles[jobId] = window;
        window.Show();
    }
}
