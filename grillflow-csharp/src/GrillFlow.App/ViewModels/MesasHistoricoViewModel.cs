using System.Collections.ObjectModel;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.App.Services;
using GrillFlow.Core;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;

namespace GrillFlow.App.ViewModels;

/// <summary>Opção do filtro de turno; Id nulo = todos.</summary>
public sealed record ShiftOption(string? Id, string Label);

/// <summary>Base das telas Finalizadas/Canceladas: dia, filtros de texto, resumo e lista.</summary>
public abstract partial class MesasHistoricoViewModel<T> : ViewModelBase where T : IHistoryRow
{
    protected readonly GrillApiService Api;
    protected readonly IDialogService Dialogs;
    private List<T> _all = [];

    public ObservableCollection<T> Rows { get; } = new();
    public ObservableCollection<ShiftOption> Shifts { get; } = new();

    protected MesasHistoricoViewModel(GrillApiService api, IDialogService dialogs)
    {
        Api = api;
        Dialogs = dialogs;
    }

    [ObservableProperty] private DateTime selectedDate = HistoryFormat.CurrentBusinessDay();
    [ObservableProperty] private ShiftOption? selectedShift;
    [ObservableProperty] private string filterIdent = "";
    [ObservableProperty] private string filterMesa = "";
    [ObservableProperty] private string filterComanda = "";
    [ObservableProperty] private string filterConsumidor = "";
    [ObservableProperty] private string summaryText = "";
    [ObservableProperty] private bool isEmpty = true;

    public abstract string Heading { get; }
    public abstract string DateHeader { get; }
    public abstract string Col2Header { get; }
    public abstract string Col3Header { get; }
    /// <summary>Acréscimo, desconto e serviço (sempre zero nas canceladas).</summary>
    public virtual bool ShowValueColumns => true;

    protected abstract Task<List<T>> FetchAsync(DateTime businessDate);
    protected abstract bool Matches(T row, string ident, string mesa, string comanda, string consumidor);
    protected abstract decimal TotalOf(T row);

    partial void OnSelectedDateChanged(DateTime value) => _ = LoadAsync();
    partial void OnSelectedShiftChanged(ShiftOption? value) => ApplyFilter();
    partial void OnFilterIdentChanged(string value) => ApplyFilter();
    partial void OnFilterMesaChanged(string value) => ApplyFilter();
    partial void OnFilterComandaChanged(string value) => ApplyFilter();
    partial void OnFilterConsumidorChanged(string value) => ApplyFilter();

    [RelayCommand]
    public async Task LoadAsync()
    {
        await RunBusyAsync(async () =>
        {
            _all = await FetchAsync(SelectedDate.Date);
            RebuildShifts();
            ApplyFilter();
        });
        if (ErrorMessage != null)
        {
            _all = [];
            RebuildShifts();
            ApplyFilter();
        }
    }

    /// <summary>Turnos (caixas) que têm registro no dia; mantém o escolhido se ainda existir.</summary>
    private void RebuildShifts()
    {
        var keep = SelectedShift?.Id;
        Shifts.Clear();
        Shifts.Add(new ShiftOption(null, "Todos os turnos"));
        foreach (var r in _all.Where(r => r.ShiftId != null).DistinctBy(r => r.ShiftId).OrderBy(r => r.ShiftLabel))
            Shifts.Add(new ShiftOption(r.ShiftId, r.ShiftLabel));
        SelectedShift = Shifts.FirstOrDefault(s => s.Id == keep) ?? Shifts[0];
    }

    private void ApplyFilter()
    {
        var day = SelectedDate.Date;
        var shift = SelectedShift?.Id;
        var list = _all
            .Where(r => shift == null || r.ShiftId == shift)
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
    public override string DateHeader => "DATA DA VENDA";
    public override string Col2Header => "GARÇOM";
    public override string Col3Header => "PAGAMENTO";

    protected override Task<List<MesaSaleSummary>> FetchAsync(DateTime businessDate) => Api.GetMesaSalesAsync(businessDate);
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
            var lines = new List<string>
            {
                sale.PedidoText, sale.DateText, $"Garçom: {sale.Col2Text}", $"Pagamento: {sale.Col3Text}", "",
            };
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
    public override string DateHeader => "CANCELADA EM";
    public override string Col2Header => "MOTIVO";
    public override string Col3Header => "CANCELADA POR";
    public override bool ShowValueColumns => false;

    protected override async Task<List<CancelledTableRow>> FetchAsync(DateTime businessDate) =>
        CancelledTableRow.Group(await Api.GetCancelledTableOrdersAsync(businessDate));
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
        lines.Add($"Motivo: {row.Col2Text}");
        lines.Add($"Cancelada por: {row.Col3Text}");
        lines.Add("");
        lines.AddRange(row.Lines.Select(l => $"{l.EffectiveQty}× {l.Nome} — {HistoryFormat.Money(l.LineTotal)}"));
        lines.Add("");
        lines.Add($"Total cancelado: {row.TotalText}");
        Dialogs.ShowReceiptPreview("Mesa cancelada", lines);
    }
}
