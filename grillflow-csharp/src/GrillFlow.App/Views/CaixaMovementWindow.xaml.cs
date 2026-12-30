using System.Windows;
using GrillFlow.Core.Services;

namespace GrillFlow.App.Views;

/// <summary>Retirada (sangria) ou reforço (suprimento) da frente de caixa: valor e motivo.</summary>
public partial class CaixaMovementWindow : Window
{
    private readonly CaixaMovementKind _kind;
    private readonly decimal _balance;

    public CaixaMovementResult? Result { get; private set; }

    public CaixaMovementWindow(
        CaixaMovementKind kind, string? operatorName, decimal currentBalance, IReadOnlyList<CaixaTransferTarget>? targets = null)
    {
        InitializeComponent();
        _kind = kind;
        _balance = currentBalance;

        var title = CaixaMovementDraft.Title(kind);
        TitleText.Text = string.IsNullOrWhiteSpace(operatorName) ? title : $"{title} - {operatorName}";
        Title = title;
        BalanceText.Text = $"Saldo atual: {CaixaClosingDraft.Money(currentBalance)}";
        ConfirmButton.Content = kind switch
        {
            CaixaMovementKind.Retirada => "Confirmar sangria",
            CaixaMovementKind.Reforco => "Confirmar suprimento",
            _ => "Transferir",
        };
        if (kind == CaixaMovementKind.Transferencia)
        {
            TargetPanel.Visibility = Visibility.Visible;
            TargetBox.ItemsSource = targets ?? [];
            if (TargetBox.Items.Count == 1) TargetBox.SelectedIndex = 0;
        }
        DescriptionBox.Text = "";

        Loaded += (_, _) => AmountBox.Focus();
    }

    private void Save_Click(object sender, RoutedEventArgs e)
    {
        var error = CaixaMovementDraft.Validate(_kind, AmountBox.Text, DescriptionBox.Text, _balance, out var result,
            (TargetBox.SelectedItem as CaixaTransferTarget)?.Id);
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
