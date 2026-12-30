using System.Collections.ObjectModel;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.App.Services;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;

namespace GrillFlow.App.ViewModels;

public sealed partial class WaiterSettlementRowViewModel : ObservableObject
{
    public WaiterSettlementRowViewModel(WaiterSettlementRow row) => Row = row;

    public WaiterSettlementRow Row { get; }
    public string Waiter => Row.Waiter;
    public string SalesCountText => Row.SalesCount.ToString();
    public string TotalText => DriverSettlementRules.Money(Row.Total);
    public string PaidText => DriverSettlementRules.Money(Row.Paid);
    public string BalanceText => DriverSettlementRules.Money(Row.Balance);
    public bool HasBalance => Row.Balance > 0;

    [ObservableProperty]
    private bool isSelected;
}

/// <summary>Acerto de garçons: repasse da taxa de serviço das mesas, por período.</summary>
public sealed partial class AcertoGarconsViewModel : ViewModelBase
{
    private const string AllWaiters = "Todos";

    private readonly GrillApiService _api;
    private readonly IDialogService _dialogs;
    private readonly PrintService _print;
    private readonly WaiterDetailsDialog _details;

    public AcertoGarconsViewModel(
        GrillApiService api, IDialogService dialogs, PrintService print, WaiterDetailsDialog details)
    {
        _api = api;
        _dialogs = dialogs;
        _print = print;
        _details = details;
        var today = DateTime.Today.ToString("dd/MM/yyyy", new System.Globalization.CultureInfo("pt-BR"));
        fromText = today;
        toText = today;
    }

    public ObservableCollection<WaiterSettlementRowViewModel> Rows { get; } = new();
    public ObservableCollection<string> WaiterOptions { get; } = new() { AllWaiters };
    public IReadOnlyList<string> StatusOptions { get; } = ["Todos", "Pendente", "Pago"];

    [ObservableProperty] private string fromText;
    [ObservableProperty] private string toText;
    [ObservableProperty] private string selectedWaiter = AllWaiters;
    [ObservableProperty] private string selectedStatus = "Todos";
    [ObservableProperty] private bool hasSearched;

    public bool IsEmpty => HasSearched && Rows.Count == 0;
    public string SummaryText =>
        $"{Rows.Count} garçom(ns) · a pagar {DriverSettlementRules.Money(Rows.Sum(r => r.Row.Balance))}";

    [RelayCommand]
    private async Task LoadAsync() => await RunBusyAsync(SearchCoreAsync);

    [RelayCommand]
    private async Task SearchAsync() => await RunBusyAsync(SearchCoreAsync);

    private async Task SearchCoreAsync()
    {
        if (DriverSettlementRules.ValidateRange(FromText, ToText, out var from, out var to) is { } error)
        {
            ErrorMessage = error;
            return;
        }

        var waiter = SelectedWaiter == AllWaiters ? null : SelectedWaiter;
        var status = SelectedStatus == "Todos" ? null : SelectedStatus.ToLowerInvariant();
        var rows = await _api.GetWaiterSettlementAsync(from, to, waiter, status);
        Rows.Clear();
        foreach (var r in rows)
        {
            Rows.Add(new WaiterSettlementRowViewModel(r));
            // O filtro de garçom aprende os nomes que aparecem nas buscas (não existe cadastro separado).
            if (!WaiterOptions.Contains(r.Waiter)) WaiterOptions.Add(r.Waiter);
        }
        HasSearched = true;
        OnPropertyChanged(nameof(IsEmpty));
        OnPropertyChanged(nameof(SummaryText));
    }

    [RelayCommand]
    private async Task ViewDetailsAsync(WaiterSettlementRowViewModel? row)
    {
        if (row is null) return;
        if (DriverSettlementRules.ValidateRange(FromText, ToText, out var from, out var to) is { } error)
        {
            ErrorMessage = error;
            return;
        }
        if (_details.Show(row.Waiter, from, to)) await SearchAsync();
    }

    [RelayCommand]
    private async Task SettleSelectedAsync()
    {
        var selected = Rows.Where(r => r.IsSelected && r.HasBalance).ToList();
        if (selected.Count == 0)
        {
            ErrorMessage = "Marque ao menos um garçom com saldo a pagar.";
            return;
        }
        if (DriverSettlementRules.ValidateRange(FromText, ToText, out var from, out var to) is { } error)
        {
            ErrorMessage = error;
            return;
        }

        var total = selected.Sum(r => r.Row.Balance);
        if (!_dialogs.Confirm(
                $"Pagar {DriverSettlementRules.Money(total)} a {selected.Count} garçom(ns)?\nO valor sai do caixa aberto e não pode ser desfeito aqui.",
                "Fazer acerto")) return;

        var failures = new List<string>();
        var paid = 0m;
        await RunBusyAsync(async () =>
        {
            foreach (var r in selected)
            {
                try { paid += (await _api.SettleWaiterAsync(r.Waiter, from, to)).Total; }
                catch (Exception ex)
                {
                    failures.Add($"{r.Waiter}: {GrillFlow.Core.Json.ApiErrorParser.ToUserMessage(ex.Message)}");
                }
            }
            await SearchCoreAsync();
        });

        if (failures.Count > 0) ErrorMessage = "Alguns acertos falharam — " + string.Join(" · ", failures);
        if (paid > 0) _dialogs.Info($"Acertos realizados: {DriverSettlementRules.Money(paid)}.", "Acerto de garçons");
    }

    [RelayCommand]
    private void Print()
    {
        if (Rows.Count == 0) { ErrorMessage = "Busque os acertos antes de imprimir."; return; }
        var lines = new List<string> { "ACERTO DE GARÇONS", $"Período: {FromText} a {ToText}", new string('-', 32) };
        foreach (var r in Rows)
            lines.Add($"{r.Waiter}: {r.SalesCountText} mesas, taxa {r.TotalText} (pago {r.PaidText}, saldo {r.BalanceText})");
        lines.Add(new string('-', 32));
        lines.Add($"A pagar: {DriverSettlementRules.Money(Rows.Sum(r => r.Row.Balance))}");
        _print.PrintReceipt("Acerto de garçons", lines, preview: true);
    }
}
