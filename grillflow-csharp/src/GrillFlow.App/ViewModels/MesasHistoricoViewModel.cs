using System.Collections.ObjectModel;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.App.Services;
using GrillFlow.Core;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;

namespace GrillFlow.App.ViewModels;

/// <summary>Base das telas Finalizadas/Canceladas: dia, filtros de texto, resumo e lista.</summary>
public abstract partial class MesasHistoricoViewModel<T> : ViewModelBase
{
    protected readonly GrillApiService Api;
    protected readonly IDialogService Dialogs;
    private List<T> _all = [];

    public ObservableCollection<T> Rows { get; } = new();

    protected MesasHistoricoViewModel(GrillApiService api, IDialogService dialogs)
    {
        Api = api;
        Dialogs = dialogs;
    }

    [ObservableProperty] private DateTime selectedDate = DateTime.Today;
    [ObservableProperty] private string filterIdent = "";
    [ObservableProperty] private string filterMesa = "";
    [ObservableProperty] private string filterComanda = "";
    [ObservableProperty] private string filterConsumidor = "";
    [ObservableProperty] private string summaryText = "";
    [ObservableProperty] private bool isEmpty = true;

    public abstract string Heading { get; }

    protected abstract Task<List<T>> FetchAsync(int days);
    protected abstract DateTime? DateOf(T row);
    protected abstract bool Matches(T row, string ident, string mesa, string comanda, string consumidor);
    protected abstract decimal TotalOf(T row);

    partial void OnSelectedDateChanged(DateTime value) => _ = LoadAsync();
    partial void OnFilterIdentChanged(string value) => ApplyFilter();
    partial void OnFilterMesaChanged(string value) => ApplyFilter();
    partial void OnFilterComandaChanged(string value) => ApplyFilter();
    partial void OnFilterConsumidorChanged(string value) => ApplyFilter();

    [RelayCommand]
    public async Task LoadAsync()
    {
        await RunBusyAsync(async () =>
        {
            var days = Math.Clamp((DateTime.Today - SelectedDate.Date).Days + 2, 1, 90);
            _all = await FetchAsync(days);
            ApplyFilter();
        });
        if (ErrorMessage != null)
        {
            _all = [];
            ApplyFilter();
        }
    }

    private void ApplyFilter()
    {
        var day = SelectedDate.Date;
        var list = _all
            .Where(r => DateOf(r)?.Date == day)
            .Where(r => Matches(r, FilterIdent, FilterMesa, FilterComanda, FilterConsumidor))
            .ToList();
        Rows.Clear();
        foreach (var r in list) Rows.Add(r);
        IsEmpty = list.Count == 0;
        var total = list.Sum(TotalOf);
        SummaryText = $"Dia {day:dd/MM/yyyy} | Total dos pedidos {HistoryFormat.Money(total)} | Qtde de pedidos: {list.Count}";
    }

    protected static bool Has(string? hay, string needle) => TextSearch.ContainsIgnoreDiacritics(hay, needle);
}

public sealed partial class MesasFinalizadasViewModel : MesasHistoricoViewModel<MesaSaleSummary>
{
    public MesasFinalizadasViewModel(GrillApiService api, IDialogService dialogs) : base(api, dialogs) { }

    public override string Heading => "MESAS E COMANDAS FINALIZADAS";

    protected override Task<List<MesaSaleSummary>> FetchAsync(int days) => Api.GetMesaSalesAsync(days);
    protected override DateTime? DateOf(MesaSaleSummary r) =>
        r.CreatedAt is long ms ? DateTimeOffset.FromUnixTimeMilliseconds(ms).LocalDateTime : null;
    protected override decimal TotalOf(MesaSaleSummary r) => r.Total;
    protected override bool Matches(MesaSaleSummary r, string ident, string mesa, string comanda, string consumidor) =>
        Has(r.PedidoText + " " + r.Notes, ident) && Has(r.MesaText, mesa) &&
        Has(r.ComandaText, comanda) && Has(r.Consumidor, consumidor);

    [RelayCommand]
    private async Task ViewAsync(MesaSaleSummary? sale)
    {
        if (sale is null) return;
        try
        {
            var detail = await Api.GetSaleAsync(sale.Id);
            var lines = new List<string> { sale.PedidoText, sale.DateText, "" };
            lines.AddRange(detail.Items.Select(i => i.Line));
            lines.Add("");
            lines.Add($"Itens: {sale.SubtotalText}");
            lines.Add($"Serviço: {sale.ServiceFeeText}");
            lines.Add($"Desconto: {sale.DiscountText}");
            lines.Add($"Total: {sale.TotalText}");
            if (!string.IsNullOrWhiteSpace(sale.Notes)) lines.Add(sale.Notes!);
            Dialogs.ShowReceiptPreview("Venda finalizada", lines);
        }
        catch (Exception ex)
        {
            ErrorMessage = GrillFlow.Core.Json.ApiErrorParser.ToUserMessage(ex.Message);
        }
    }
}

public sealed partial class MesasCanceladasViewModel : MesasHistoricoViewModel<CancelledTableRow>
{
    public MesasCanceladasViewModel(GrillApiService api, IDialogService dialogs) : base(api, dialogs) { }

    public override string Heading => "MESAS E COMANDAS CANCELADAS";

    protected override async Task<List<CancelledTableRow>> FetchAsync(int days) =>
        CancelledTableRow.Group(await Api.GetCancelledTableOrdersAsync(days));
    protected override DateTime? DateOf(CancelledTableRow r) =>
        r.CancelledAt is long ms ? DateTimeOffset.FromUnixTimeMilliseconds(ms).LocalDateTime : null;
    protected override decimal TotalOf(CancelledTableRow r) => r.Total;
    protected override bool Matches(CancelledTableRow r, string ident, string mesa, string comanda, string consumidor) =>
        Has(r.PedidoText + " " + r.Ident, ident) && Has(r.MesaText, mesa) &&
        string.IsNullOrWhiteSpace(comanda) && Has(r.Consumidor, consumidor);

    [RelayCommand]
    private void View(CancelledTableRow? row)
    {
        if (row is null) return;
        var lines = new List<string> { row.PedidoText, row.DateText };
        if (!string.IsNullOrWhiteSpace(row.WaiterName)) lines.Add($"Garçom: {row.WaiterName}");
        if (!string.IsNullOrEmpty(row.ReasonLine)) lines.Add(row.ReasonLine);
        lines.Add("");
        lines.AddRange(row.Lines.Select(l => $"{l.EffectiveQty}× {l.Nome} — {HistoryFormat.Money(l.LineTotal)}"));
        lines.Add("");
        lines.Add($"Total cancelado: {row.TotalText}");
        Dialogs.ShowReceiptPreview("Mesa cancelada", lines);
    }
}
