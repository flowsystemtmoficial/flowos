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

    private bool _closeConfirmed;

    // Fechar a janela também passa pela guarda da tela (itens não enviados).
    protected override async void OnClosing(System.ComponentModel.CancelEventArgs e)
    {
        base.OnClosing(e);
        var nav = (Application.Current as App)?.Services.GetService<INavigationService>();
        if (e.Cancel || _closeConfirmed || nav?.LeaveGuard is not { } guard) return;

        var leaving = guard();
        if (leaving.IsCompletedSuccessfully && leaving.Result) return;

        e.Cancel = true;
        if (await leaving)
        {
            // Só fecha depois que este Closing terminou.
            _ = Dispatcher.BeginInvoke(() =>
            {
                _closeConfirmed = true;
                Close();
            });
        }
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

    private void DrawerScrim_OnMouseLeftButtonDown(object sender, MouseButtonEventArgs e)
    {
        if (DataContext is ShellViewModel shell) shell.CloseDrawerCommand.Execute(null);
    }

    // Desliza o painel da esquerda toda vez que a gaveta abre.
    private void DrawerOverlay_OnIsVisibleChanged(object sender, DependencyPropertyChangedEventArgs e)
    {
        if (e.NewValue is not true) return;
        DrawerSlide.BeginAnimation(System.Windows.Media.TranslateTransform.XProperty,
            new System.Windows.Media.Animation.DoubleAnimation(-300, 0, TimeSpan.FromMilliseconds(180))
            {
                EasingFunction = new System.Windows.Media.Animation.CubicEase
                {
                    EasingMode = System.Windows.Media.Animation.EasingMode.EaseOut,
                },
            });
    }

    private void Window_PreviewKeyDown(object sender, KeyEventArgs e)
    {
        if (DataContext is not ShellViewModel shell || !shell.IsLoggedIn) return;

        if (e.Key == Key.Escape && shell.IsDrawerOpen)
        {
            shell.CloseDrawerCommand.Execute(null);
            e.Handled = true;
            return;
        }

        if (e.Key == Key.M && Keyboard.Modifiers == ModifierKeys.Control && shell.ShowHeader)
        {
            shell.ToggleDrawerCommand.Execute(null);
            e.Handled = true;
            return;
        }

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
