using System.Collections.ObjectModel;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.App.Services;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;

namespace GrillFlow.App.ViewModels;

public sealed partial class DriverSettlementRowViewModel : ObservableObject
{
    public DriverSettlementRowViewModel(DriverSettlementRow row) => Row = row;

    public DriverSettlementRow Row { get; }
    public string Driver => Row.Driver;
    public string DeliveriesCountText => Row.DeliveriesCount.ToString();
    public string DeliveriesTotalText => DriverSettlementRules.Money(Row.DeliveriesTotal);
    public string DailiesCountText => Row.DailiesCount.ToString();
    public string DailiesTotalText => DriverSettlementRules.Money(Row.DailiesTotal);
    public string TotalText => DriverSettlementRules.Money(Row.Total);
    public string PaidText => DriverSettlementRules.Money(Row.Paid);
    public string BalanceText => DriverSettlementRules.Money(Row.Balance);
    public bool HasBalance => Row.Balance > 0;
    public bool CanSelect => Row.Balance > 0;

    [ObservableProperty]
    private bool isSelected;
}

/// <summary>Acerto de entregadores: comissão por entrega + diárias, por período.</summary>
public sealed partial class AcertoEntregadoresViewModel : ViewModelBase
{
    private const string AllDrivers = "Todos";

    private readonly GrillApiService _api;
    private readonly IDialogService _dialogs;
    private readonly PrintService _print;
    private readonly DriverDetailsDialog _details;

    public AcertoEntregadoresViewModel(
        GrillApiService api, IDialogService dialogs, PrintService print, DriverDetailsDialog details)
    {
        _api = api;
        _dialogs = dialogs;
        _print = print;
        _details = details;
        var today = DateTime.Today.ToString("dd/MM/yyyy", new System.Globalization.CultureInfo("pt-BR"));
        fromText = today;
        toText = today;
    }

    public ObservableCollection<DriverSettlementRowViewModel> Rows { get; } = new();
    public ObservableCollection<string> DriverOptions { get; } = new() { AllDrivers };
    public IReadOnlyList<string> StatusOptions { get; } = ["Todos", "Pendente", "Pago"];

    [ObservableProperty] private string fromText;
    [ObservableProperty] private string toText;
    [ObservableProperty] private string selectedDriver = AllDrivers;
    [ObservableProperty] private string selectedStatus = "Todos";

    [ObservableProperty]
    private bool hasSearched;

    public bool IsEmpty => HasSearched && Rows.Count == 0;

    public string SummaryText =>
        $"{Rows.Count} entregador(es) · a pagar {DriverSettlementRules.Money(Rows.Sum(r => r.Row.Balance))}";

    [RelayCommand]
    private async Task LoadAsync() => await RunBusyAsync(async () =>
    {
        var keep = SelectedDriver;
        var drivers = await _api.GetDriversAsync();
        DriverOptions.Clear();
        DriverOptions.Add(AllDrivers);
        foreach (var d in drivers.Where(x => x.Active).OrderBy(x => x.Name, StringComparer.CurrentCultureIgnoreCase))
            DriverOptions.Add(d.Name);
        SelectedDriver = DriverOptions.Contains(keep) ? keep : AllDrivers;
        await SearchCoreAsync();
    });

    [RelayCommand]
    private async Task SearchAsync() => await RunBusyAsync(SearchCoreAsync);

    private async Task SearchCoreAsync()
    {
        if (DriverSettlementRules.ValidateRange(FromText, ToText, out var from, out var to) is { } error)
        {
            ErrorMessage = error;
            return;
        }

        var driver = SelectedDriver == AllDrivers ? null : SelectedDriver;
        var status = SelectedStatus == "Todos" ? null : SelectedStatus.ToLowerInvariant();
        var rows = await _api.GetDriverSettlementAsync(from, to, driver, status);
        Rows.Clear();
        foreach (var r in rows) Rows.Add(new DriverSettlementRowViewModel(r));
        HasSearched = true;
        OnPropertyChanged(nameof(IsEmpty));
        OnPropertyChanged(nameof(SummaryText));
    }

    [RelayCommand]
    private async Task ViewDetailsAsync(DriverSettlementRowViewModel? row)
    {
        if (row is null) return;
        if (DriverSettlementRules.ValidateRange(FromText, ToText, out var from, out var to) is { } error)
        {
            ErrorMessage = error;
            return;
        }

        if (_details.Show(row.Driver, from, to)) await SearchAsync();
    }

    [RelayCommand]
    private async Task SettleSelectedAsync()
    {
        var selected = Rows.Where(r => r.IsSelected && r.CanSelect).ToList();
        if (selected.Count == 0)
        {
            ErrorMessage = "Marque ao menos um entregador com saldo a pagar.";
            return;
        }
        if (DriverSettlementRules.ValidateRange(FromText, ToText, out var from, out var to) is { } error)
        {
            ErrorMessage = error;
            return;
        }

        var total = selected.Sum(r => r.Row.Balance);
        if (!_dialogs.Confirm(
                $"Pagar {DriverSettlementRules.Money(total)} a {selected.Count} entregador(es)?\nO valor sai do caixa aberto e não pode ser desfeito aqui.",
                "Fazer acerto")) return;

        var failures = new List<string>();
        var paid = 0m;
        await RunBusyAsync(async () =>
        {
            foreach (var r in selected)
            {
                try { paid += (await _api.SettleDriverAsync(r.Driver, from, to)).Total; }
                catch (Exception ex)
                {
                    failures.Add($"{r.Driver}: {GrillFlow.Core.Json.ApiErrorParser.ToUserMessage(ex.Message)}");
                }
            }
            await SearchCoreAsync();
        });

        if (failures.Count > 0)
            ErrorMessage = "Alguns acertos falharam — " + string.Join(" · ", failures);
        if (paid > 0)
            _dialogs.Info($"Acertos realizados: {DriverSettlementRules.Money(paid)}.", "Acerto de entregadores");
    }

    [RelayCommand]
    private void Print()
    {
        if (Rows.Count == 0) { ErrorMessage = "Busque os acertos antes de imprimir."; return; }
        var lines = new List<string>
        {
            "ACERTO DE ENTREGADORES", $"Período: {FromText} a {ToText}", new string('-', 32),
        };
        foreach (var r in Rows)
            lines.Add($"{r.Driver}: {r.DeliveriesCountText} ent. {r.DeliveriesTotalText} + {r.DailiesCountText} diár. {r.DailiesTotalText} = {r.TotalText} (pago {r.PaidText}, saldo {r.BalanceText})");
        lines.Add(new string('-', 32));
        lines.Add($"A pagar: {DriverSettlementRules.Money(Rows.Sum(r => r.Row.Balance))}");
        _print.PrintReceipt("Acerto de entregadores", lines, preview: true);
    }
}
