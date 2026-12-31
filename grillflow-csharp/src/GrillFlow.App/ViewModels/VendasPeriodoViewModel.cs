using System.Collections.ObjectModel;
using System.Globalization;
using System.IO;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.App.Services;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;

namespace GrillFlow.App.ViewModels;

/// <summary>Uma linha da grade de pedidos, já formatada para a tela.</summary>
public sealed record SalesPeriodRow(SalesPeriodOrder Order)
{
    public string Number => Order.Number;
    public string SoldAtText => SalesPeriodRules.SoldAtText(Order.SoldAt);
    public string Consumer => Order.Consumer;
    public string Payment => Order.Payment;
    public string Shift => Order.Shift;
    public string ItemsText => Order.Items == 0 ? "" : Order.Items.ToString(CultureInfo.InvariantCulture);
    public string DeliveryText => SalesPeriodRules.MoneyOrBlank(Order.Delivery);
    public string SurchargeText => SalesPeriodRules.MoneyOrBlank(Order.Surcharge);
    public string DiscountText => SalesPeriodRules.MoneyOrBlank(Order.Discount);
    public string ServiceText => SalesPeriodRules.MoneyOrBlank(Order.Service);
    public string TotalText => DriverSettlementRules.Money(Order.Total);
    public bool IsCancelled => Order.IsCancelled;
}

/// <summary>Linha "rótulo / valor" dos painéis de indicadores.</summary>
public sealed record IndicatorRow(string Label, string Value);

/// <summary>Linha dos quadros de canal (Canal / Qtde / Valor).</summary>
public sealed record ChannelRow(string Channel, string Count, string Value);

/// <summary>Opção de combo (valor enviado ao servidor + texto exibido).</summary>
public sealed record FilterOption(string Value, string Label);

/// <summary>Tela "Vendas por período": filtros, indicadores, canais e grade de pedidos.</summary>
public sealed partial class VendasPeriodoViewModel : ViewModelBase
{
    private readonly GrillApiService _api;
    private readonly IDialogService _dialogs;
    private List<SalesPeriodOrder> _lastOrders = new();
    private string _lastPeriod = "";

    public VendasPeriodoViewModel(GrillApiService api, IDialogService dialogs)
    {
        _api = api;
        _dialogs = dialogs;
        var pt = new CultureInfo("pt-BR");
        var today = DateTime.Today;
        fromText = today.AddDays(-6).ToString("dd/MM/yyyy", pt);
        toText = today.ToString("dd/MM/yyyy", pt);

        TurnOptions.Add(new FilterOption("", "O dia todo"));
        selectedTurn = TurnOptions[0];
        ChannelOptions.Add(new FilterOption("", "Todos"));
        selectedChannel = ChannelOptions[0];
    }

    public ObservableCollection<FilterOption> TurnOptions { get; } = new();
    public ObservableCollection<FilterOption> ChannelOptions { get; } = new();
    public ObservableCollection<SalesPeriodRow> Orders { get; } = new();
    public ObservableCollection<IndicatorRow> LeftIndicators { get; } = new();
    public ObservableCollection<IndicatorRow> MiddleIndicators { get; } = new();
    public ObservableCollection<IndicatorRow> RightIndicators { get; } = new();
    public ObservableCollection<IndicatorRow> OriginCounts { get; } = new();
    public ObservableCollection<ChannelRow> ChannelsLeft { get; } = new();
    public ObservableCollection<ChannelRow> ChannelsRight { get; } = new();

    [ObservableProperty] private string fromText;
    [ObservableProperty] private string toText;
    [ObservableProperty] private FilterOption selectedTurn;
    [ObservableProperty] private FilterOption selectedChannel;
    [ObservableProperty] private bool includeDelivery = true;
    [ObservableProperty] private bool includePickup = true;
    [ObservableProperty] private bool includeHall = true;
    [ObservableProperty] private bool includeFicha = true;
    [ObservableProperty] private bool hasSearched;

    public bool IsEmpty => HasSearched && Orders.Count == 0;
    public bool HasChannels => ChannelsLeft.Count + ChannelsRight.Count > 0;

    [RelayCommand]
    private async Task LoadAsync()
    {
        await RunBusyAsync(async () =>
        {
            if (ChannelOptions.Count == 1)
            {
                try
                {
                    foreach (var c in (await _api.GetSalesChannelsAsync()).Where(c => c.Active))
                        ChannelOptions.Add(new FilterOption(c.Name, c.Name));
                }
                catch { /* o filtro de canal é opcional: sem lista, fica só "Todos" */ }
            }
            if (TurnOptions.Count == 1)
            {
                try
                {
                    foreach (var t in await _api.GetShiftsAsync())
                        TurnOptions.Add(new FilterOption(t.Name, t.Name));
                    TurnOptions.Add(new FilterOption(SalesPeriodRules.NoShift, SalesPeriodRules.NoShift));
                }
                catch { /* o filtro de turno é opcional: sem lista, fica só "O dia todo" */ }
            }
            await SearchCoreAsync();
        });
    }

    [RelayCommand]
    private async Task SearchAsync() => await RunBusyAsync(SearchCoreAsync);

