using System.Windows;
using System.Windows.Input;
using GrillFlow.App.Services;
using GrillFlow.App.ViewModels;
using Microsoft.Extensions.DependencyInjection;

namespace GrillFlow.App;

public partial class MainWindow : Window
{
    public MainWindow()
    {
        InitializeComponent();
        WindowState = WindowState.Maximized;
        Loaded += OnLoaded;
        StateChanged += (_, _) => UpdateWindowState();
        UpdateWindowState();
    }

    // Com WindowChrome, maximizada a janela "vaza" a borda de redimensionamento para fora da tela.
    private void UpdateWindowState()
    {
        var maximized = WindowState == WindowState.Maximized;
        RootGrid.Margin = maximized ? SystemParameters.WindowResizeBorderThickness : new Thickness(0);
        MaxButton.Content = maximized ? "\uE923" : "\uE922";
        MaxButton.ToolTip = maximized ? "Restaurar" : "Maximizar";
    }

    private void MinButton_OnClick(object sender, RoutedEventArgs e) => WindowState = WindowState.Minimized;

    private void MaxButton_OnClick(object sender, RoutedEventArgs e) =>
        WindowState = WindowState == WindowState.Maximized ? WindowState.Normal : WindowState.Maximized;

    private void CloseButton_OnClick(object sender, RoutedEventArgs e) => Close();

    private void OnLoaded(object sender, RoutedEventArgs e)
    {
        if (Application.Current is not App app) return;
        var branding = app.Services.GetService<BrandingService>();
        if (branding == null) return;

        ApplyBranding(branding);
        branding.Changed += () => Dispatcher.Invoke(() => ApplyBranding(branding));
    }

    private void ApplyBranding(BrandingService branding)
    {
        if (!string.IsNullOrWhiteSpace(branding.AppName))
        {
            Title = branding.AppName;
        }

        if (branding.LogoImage != null)
        {
            Icon = branding.LogoImage;
        }
    }

    private void Window_PreviewKeyDown(object sender, KeyEventArgs e)
    {
        if (DataContext is not ShellViewModel shell || !shell.IsLoggedIn) return;

        if (e.Key == Key.B && Keyboard.Modifiers == ModifierKeys.Control && shell.ShowHeader)
        {
            shell.ToggleSidebarCommand.Execute(null);
            e.Handled = true;
            return;
        }

        string? target = e.Key switch
        {
            Key.F2 => "Caixa",
            Key.F3 => "Mesas",
            Key.F4 => "Comandas",
            Key.F5 => shell.DeliveryEnabled ? "Delivery" : null,
            _ => null,
        };
        if (target == null) return;

        shell.NavigateCommand.Execute(target);
        e.Handled = true;
    }
}
