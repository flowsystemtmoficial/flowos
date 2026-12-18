using System.Windows;
using System.Windows.Controls;

namespace FgaDashboard.App.Views;

public partial class OptionsDialog : Window
{
    public static string DeviceName(string device) => DeviceNames.GetValueOrDefault(device, device);

    public bool AlwaysUse { get; private set; }

    private static readonly Dictionary<string, string> DeviceNames = new()
    {
        ["web"] = "🌐 PC (Chrome do Flutter, com depurador)",
        ["webserver"] = "🧭 PC no seu navegador (mais estável, mantém o login)",
        ["wifi"] = "📱 Celular / Wi-Fi (Modo Teste)",
        ["mobile"] = "🔌 Celular USB (Android ADB)",
        ["windows"] = "💻 Desktop (Windows)",
    };

    public string? SelectedDevice { get; private set; }

    public OptionsDialog(string headerText, string[] deviceOptions, string? preferred = null)
    {
        InitializeComponent();
        HeaderText.Text = headerText;

        for (var i = 0; i < deviceOptions.Length; i++)
        {
            var device = deviceOptions[i];
            var radio = new RadioButton
            {
                // TextBlock com quebra: rótulos longos não empurram os botões pra fora da janela.
                Content = new TextBlock { Text = DeviceNames.GetValueOrDefault(device, device), TextWrapping = TextWrapping.Wrap },
                Tag = device,
                GroupName = "device",
                IsChecked = preferred is not null && deviceOptions.Contains(preferred) ? device == preferred : i == 0,
                Foreground = (System.Windows.Media.Brush)Application.Current.Resources["TextBrush"],
                Margin = new Thickness(0, 4, 0, 4),
            };
            OptionsPanel.Children.Add(radio);
        }
    }

    private void Confirm_Click(object sender, RoutedEventArgs e)
    {
        SelectedDevice = OptionsPanel.Children.OfType<RadioButton>()
            .FirstOrDefault(r => r.IsChecked == true)?.Tag as string;
        AlwaysUse = AlwaysCheck.IsChecked == true;
        DialogResult = true;
    }

    private void Cancel_Click(object sender, RoutedEventArgs e)
    {
        DialogResult = false;
    }
}