    private async Task SearchCoreAsync()
    {
        // Busca que falha não pode deixar o resultado anterior na tela nem no CSV.
        ClearResults();

        if (!IncludeDelivery && !IncludePickup && !IncludeHall && !IncludeFicha)
        {
            ErrorMessage = "Marque pelo menos uma origem.";
            return;
        }

        if (DriverSettlementRules.ValidateRange(FromText, ToText, out var from, out var to) is { } error)
        {
            ErrorMessage = error;
            return;
        }

        var report = await _api.GetSalesPeriodReportAsync(from, to,
            SalesPeriodRules.OriginsArg(IncludeDelivery, IncludePickup, IncludeHall, IncludeFicha),
            SelectedChannel?.Value ?? "", SelectedTurn?.Value ?? "");

        _lastOrders = report.Orders;
        _lastPeriod = $"{from}-a-{to}";
        foreach (var o in report.Orders) Orders.Add(new SalesPeriodRow(o));
        FillIndicators(report.Summary);
        HasSearched = true;
        OnPropertyChanged(nameof(IsEmpty));
    }

    private void ClearResults()
    {
        _lastOrders = new();
        Orders.Clear();
        HasSearched = false;
        OnPropertyChanged(nameof(IsEmpty));
    }

    private static string M(decimal v) => DriverSettlementRules.Money(v);

    private void FillIndicators(SalesPeriodSummary s)
    {
        Replace(LeftIndicators,
            new IndicatorRow("Qtde total de pedidos", s.Count.ToString(CultureInfo.InvariantCulture)),
            new IndicatorRow("Qtde de pedidos cancelados", s.CancelledCount.ToString(CultureInfo.InvariantCulture)),
            new IndicatorRow("Total dos pedidos", M(s.Total)),
            new IndicatorRow("Total dos pedidos cancelados", M(s.CancelledTotal)),
            new IndicatorRow("Ticket médio - Entrega", M(s.TicketDelivery)),
            new IndicatorRow("Ticket médio - Balcão", M(s.TicketCounter)),
            new IndicatorRow("Ticket médio - Mesa", M(s.TicketTable)),
            new IndicatorRow("Ticket médio - Ficha", M(s.TicketFicha)));
        Replace(MiddleIndicators,
            new IndicatorRow("Total dos itens", s.Items.ToString(CultureInfo.InvariantCulture)),
            new IndicatorRow("Total das taxas de entrega", M(s.DeliveryFees)),
            new IndicatorRow("Total das taxas de serviço", M(s.ServiceFees)),
            new IndicatorRow("Total de acréscimos", M(s.Surcharges)),
            new IndicatorRow("Total de descontos", M(s.Discounts)));
        Replace(RightIndicators,
            new IndicatorRow("Quantidade de cupons emitidos", s.CouponsIssued.ToString(CultureInfo.InvariantCulture)));
        Replace(OriginCounts,
            new IndicatorRow("Qtde Entrega", s.CountDelivery.ToString(CultureInfo.InvariantCulture)),
            new IndicatorRow("Qtde Balcão", s.CountCounter.ToString(CultureInfo.InvariantCulture)),
            new IndicatorRow("Qtde Ficha", s.CountFicha.ToString(CultureInfo.InvariantCulture)),
            new IndicatorRow("Qtde Salão / Mesas atendidas", s.CountTable.ToString(CultureInfo.InvariantCulture)));

        ChannelsLeft.Clear();
        ChannelsRight.Clear();
        for (var i = 0; i < s.Channels.Count; i++)
        {
            var c = s.Channels[i];
            (i % 2 == 0 ? ChannelsLeft : ChannelsRight).Add(
                new ChannelRow(c.Channel, c.Count.ToString(CultureInfo.InvariantCulture), M(c.Total)));
        }
        OnPropertyChanged(nameof(HasChannels));
    }

    private static void Replace(ObservableCollection<IndicatorRow> target, params IndicatorRow[] rows)
    {
        target.Clear();
        foreach (var r in rows) target.Add(r);
    }

    [RelayCommand]
    private async Task ViewOrderAsync(SalesPeriodRow? row)
    {
        if (row is null) return;
        await RunBusyAsync(async () =>
        {
            SaleDetail? detail = null;
            if (row.Order.ItemList is { } items) detail = new SaleDetail { Items = items };
            else
            {
                try { detail = await _api.GetSaleAsync(row.Order.Id); }
                catch { /* sem itens: o resumo do pedido ainda abre */ }
            }
            _dialogs.ShowReceiptPreview($"Pedido {row.Order.Number}", SalesPeriodRules.DetailLines(row.Order, detail));
        });
    }

    [RelayCommand]
    private void Export()
    {
        if (_lastOrders.Count == 0)
        {
            _dialogs.Info("Não há pedidos para exportar. Faça uma busca primeiro.");
            return;
        }
        var dialog = new Microsoft.Win32.SaveFileDialog
        {
            Title = "Exportar vendas por período",
            Filter = "CSV (*.csv)|*.csv",
            FileName = $"vendas-por-periodo-{_lastPeriod}.csv",
        };
        if (dialog.ShowDialog() != true) return;
        try
        {
            File.WriteAllText(dialog.FileName, SalesPeriodRules.ToCsv(_lastOrders), new System.Text.UTF8Encoding(true));
        }
        catch (Exception ex)
        {
            ErrorMessage = $"Não foi possível salvar o arquivo: {ex.Message}";
        }
    }
}
