using System.Windows;
using GrillFlow.Core.Services;

namespace GrillFlow.App.Views;

/// <summary>PIN de entrada rápida do operador neste computador.</summary>
public partial class CreatePinWindow : Window
{
    public string? Pin { get; private set; }

    public CreatePinWindow(string operatorName)
    {
        InitializeComponent();
        if (!string.IsNullOrWhiteSpace(operatorName))
            TitleText.Text = $"Criar PIN - {operatorName}";
        Loaded += (_, _) => PinBox.Focus();
    }

    private void Save_Click(object sender, RoutedEventArgs e)
    {
        if (!OfflineCredentialStore.IsValidPin(PinBox.Password))
        {
            ErrorText.Text = "Use de 4 a 6 números.";
            return;
        }
        if (PinBox.Password != ConfirmBox.Password)
        {
            ErrorText.Text = "Os PINs não conferem.";
            return;
        }

        Pin = PinBox.Password;
        DialogResult = true;
    }
}
