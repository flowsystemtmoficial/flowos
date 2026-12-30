using System.Collections.ObjectModel;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.App.Services;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;

namespace GrillFlow.App.ViewModels;

public sealed class WaiterSaleRowViewModel
{
    public WaiterSaleRowViewModel(WaiterSaleEntry e)
    {
        TableText = e.Table is { } t ? t.ToString("00") : "—";
        DayText = DriverSettlementRules.DayToBr(e.Day);
        TotalText = DriverSettlementRules.Money(e.Total);
        FeeText = DriverSettlementRules.Money(e.Fee);
        Paid = e.Paid;
        Fee = e.Fee;
    }

    public string TableText { get; }
    public string DayText { get; }
    public string TotalText { get; }
    public string FeeText { get; }
    public decimal Fee { get; }
    public bool Paid { get; }
    public string StatusText => DriverSettlementRules.StatusLabel(Paid);
}

/// <summary>Detalhes do acerto de um garçom: mesas do período, taxa de serviço e o pagamento.</summary>
public sealed partial class WaiterDetailsViewModel : ViewModelBase
{
    private readonly GrillApiService _api;
    private readonly IDialogService _dialogs;
    private readonly PrintService _print;
    private readonly string _waiter;
    private readonly string _fromIso;
    private readonly string _toIso;

    public WaiterDetailsViewModel(
        GrillApiService api, IDialogService dialogs, PrintService print, string waiter, string fromIso, string toIso)
    {
        _api = api;
        _dialogs = dialogs;
        _print = print;
        _waiter = waiter;
        _fromIso = fromIso;
        _toIso = toIso;
    }

    public string Title => $"Detalhes - {_waiter}";
    public string PeriodText => $"{DriverSettlementRules.DayToBr(_fromIso)} a {DriverSettlementRules.DayToBr(_toIso)}";
    public ObservableCollection<WaiterSaleRowViewModel> Sales { get; } = new();
    public bool HasSales => Sales.Count > 0;

    [ObservableProperty]
    [NotifyPropertyChangedFor(nameof(PendingText), nameof(CanSettle))]
    private decimal pending;

    public string PendingText => DriverSettlementRules.Money(Pending);
    public bool CanSettle => Pending > 0;
    public bool Settled { get; private set; }
    public event Action? CloseRequested;

    [RelayCommand]
    private async Task LoadAsync() => await RunBusyAsync(async () =>
    {
        var d = await _api.GetWaiterDetailsAsync(_waiter, _fromIso, _toIso);
        Sales.Clear();
        foreach (var s in d.Sales) Sales.Add(new WaiterSaleRowViewModel(s));
        Pending = Sales.Where(x => !x.Paid).Sum(x => x.Fee);
        OnPropertyChanged(nameof(HasSales));
    });

    [RelayCommand]
    private async Task SettleAsync()
    {
        if (!CanSettle) return;
        if (!_dialogs.Confirm(
                $"Pagar {PendingText} a {_waiter} (período {PeriodText})?\nO valor sai do caixa aberto e não pode ser desfeito aqui.",
                "Realizar acerto")) return;

        WaiterSettleResult? result = null;
        await RunBusyAsync(async () => result = await _api.SettleWaiterAsync(_waiter, _fromIso, _toIso));
        if (result is null) return;

        Settled = true;
        _dialogs.Info($"Acerto realizado: {DriverSettlementRules.Money(result.Total)} para {_waiter}.", "Acerto de garçom");
        CloseRequested?.Invoke();
    }

    [RelayCommand]
    private void Print()
    {
        var lines = new List<string> { "ACERTO DE GARÇOM", _waiter, $"Período: {PeriodText}", new string('-', 32) };
        foreach (var s in Sales)
            lines.Add($"Mesa {s.TableText} {s.DayText}  venda {s.TotalText}  taxa {s.FeeText}  {s.StatusText}");
        lines.Add(new string('-', 32));
        lines.Add($"A pagar: {PendingText}");
        _print.PrintReceipt($"Acerto — {_waiter}", lines, preview: true);
    }

    [RelayCommand]
    private void Cancel() => CloseRequested?.Invoke();
}
