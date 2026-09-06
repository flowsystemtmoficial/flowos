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
    }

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
