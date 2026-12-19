using System.Collections.ObjectModel;
using System.Globalization;
using System.IO;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.App.Services;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;

namespace GrillFlow.App.ViewModels;

/// <summary>Item digitado numa nota/ordem (ingrediente, quantidade e custo unitário da compra). Usado também em Ordem de compra.</summary>
public sealed partial class EntryLineVm : ObservableObject
{
    public EntryLineVm(Ingredient ingredient, decimal quantity, decimal unitCost)
    {
        Ingredient = ingredient;
        this.quantity = quantity;
        this.unitCost = unitCost;
    }

    public Ingredient Ingredient { get; }
    public string Name => Ingredient.Name;
    public string Unit => Ingredient.Unit;
    [ObservableProperty] private decimal quantity;
    [ObservableProperty] private decimal unitCost;
    public string Text => $"{IngredientRules.Qty(Quantity)} {Unit} x {DriverSettlementRules.Money(UnitCost)}";
    public decimal Total => Quantity * UnitCost;
    public string TotalText => DriverSettlementRules.Money(Total);
}

/// <summary>Notas de entrada: lista com filtros; o "+" abre o cadastro manual ou a importação de NF-e (XML).</summary>
public sealed partial class NotasEntradaViewModel : ViewModelBase
{
    private const string AllSuppliers = "(todos)";
    private static readonly CultureInfo PtBr = new("pt-BR");

    private readonly GrillApiService _api;
    private readonly IDialogService _dialogs;
    private List<Supplier> _suppliers = new();
    private List<Ingredient> _ingredients = new();
    private List<StockEntry> _all = new();

    public NotasEntradaViewModel(GrillApiService api, IDialogService dialogs)
    {
        _api = api;
        _dialogs = dialogs;
        var today = DateTime.Today;
        toText = today.ToString("dd/MM/yyyy", PtBr);
        fromText = today.AddDays(-29).ToString("dd/MM/yyyy", PtBr);
        SupplierFilterOptions.Add(AllSuppliers);
    }

    /// <summary>Notas exibidas (já filtradas por número e fornecedor).</summary>
    public ObservableCollection<StockEntry> Entries { get; } = new();
    public ObservableCollection<string> SupplierFilterOptions { get; } = new();

    [ObservableProperty] private string fromText;
    [ObservableProperty] private string toText;
    [ObservableProperty] private string numberFilter = "";
    [ObservableProperty] private string selectedSupplierFilter = AllSuppliers;

    public bool IsEmpty => Entries.Count == 0;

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
        _suppliers = (await _api.GetSuppliersAsync()).ToList();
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
        _all = (await _api.GetStockEntriesAsync(from, to)).ToList();
        ApplyFilter();
    }

    private void ApplyFilter()
    {
        var number = NumberFilter.Trim();
        var supplier = SelectedSupplierFilter is { } s && s != AllSuppliers ? s : null;
        var shown = _all.Where(e =>
            (number.Length == 0 || (e.Number ?? "").Contains(number, StringComparison.CurrentCultureIgnoreCase)) &&
            (supplier is null || string.Equals(e.SupplierName, supplier, StringComparison.CurrentCultureIgnoreCase)));
        Entries.Clear();
        foreach (var e in shown) Entries.Add(e);
        OnPropertyChanged(nameof(IsEmpty));
    }

    [RelayCommand]
    private async Task NewManualAsync() => await OpenEditorAsync(null);

    [RelayCommand]
    private async Task ImportAsync()
    {
        var path = _dialogs.PickNfeFile();
        if (path is null) return;
        NfeData nfe;
        try
        {
            nfe = NfeXmlReader.Parse(await File.ReadAllTextAsync(path));
        }
        catch (Exception ex) when (ex is FormatException or IOException or UnauthorizedAccessException)
        {
            ErrorMessage = ex.Message;
            return;
        }
        await OpenEditorAsync(nfe);
    }

    private async Task OpenEditorAsync(NfeData? import)
    {
        ErrorMessage = null;
        await RunBusyAsync(LoadLookupsAsync);
        if (ErrorMessage is not null) return;

        var result = _dialogs.EditStockEntry(_suppliers, _ingredients, import);
        if (result is null) return;

        var items = result.Items.Select(l => (object)new { ingredientId = l.IngredientId, quantity = l.Quantity, unitCost = l.UnitCost }).ToList();
        var total = DriverSettlementRules.Money(result.Items.Sum(l => l.Quantity * l.UnitCost));
        await RunBusyAsync(async () =>
        {
            await _api.CreateStockEntryAsync(new
            {
                number = result.Number,
                supplierId = result.SupplierId,
                issueDate = result.IssueDate,
                notes = result.Notes,
                items,
            });
            await ReloadAsync();
        });
        if (ErrorMessage is null)
            _dialogs.Info($"Nota lançada ({total}). O estoque e o custo médio foram atualizados.", "Notas de entrada");
    }

    [RelayCommand]
    private async Task ViewItemsAsync(StockEntry? entry)
    {
        if (entry is null) return;
        try
        {
            var items = await _api.GetStockEntryItemsAsync(entry.Id);
            _dialogs.Info(items.Count == 0 ? "Sem itens." : string.Join("\n", items.Select(i => i.Line)), entry.Title);
        }
        catch (Exception ex)
        {
            ErrorMessage = ex.Message;
        }
    }

    [RelayCommand]
    private async Task CancelEntryAsync(StockEntry? entry)
    {
        if (entry is null || !entry.CanCancel) return;
        if (!_dialogs.Confirm(
                $"Cancelar a {entry.Title} ({entry.TotalText})?\nO que entrou sai do estoque dos ingredientes. O custo médio não volta ao valor anterior.",
                "Cancelar nota")) return;
        await RunBusyAsync(async () =>
        {
            await _api.CancelStockEntryAsync(entry.Id);
            await ReloadAsync();
        });
    }
}
