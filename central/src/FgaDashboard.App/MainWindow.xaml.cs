using System.Windows;
using FgaDashboard.App.Services;
using FgaDashboard.App.ViewModels;

namespace FgaDashboard.App;

public partial class MainWindow : Window
{
    private readonly ProcessJobRunner _jobs;
    private readonly ShellViewModel _shell;
    private readonly SettingsStore _settings;
    private readonly FitflowBackend _backend;
    private readonly AppPaths _paths;

    public MainWindow(ShellViewModel shell, ProcessJobRunner jobs, SettingsStore settings, FitflowBackend backend, AppPaths paths)
    {
        InitializeComponent();
        DataContext = shell;
        _jobs = jobs;
        _shell = shell;
        _settings = settings;
        _backend = backend;
        _paths = paths;
        Closing += MainWindow_Closing;
    }

    private void Window_PreviewKeyDown(object sender, System.Windows.Input.KeyEventArgs e)
    {
        if (e.Key == System.Windows.Input.Key.K && System.Windows.Input.Keyboard.Modifiers == System.Windows.Input.ModifierKeys.Control)
        {
            OpenSearch();
            e.Handled = true;
        }
    }

    private void Settings_Click(object sender, RoutedEventArgs e) => new Views.SettingsDialog(_settings, _backend, _paths) { Owner = this }.ShowDialog();

    private void Search_Click(object sender, RoutedEventArgs e) => OpenSearch();

    private void OpenSearch() => new Views.SearchPaletteWindow(this, key => _shell.NavigateToModule(key)).Show();

    private void MainWindow_Closing(object? sender, System.ComponentModel.CancelEventArgs e)
    {
        // Não deixa flutter/vercel/npm órfãos rodando depois que a janela fecha
        // (o app WPF não sobrevive a restart como o server.js original — ver plano, Fase 1).
        _jobs.KillAll();
    }
}
