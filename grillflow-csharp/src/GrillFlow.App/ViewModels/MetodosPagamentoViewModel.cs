using System.Collections.ObjectModel;
using System.Globalization;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;

namespace GrillFlow.App.ViewModels;

/// <summary>Opção do filtro de turno ("O dia todo", Manhã, Almoço, Jantar).</summary>
public sealed record TurnOption(string Code, string Label);

/// <summary>Vendas por forma de pagamento: período, turno e origem, com barras de percentual.</summary>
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
        selectedTurn = Turns[0];
    }

    public ObservableCollection<PaymentLine> Rows { get; } = new();

    public IReadOnlyList<TurnOption> Turns { get; } =
    [
        new("", "O dia todo"), new("manha", "Manhã"), new("almoco", "Almoço"), new("jantar", "Jantar"),
    ];

    [ObservableProperty] private string fromText;
    [ObservableProperty] private string toText;
    [ObservableProperty] private TurnOption selectedTurn;
    [ObservableProperty] private bool includeDelivery = true;
    [ObservableProperty] private bool includeCounter = true;
    [ObservableProperty] private bool includeTable = true;
    [ObservableProperty] private bool includeFicha = true;
    [ObservableProperty] private bool ignoreCancelled = true;
    [ObservableProperty] private string totalText = DriverSettlementRules.Money(0);
    [ObservableProperty] private string paymentsCountText = "0";
    [ObservableProperty] private string salesFooterText = "";

    public bool IsEmpty => Rows.Count == 0;

    /// <summary>Origens marcadas no formato do servidor; vazio = todas (também quando nenhuma ou todas estão marcadas).</summary>
    private string OriginsFilter()
    {
        var list = new List<string>();
        if (IncludeDelivery) list.Add("entrega");
        if (IncludeCounter) list.Add("retirada");
        if (IncludeTable) list.Add("salao");
        if (IncludeFicha) list.Add("ficha");
        return list.Count == 4 ? "" : string.Join(",", list);
    }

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
        if (!IncludeDelivery && !IncludeCounter && !IncludeTable && !IncludeFicha)
        {
            ErrorMessage = "Marque ao menos uma origem (Entrega, Salão, Retirada ou Ficha).";
            return;
        }
        var report = await _api.GetPaymentsReportAsync(from, to, OriginsFilter(), SelectedTurn.Code, IgnoreCancelled);
        Rows.Clear();
        foreach (var r in report.Rows) Rows.Add(r);
        TotalText = DriverSettlementRules.Money(report.Total);
        PaymentsCountText = report.Count.ToString(CultureInfo.InvariantCulture);
        SalesFooterText = $"Totais das vendas: {DriverSettlementRules.Money(report.SalesTotal)} " +
                          $"({report.SalesCount} {(report.SalesCount == 1 ? "pedido" : "pedidos")})";
        OnPropertyChanged(nameof(IsEmpty));
    }
}
