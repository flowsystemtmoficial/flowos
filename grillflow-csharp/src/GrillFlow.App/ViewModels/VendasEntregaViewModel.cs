using System.Collections.ObjectModel;
using System.Globalization;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;

namespace GrillFlow.App.ViewModels;

/// <summary>Vendas por área de entrega: período, turno e origem (entrega/retirada), com barras de percentual.</summary>
public sealed partial class VendasEntregaViewModel : ViewModelBase
{
    private readonly GrillApiService _api;

    public VendasEntregaViewModel(GrillApiService api)
    {
        _api = api;
        var pt = new CultureInfo("pt-BR");
        var today = DateTime.Today;
        fromText = new DateTime(today.Year, today.Month, 1).ToString("dd/MM/yyyy", pt);
        toText = today.ToString("dd/MM/yyyy", pt);
        selectedTurn = Turns[0];
    }

    public ObservableCollection<DeliveryAreaRow> Rows { get; } = new();

    public IReadOnlyList<TurnOption> Turns { get; } =
    [
        new("", "O dia todo"), new("manha", "Manhã"), new("almoco", "Almoço"), new("jantar", "Jantar"),
    ];

    [ObservableProperty] private string fromText;
    [ObservableProperty] private string toText;
    [ObservableProperty] private TurnOption selectedTurn;
    [ObservableProperty] private bool includeDelivery = true;
    [ObservableProperty] private bool includePickup = true;
    [ObservableProperty] private bool ignoreCancelled = true;
    [ObservableProperty] private string totalText = DriverSettlementRules.Money(0);
    [ObservableProperty] private string ordersText = "0";

    public bool IsEmpty => Rows.Count == 0;

    /// <summary>Origens marcadas no formato do servidor; vazio = as duas.</summary>
    private string OriginsFilter() => IncludeDelivery && IncludePickup ? ""
        : IncludeDelivery ? "entrega" : "retirada";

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
        if (!IncludeDelivery && !IncludePickup)
        {
            ErrorMessage = "Marque ao menos uma origem (Entrega ou Retirada).";
            return;
        }
        var report = await _api.GetDeliveryAreasReportAsync(from, to, OriginsFilter(), SelectedTurn.Code, IgnoreCancelled);
        Rows.Clear();
        foreach (var r in report.Rows) Rows.Add(r);
        TotalText = DriverSettlementRules.Money(report.Total);
        OrdersText = report.Orders.ToString(CultureInfo.InvariantCulture);
        OnPropertyChanged(nameof(IsEmpty));
    }
}
