using System.Collections.ObjectModel;
using System.Globalization;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;

namespace GrillFlow.App.ViewModels;

/// <summary>Relatório de vendas recebidas por forma de pagamento, por período.</summary>
public sealed partial class MetodosPagamentoViewModel : ViewModelBase
{
    private readonly GrillApiService _api;

    public MetodosPagamentoViewModel(GrillApiService api)
    {
        _api = api;
        var pt = new CultureInfo("pt-BR");
        var today = DateTime.Today;
        fromText = new DateTime(today.Year, today.Month, 1).ToString("dd/MM/yyyy", pt);
        toText = today.ToString("dd/MM/yyyy", pt);
    }

    public ObservableCollection<PaymentLine> Rows { get; } = new();

    [ObservableProperty] private string fromText;
    [ObservableProperty] private string toText;
    [ObservableProperty] private string totalText = DriverSettlementRules.Money(0);
    [ObservableProperty] private string countText = "0 vendas";

    public bool IsEmpty => Rows.Count == 0;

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
        var report = await _api.GetPaymentsReportAsync(from, to);
        Rows.Clear();
        foreach (var r in report.Rows) Rows.Add(r);
        TotalText = DriverSettlementRules.Money(report.Total);
        CountText = report.Count == 1 ? "1 venda" : $"{report.Count} vendas";
        OnPropertyChanged(nameof(IsEmpty));
    }
}
