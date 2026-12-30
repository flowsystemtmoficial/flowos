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
        var options = action.DeviceOptions ?? [];
        // Padrão fixado nas configurações: roda direto, sem perguntar.
        if (moduleKey is not null && _settings.GetDefaultDevice(moduleKey, action.Key) is { } fixedDevice && options.Contains(fixedDevice))
            return fixedDevice;
        var preferred = moduleKey is null ? null : _settings.GetLastDevice(moduleKey, action.Key);
        var dialog = new OptionsDialog(header, options, preferred) { Owner = Owner };
        if (dialog.ShowDialog() != true) return null;
        if (moduleKey is not null && dialog.AlwaysUse && dialog.SelectedDevice is { } always)
            _settings.SetDefaultDevice(moduleKey, action.Key, always);
        if (moduleKey is not null && dialog.SelectedDevice is { } chosen)
            _settings.SetLastDevice(moduleKey, action.Key, chosen);
        return dialog.SelectedDevice;
    }

    public bool AutoOpenConsole => _settings.AutoOpenConsole;

    public string? GetDefaultClient(string moduleKey) => _settings.GetDefaultClient(moduleKey);

    public string? GetPreferredDevice(string moduleKey, string actionKey) => _settings.GetDefaultDevice(moduleKey, actionKey) ?? _settings.GetLastDevice(moduleKey, actionKey);

    public string? AskText(string title, string prompt, string defaultValue = "")
    {
        var box = new System.Windows.Controls.TextBox { Text = defaultValue, Margin = new Thickness(0, 8, 0, 14), Padding = new Thickness(6, 4, 6, 4) };
        var ok = new System.Windows.Controls.Button { Content = "OK", IsDefault = true, Width = 80, Margin = new Thickness(0, 0, 8, 0) };
        var cancel = new System.Windows.Controls.Button { Content = "Cancelar", IsCancel = true, Width = 80 };
        var buttons = new System.Windows.Controls.StackPanel { Orientation = System.Windows.Controls.Orientation.Horizontal, HorizontalAlignment = HorizontalAlignment.Right };
        buttons.Children.Add(ok);
        buttons.Children.Add(cancel);
        var panel = new System.Windows.Controls.StackPanel { Margin = new Thickness(18) };
        panel.Children.Add(new System.Windows.Controls.TextBlock { Text = prompt, TextWrapping = TextWrapping.Wrap });
        panel.Children.Add(box);
        panel.Children.Add(buttons);
        var dialog = new Window
        {
            Title = title, Content = panel, Width = 380, SizeToContent = SizeToContent.Height,
            ResizeMode = ResizeMode.NoResize, WindowStartupLocation = WindowStartupLocation.CenterOwner, Owner = Owner,
        };
        ok.Click += (_, _) => dialog.DialogResult = true;
        dialog.Loaded += (_, _) => { box.Focus(); box.SelectAll(); };
        return dialog.ShowDialog() == true ? box.Text.Trim() : null;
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
        vm.Restarted += newJobId =>
        {
            window.Close();
            ShowConsole(newJobId);
        };
        _openConsoles[jobId] = window;
        window.Show();
    }
}
