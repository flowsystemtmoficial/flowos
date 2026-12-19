using System.Collections.ObjectModel;
using System.Globalization;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.App.Services;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;

namespace GrillFlow.App.ViewModels;

/// <summary>Ordens de compra: rascunho, envio ao fornecedor e recebimento (gera a nota de entrada).</summary>
public sealed partial class OrdemCompraViewModel : ViewModelBase
{
    private static readonly CultureInfo PtBr = new("pt-BR");

    private readonly GrillApiService _api;
    private readonly IDialogService _dialogs;
    private Dictionary<string, Supplier> _suppliers = new(StringComparer.OrdinalIgnoreCase);

    public OrdemCompraViewModel(GrillApiService api, IDialogService dialogs)
    {
        _api = api;
        _dialogs = dialogs;
        var today = DateTime.Today;
        fromText = today.AddDays(-29).ToString("dd/MM/yyyy", PtBr);
        toText = today.ToString("dd/MM/yyyy", PtBr);
        Lines.CollectionChanged += (_, _) => OnPropertyChanged(nameof(OrderTotalText));
    }

    public ObservableCollection<PurchaseOrder> Orders { get; } = new();
    public ObservableCollection<EntryLineVm> Lines { get; } = new();
    public ObservableCollection<Ingredient> IngredientOptions { get; } = new();
    public ObservableCollection<string> SupplierOptions { get; } = new();
    public IReadOnlyList<string> StatusOptions { get; } = ["Todas", "Rascunho", "Enviada", "Recebida", "Cancelada"];

    [ObservableProperty]
    [NotifyPropertyChangedFor(nameof(IsEditing), nameof(FormTitle), nameof(SaveLabel))]
    private PurchaseOrder? editing;

    [ObservableProperty] private string? selectedSupplier;
    [ObservableProperty] private string expectedText = "";
    [ObservableProperty] private string notesText = "";
    [ObservableProperty] private Ingredient? ingredientToAdd;
    [ObservableProperty] private string quantityToAdd = "";
    [ObservableProperty] private string costToAdd = "";

    [ObservableProperty] private string fromText;
    [ObservableProperty] private string toText;
    [ObservableProperty] private string selectedStatus = "Todas";

    public bool IsEditing => Editing != null;
    public string FormTitle => IsEditing ? $"Editando a ordem #{Editing!.Number}" : "Nova ordem de compra";
    public string SaveLabel => IsEditing ? "Salvar rascunho" : "Criar rascunho";
    public string OrderTotalText => DriverSettlementRules.Money(Lines.Sum(l => l.Total));
    public bool IsEmpty => Orders.Count == 0;

    [RelayCommand]
    private async Task LoadAsync() => await RunBusyAsync(async () =>
    {
        var suppliers = await _api.GetSuppliersAsync();
        _suppliers = suppliers.GroupBy(s => s.Name, StringComparer.OrdinalIgnoreCase)
            .ToDictionary(g => g.Key, g => g.First(), StringComparer.OrdinalIgnoreCase);
        SupplierOptions.Clear();
        foreach (var s in suppliers) SupplierOptions.Add(s.Name);
        IngredientOptions.Clear();
        foreach (var i in await _api.GetIngredientsAsync()) IngredientOptions.Add(i);
        await ReloadAsync();
    });

    [RelayCommand]
    private async Task SearchAsync() => await RunBusyAsync(ReloadAsync);

    private async Task ReloadAsync()
    {
        if (DriverSettlementRules.ValidateRange(FromText, ToText, out var from, out var to) is { } error)
        {
            ErrorMessage = error;
            return;
        }
        var status = SelectedStatus == "Todas" ? null : SelectedStatus.ToLowerInvariant();
        var list = await _api.GetPurchaseOrdersAsync(from, to, status);
        Orders.Clear();
        foreach (var o in list) Orders.Add(o);
        OnPropertyChanged(nameof(IsEmpty));
    }

    private void ResetForm()
    {
        Editing = null;
        SelectedSupplier = null;
        ExpectedText = NotesText = QuantityToAdd = CostToAdd = "";
        IngredientToAdd = null;
        Lines.Clear();
    }

    [RelayCommand]
    private void CancelEdit()
    {
        ErrorMessage = null;
        ResetForm();
    }

    [RelayCommand]
    private void AddLine()
    {
        if (IngredientToAdd is null) { ErrorMessage = "Escolha o ingrediente."; return; }
        if (!IngredientRules.TryParseQty(QuantityToAdd, out var qty) || qty <= 0) { ErrorMessage = "Informe a quantidade."; return; }
        decimal cost = 0;
        if (!string.IsNullOrWhiteSpace(CostToAdd) && !IngredientRules.TryParseQty(CostToAdd, out cost))
        { ErrorMessage = "Custo unitário inválido."; return; }
        if (Lines.Any(l => l.Ingredient.Id == IngredientToAdd.Id)) { ErrorMessage = "Este ingrediente já está na ordem."; return; }
        ErrorMessage = null;
        Lines.Add(new EntryLineVm(IngredientToAdd, qty, cost));
        IngredientToAdd = null;
        QuantityToAdd = CostToAdd = "";
    }

    [RelayCommand]
    private void RemoveLine(EntryLineVm? line)
    {
        if (line != null) Lines.Remove(line);
    }

    [RelayCommand]
    private async Task EditAsync(PurchaseOrder? order)
    {
        if (order is null || !order.CanEdit) return;
        await RunBusyAsync(async () =>
        {
            var d = await _api.GetPurchaseOrderAsync(order.Id);
            ResetForm();
            Editing = order;
            SelectedSupplier = SupplierOptions.FirstOrDefault(s => string.Equals(s, d.SupplierName, StringComparison.OrdinalIgnoreCase));
            ExpectedText = string.IsNullOrWhiteSpace(d.ExpectedDate) ? "" : DriverSettlementRules.DayToBr(d.ExpectedDate);
            NotesText = d.Notes ?? "";
            foreach (var it in d.Items)
            {
                var ing = IngredientOptions.FirstOrDefault(i => i.Id == it.IngredientId);
                if (ing != null) Lines.Add(new EntryLineVm(ing, it.Quantity, it.UnitCost));
            }
        });
    }

    [RelayCommand]
    private async Task SaveAsync()
    {
        if (SelectedSupplier is null || !_suppliers.TryGetValue(SelectedSupplier, out var supplier))
        { ErrorMessage = "Escolha o fornecedor."; return; }
        if (Lines.Count == 0) { ErrorMessage = "Inclua ao menos um item na ordem."; return; }
        string? expected = null;
        if (!string.IsNullOrWhiteSpace(ExpectedText))
        {
            if (!DriverSettlementRules.TryBrToIso(ExpectedText, out var iso)) { ErrorMessage = "Previsão de entrega inválida (use dd/mm/aaaa)."; return; }
            expected = iso;
        }
        var items = Lines.Select(l => (object)new { ingredientId = l.Ingredient.Id, quantity = l.Quantity, unitCost = l.UnitCost }).ToList();
        var id = Editing?.Id;
        var notes = NotesText.Trim();

        await RunBusyAsync(async () =>
        {
            await _api.SavePurchaseOrderAsync(new { id, supplierId = supplier.Id, expectedDate = expected, notes, items });
            await ReloadAsync();
        });
        if (ErrorMessage is null) ResetForm();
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
        if (Editing?.Id == order.Id) ResetForm();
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
