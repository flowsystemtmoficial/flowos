using System.Collections.ObjectModel;
using System.Globalization;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.App.Services;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;

namespace GrillFlow.App.ViewModels;

/// <summary>Ordens de compra: lista com filtros; o "+" abre o modal. Envio ao fornecedor e recebimento (gera a nota de entrada).</summary>
public sealed partial class OrdemCompraViewModel : ViewModelBase
{
    private const string AllSuppliers = "Todos";
    private static readonly CultureInfo PtBr = new("pt-BR");

    private readonly GrillApiService _api;
    private readonly IDialogService _dialogs;
    private List<Supplier> _suppliers = new();
    private List<Ingredient> _ingredients = new();
    private List<PurchaseOrder> _all = new();

    public OrdemCompraViewModel(GrillApiService api, IDialogService dialogs)
    {
        _api = api;
        _dialogs = dialogs;
        var today = DateTime.Today;
        fromText = today.AddDays(-29).ToString("dd/MM/yyyy", PtBr);
        toText = today.ToString("dd/MM/yyyy", PtBr);
        SupplierFilterOptions.Add(AllSuppliers);
    }

    public ObservableCollection<PurchaseOrder> Orders { get; } = new();
    public ObservableCollection<string> SupplierFilterOptions { get; } = new();
    public IReadOnlyList<string> StatusOptions { get; } = ["Todos", "Rascunho", "Enviada", "Recebida", "Cancelada"];

    [ObservableProperty] private string fromText;
    [ObservableProperty] private string toText;
    [ObservableProperty] private string selectedStatus = "Todos";
    [ObservableProperty] private string selectedSupplierFilter = AllSuppliers;

    public bool IsEmpty => Orders.Count == 0;

    [RelayCommand]
    private async Task LoadAsync() => await RunBusyAsync(async () =>
    {
        await LoadLookupsAsync();
        SupplierFilterOptions.Clear();
        SupplierFilterOptions.Add(AllSuppliers);
        foreach (var s in _suppliers) SupplierFilterOptions.Add(s.Name);
        SelectedSupplierFilter = AllSuppliers;
        await ReloadAsync();
    });

    private async Task LoadLookupsAsync()
    {
        _suppliers = (await _api.GetSuppliersAsync()).GroupBy(s => s.Name, StringComparer.OrdinalIgnoreCase).Select(g => g.First()).ToList();
        _ingredients = (await _api.GetIngredientsAsync()).ToList();
    }

    [RelayCommand]
    private async Task SearchAsync() => await RunBusyAsync(ReloadAsync);

    private async Task ReloadAsync()
    {
        if (DriverSettlementRules.ValidateRange(FromText, ToText, out var from, out var to) is { } error)
        {
            ErrorMessage = error;
            return;
        }
        var status = SelectedStatus == "Todos" ? null : SelectedStatus.ToLowerInvariant();
        _all = (await _api.GetPurchaseOrdersAsync(from, to, status)).ToList();
        ApplyFilter();
    }

    private void ApplyFilter()
    {
        var supplier = SelectedSupplierFilter is { } s && s != AllSuppliers ? s : null;
        var shown = _all.Where(o => supplier is null || string.Equals(o.SupplierName, supplier, StringComparison.CurrentCultureIgnoreCase));
        Orders.Clear();
        foreach (var o in shown) Orders.Add(o);
        OnPropertyChanged(nameof(IsEmpty));
    }

    [RelayCommand]
    private async Task NewAsync() => await OpenEditorAsync(null);

    [RelayCommand]
    private async Task EditAsync(PurchaseOrder? order)
    {
        if (order is null || !order.CanEdit) return;
        await OpenEditorAsync(order);
    }

    private async Task OpenEditorAsync(PurchaseOrder? order)
    {
        ErrorMessage = null;
        PurchaseOrderDetail? detail = null;
        await RunBusyAsync(async () =>
        {
            await LoadLookupsAsync();
            if (order != null) detail = await _api.GetPurchaseOrderAsync(order.Id);
        });
        if (ErrorMessage is not null) return;

        var result = _dialogs.EditPurchaseOrder(_suppliers, _ingredients, order, detail);
        if (result is null) return;

        var items = result.Items.Select(l => (object)new { ingredientId = l.IngredientId, quantity = l.Quantity, unitCost = l.UnitCost }).ToList();
        var id = order?.Id;
        await RunBusyAsync(async () =>
        {
            await _api.SavePurchaseOrderAsync(new { id, supplierId = result.SupplierId, expectedDate = result.ExpectedDateIso, notes = result.Notes, items });
            await ReloadAsync();
        });
    }

    [RelayCommand]
    private async Task SendAsync(PurchaseOrder? order)
    {
        if (order is null || !order.CanSend) return;
        if (!_dialogs.Confirm($"Marcar a {order.Title} ({order.TotalText}) como enviada ao fornecedor?\nDepois de enviada ela não pode mais ser editada.", "Enviar ordem")) return;
        await RunBusyAsync(async () =>
        {
            await _api.SendPurchaseOrderAsync(order.Id);
            await ReloadAsync();
        });
    }

    [RelayCommand]
    private async Task ReceiveAsync(PurchaseOrder? order)
    {
        if (order is null || !order.CanReceive) return;
        if (!_dialogs.Confirm(
                $"Receber a {order.Title} inteira ({order.TotalText})?\nIsso lança uma nota de entrada: o estoque aumenta e o custo médio dos ingredientes é atualizado.",
                "Receber ordem")) return;
        await RunBusyAsync(async () =>
        {
            await _api.ReceivePurchaseOrderAsync(order.Id);
            await ReloadAsync();
        });
    }

    [RelayCommand]
    private async Task CancelOrderAsync(PurchaseOrder? order)
    {
        if (order is null || !order.CanCancel) return;
        if (!_dialogs.Confirm($"Cancelar a {order.Title}?", "Cancelar ordem")) return;
        await RunBusyAsync(async () =>
        {
            await _api.CancelPurchaseOrderAsync(order.Id);
            await ReloadAsync();
        });
    }

    [RelayCommand]
    private async Task ViewItemsAsync(PurchaseOrder? order)
    {
        if (order is null) return;
        try
        {
            var d = await _api.GetPurchaseOrderAsync(order.Id);
            _dialogs.Info(d.Items.Count == 0 ? "Sem itens." : string.Join("\n", d.Items.Select(i => i.Line)), order.Title);
        }
        catch (Exception ex)
        {
            ErrorMessage = ex.Message;
        }
    }
}
