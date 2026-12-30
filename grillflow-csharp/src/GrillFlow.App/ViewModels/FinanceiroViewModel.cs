using System.Collections.ObjectModel;
using System.Globalization;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.App.Services;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;

namespace GrillFlow.App.ViewModels;

public sealed partial class FinanceiroViewModel : ViewModelBase
{
    private static readonly CultureInfo PtBr = CultureInfo.GetCultureInfo("pt-BR");

    private readonly GrillApiService _api;
    private readonly INavigationService _nav;
    private readonly IDialogService _dialogs;

    public ObservableCollection<FinanceTransaction> Transactions { get; } = new();

    public ObservableCollection<ReportOption> ReportOptions { get; } = new(
    [
        new("sales", "Vendas"),
        new("byProduct", "Por produto"),
        new("cancellations", "Cancelamentos"),
        new("payments", "Pagamentos"),
        new("abc", "Curva ABC"),
        new("employeeFees", "Taxas equipe"),
        new("cashRegister", "Caixa"),
        new("products", "Produtos"),
        new("salesMap", "Mapa de vendas"),
    ]);

    [ObservableProperty]
    private FinanceData? data;

    [ObservableProperty]
    private string? reportResult;

    [ObservableProperty]
    private ReportOption? selectedReportOption;

    [ObservableProperty]
    private string revenueText = "R$ 0,00";

    [ObservableProperty]
    private string expensesText = "R$ 0,00";

    [ObservableProperty]
    private string profitText = "R$ 0,00";

    [ObservableProperty]
    private string marginText = "—";

    [ObservableProperty]
    private string movementsCountText = "0";

    [ObservableProperty]
    private bool hasTransactions;

    [ObservableProperty]
    private bool hasReport;

    public FinanceiroViewModel(GrillApiService api, INavigationService nav, IDialogService dialogs)
    {
        _api = api;
        _nav = nav;
        _dialogs = dialogs;
        SelectedReportOption = ReportOptions[0];
    }

    partial void OnDataChanged(FinanceData? value) => RefreshSummary();

    private void RefreshSummary()
    {
        var revenue = Data?.Revenue ?? 0;
        var expenses = Data?.Expenses ?? 0;
        var profit = Data?.Profit ?? 0;
        RevenueText = revenue.ToString("C", PtBr);
        ExpensesText = expenses.ToString("C", PtBr);
        ProfitText = profit.ToString("C", PtBr);
        MarginText = revenue > 0
            ? (profit / revenue).ToString("P0", PtBr)
            : "—";
        MovementsCountText = Transactions.Count.ToString(PtBr);
        HasTransactions = Transactions.Count > 0;
    }

    [RelayCommand]
    private async Task LoadAsync() => await RunBusyAsync(ReloadAsync);

    // RunBusyAsync ignora chamadas com a tela ocupada: quem já está dentro dele recarrega por aqui.
    private async Task ReloadAsync()
    {
        Data = await _api.GetFinanceDataAsync();
        Transactions.Clear();
        if (Data?.Transactions != null)
        {
            foreach (var t in Data.Transactions) Transactions.Add(t);
        }
        RefreshSummary();
    }

    [RelayCommand]
    private async Task AddExpenseAsync()
    {
        var desc = _dialogs.Prompt("Descrição da despesa:");
        var amountText = _dialogs.Prompt("Valor:");
        if (string.IsNullOrWhiteSpace(desc) || !decimal.TryParse(amountText, out var amount)) return;
        await RunBusyAsync(async () =>
        {
            await _api.AddTransactionAsync(new { type = "expense", description = desc, amount });
            await ReloadAsync();
        });
    }

    [RelayCommand]
    private async Task LoadReportAsync() => await RunBusyAsync(ReloadReportAsync);

    // RunBusyAsync ignora chamadas com a tela ocupada: quem já está dentro dele recarrega por aqui.
    private async Task ReloadReportAsync()
    {
        var key = SelectedReportOption?.Key ?? "sales";
        var result = await _api.GetReportAsync(key);
        ReportResult = System.Text.Json.JsonSerializer.Serialize(result, new System.Text.Json.JsonSerializerOptions { WriteIndented = true });
        HasReport = !string.IsNullOrWhiteSpace(ReportResult);
    }

    [RelayCommand]
    private async Task CancelSaleAsync()
    {
        var saleId = _dialogs.Prompt("ID da venda (UUID):", "Cancelar venda");
        if (string.IsNullOrWhiteSpace(saleId)) return;
        // Motivos cadastrados em Opções da loja; se a lista não carregar, segue com texto livre.
        var reasons = new List<string>();
        try { reasons = (await _api.GetCancelReasonsAsync()).Select(r => r.Name).ToList(); }
        catch { /* sem motivos cadastrados: o operador digita */ }
        var reason = _dialogs.PickOrType("Motivo do cancelamento (escolha ou digite outro):", "Cancelar venda",
            reasons, reasons.Count > 0 ? null : "Cancelamento manual");
        if (string.IsNullOrWhiteSpace(reason)) return;
        var refund = _dialogs.Confirm("Estornar valor no caixa aberto?", "Estorno");
        if (!_dialogs.Confirm($"Confirmar cancelamento da venda {saleId.Trim()}?")) return;

        await RunBusyAsync(async () =>
        {
            await _api.CancelSaleAsync(saleId.Trim(), reason.Trim(), refund);
            SelectedReportOption = ReportOptions.FirstOrDefault(o => o.Key == "cancellations") ?? SelectedReportOption;
            await ReloadReportAsync();
            _dialogs.Info(refund
                ? "Venda cancelada e estornada no caixa."
                : "Venda cancelada.");
        });
    }

    [RelayCommand]
    private void GoFiado() => _nav.Navigate("Fiado");

    [RelayCommand]
    private void GoEstoque() => _nav.Navigate("Estoque");
}

public sealed record ReportOption(string Key, string Label)
{
    public override string ToString() => Label;
}
