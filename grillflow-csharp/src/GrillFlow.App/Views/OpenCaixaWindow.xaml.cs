using System.Globalization;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using GrillFlow.Core.Services;

namespace GrillFlow.App.Views;

/// <summary>Abertura de caixa: valor em dinheiro, atalho para o saldo do último caixa e observações.</summary>
public partial class OpenCaixaWindow : Window
{
    private readonly decimal? _lastBalance;

    public CaixaOpeningResult? Result { get; private set; }

    public OpenCaixaWindow(string? operatorName, decimal? lastBalance)
    {
        InitializeComponent();
        _lastBalance = lastBalance;

        var who = string.IsNullOrWhiteSpace(operatorName) ? "" : $"Operador: {operatorName} · ";
        ContextText.Text = $"{who}{DateTime.Now.ToString("dd/MM/yyyy 'às' HH:mm", CultureInfo.GetCultureInfo("pt-BR"))}";

        if (lastBalance.HasValue)
        {
            LastBalanceLink.Text = $"Usar valor do último caixa: R$ {CaixaOpeningDraft.FormatBalance(lastBalance.Value)}";
            LastBalanceLink.Visibility = Visibility.Visible;
        }

        Loaded += (_, _) => BalanceBox.Focus();
    }

    private void Balance_TextChanged(object sender, TextChangedEventArgs e)
    {
        var text = CaixaOpeningDraft.DifferenceText(BalanceBox.Text, _lastBalance);
        DifferenceText.Text = text ?? "";
        DifferenceText.Visibility = text == null ? Visibility.Collapsed : Visibility.Visible;
    }

    private void LastBalance_Click(object sender, MouseButtonEventArgs e)
    {
        if (_lastBalance is not { } value) return;
        BalanceBox.Text = CaixaOpeningDraft.FormatBalance(value);
        BalanceBox.Focus();
        BalanceBox.CaretIndex = BalanceBox.Text.Length;
    }

    private void Save_Click(object sender, RoutedEventArgs e)
    {
        var error = CaixaOpeningDraft.Validate(BalanceBox.Text, NotesBox.Text, out var result);
        if (error != null)
        {
            ErrorText.Text = error;
            return;
        }

        Result = result;
        DialogResult = true;
    }

    private void Cancel_Click(object sender, RoutedEventArgs e) => DialogResult = false;
}
