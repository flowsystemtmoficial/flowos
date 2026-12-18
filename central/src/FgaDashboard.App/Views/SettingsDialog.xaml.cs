using System.Windows;
using System.Windows.Controls;
using FgaDashboard.App.Services;

namespace FgaDashboard.App.Views;

/// <summary>Configurações: dispositivo padrão de execução por produto/ação (evita o diálogo "Onde rodar?").</summary>
public partial class SettingsDialog : Window
{
    private const string Ask = "Perguntar sempre";
    private readonly SettingsStore _settings;
    private readonly List<(string Module, string Action, ComboBox Box)> _rows = [];
    private readonly List<(string Module, string Label, ComboBox Box)> _clientRows = [];
    private static readonly (string Key, string Label)[] ClientProducts =
    [
        ("fitflow", "🥋 FitFlow — academia"),
        ("grillflow-pdv", "🖨 GrillFlow PDV — restaurante"),
        ("imobgrowth", "🏠 ImobGrowth — cliente"),
    ];

    private readonly CancellationTokenSource _loading = new();

    public SettingsDialog(SettingsStore settings, FitflowBackend backend, AppPaths paths)
    {
        InitializeComponent();
        _settings = settings;
        AutoConsole.IsChecked = settings.AutoOpenConsole;
        AutoStart.IsChecked = StartupRegistration.IsEnabled();
        var clientRow = 0;
        foreach (var (key, text) in ClientProducts)
        {
            ClientRows.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
            var label = new TextBlock
            {
                Text = text, VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(0, 6, 12, 6),
                Foreground = (System.Windows.Media.Brush)Application.Current.Resources["TextBrush"],
            };
            var box = new ComboBox { IsEditable = true, Text = settings.GetDefaultClient(key) ?? "", Margin = new Thickness(0, 4, 0, 4), Padding = new Thickness(6, 4, 6, 4) };
            TextSearch.SetTextPath(box, nameof(FitflowClient.Slug));
            var local = key == "fitflow" ? FitflowClients.Load(paths) : [];
            box.ItemsSource = local;
            var product = key;
            Loaded += async (_, _) => await FillClientsAsync(box, product, local, backend);
            Grid.SetRow(label, clientRow); Grid.SetColumn(label, 0);
            Grid.SetRow(box, clientRow); Grid.SetColumn(box, 1);
            ClientRows.Children.Add(label);
            ClientRows.Children.Add(box);
            _clientRows.Add((key, text, box));
            clientRow++;
        }
        var row = 0;
        foreach (var module in CatalogService.Modules)
        foreach (var action in module.Actions.Where(a => a.Phase == 1 && a.DeviceOptions is { Length: > 0 }))
        {
            Rows.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
            var label = new TextBlock
            {
                Text = $"{module.Icon} {module.Label} — {action.Label}",
                Foreground = (System.Windows.Media.Brush)Application.Current.Resources["TextBrush"],
                VerticalAlignment = VerticalAlignment.Center, TextWrapping = TextWrapping.Wrap,
                Margin = new Thickness(0, 6, 12, 6),
            };
            var box = new ComboBox { Margin = new Thickness(0, 4, 0, 4), Padding = new Thickness(6, 4, 6, 4) };
            box.Items.Add(Ask);
            foreach (var device in action.DeviceOptions!) box.Items.Add(OptionsDialog.DeviceName(device));
            var current = settings.GetDefaultDevice(module.Key, action.Key);
            var index = current is null ? -1 : Array.IndexOf(action.DeviceOptions, current);
            box.SelectedIndex = index < 0 ? 0 : index + 1;
            Grid.SetRow(label, row); Grid.SetColumn(label, 0);
            Grid.SetRow(box, row); Grid.SetColumn(box, 1);
            Rows.Children.Add(label);
            Rows.Children.Add(box);
            _rows.Add((module.Key, action.Key, box));
            row++;
        }
    }

    private async Task FillClientsAsync(ComboBox box, string product, FitflowClient[] local, FitflowBackend backend)
    {
        try
        {
            var remote = await backend.LoadAsync(product, _loading.Token);
            if (_loading.IsCancellationRequested) return;
            var typed = box.Text;
            box.ItemsSource = remote.Concat(local).DistinctBy(c => c.Slug).OrderBy(c => c.Name).ToArray();
            box.Text = typed;
        }
        catch (Exception ex) when (ex is System.Net.Http.HttpRequestException or OperationCanceledException
                                   or System.Text.Json.JsonException or KeyNotFoundException or InvalidOperationException)
        {
            // Backend offline: continua com os locais e a digitação manual do slug.
        }
    }

    protected override void OnClosed(EventArgs e)
    {
        _loading.Cancel();
        base.OnClosed(e);
    }

    private void Save_Click(object sender, RoutedEventArgs e)
    {
        foreach (var (_, label, box) in _clientRows)
        {
            var slug = box.Text.Trim().ToLowerInvariant();
            if (slug.Length > 0 && !FitflowClients.IsValidSlug(slug))
            {
                ClientError.Text = $"{label}: use letras minúsculas, números, hífen ou sublinhado.";
                return;
            }
        }
        try { StartupRegistration.Set(AutoStart.IsChecked == true); }
        catch (Exception ex)
        {
            ClientError.Text = ex.Message;
            return;
        }
        _settings.AutoOpenConsole = AutoConsole.IsChecked == true;
        foreach (var (module, _, box) in _clientRows) _settings.SetDefaultClient(module, box.Text);
        foreach (var (module, action, box) in _rows)
        {
            var def = CatalogService.FindAction(module, action);
            var device = box.SelectedIndex <= 0 ? null : def?.DeviceOptions?[box.SelectedIndex - 1];
            _settings.SetDefaultDevice(module, action, device);
        }
        DialogResult = true;
    }

    private void Clear_Click(object sender, RoutedEventArgs e)
    {
        foreach (var (_, _, box) in _rows) box.SelectedIndex = 0;
        foreach (var (_, _, box) in _clientRows) box.Text = "";
        AutoConsole.IsChecked = false;
    }

    private void Cancel_Click(object sender, RoutedEventArgs e) => DialogResult = false;
}
