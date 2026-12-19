using System.Windows;
using System.Windows.Input;
using GrillFlow.Core.Services;

namespace GrillFlow.App.Views;

/// <summary>Abertura de caixa: valor em dinheiro, atalho para o saldo do último caixa e observações.</summary>
public partial class OpenCaixaWindow : Window
{
    private readonly decimal? _lastBalance;

    public CaixaOpeningResult? Result { get; private set; }

    public OpenCaixaWindow(string? operatorName, decimal? lastBalance, decimal defaultBalance = 100m)
    {
        InitializeComponent();
        _lastBalance = lastBalance;

        if (!string.IsNullOrWhiteSpace(operatorName))
            TitleText.Text = $"Abertura de caixa - {operatorName}";

        BalanceBox.Text = CaixaOpeningDraft.FormatBalance(defaultBalance);

        if (lastBalance.HasValue)
        {
            LastBalanceLink.Text = $"Usar valor do último caixa de R$ {CaixaOpeningDraft.FormatBalance(lastBalance.Value)}";
            LastBalanceLink.Visibility = Visibility.Visible;
        }

        Loaded += (_, _) =>
        {
            BalanceBox.Focus();
            BalanceBox.SelectAll();
        };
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
