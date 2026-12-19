using System.Collections.ObjectModel;
using System.Globalization;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.App.Services;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;

namespace GrillFlow.App.ViewModels;

/// <summary>Item digitado na nota (ingrediente, quantidade e custo unitário da compra).</summary>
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

/// <summary>Notas de entrada: lança a compra de insumos, dá entrada no estoque e atualiza o custo médio.</summary>
public sealed partial class NotasEntradaViewModel : ViewModelBase
{
    private const string NoSupplier = "(sem fornecedor)";
    private static readonly CultureInfo PtBr = new("pt-BR");

    private readonly GrillApiService _api;
    private readonly IDialogService _dialogs;
    private Dictionary<string, Supplier> _suppliers = new(StringComparer.OrdinalIgnoreCase);

    public NotasEntradaViewModel(GrillApiService api, IDialogService dialogs)
    {
        _api = api;
        _dialogs = dialogs;
        var today = DateTime.Today;
        issueText = today.ToString("dd/MM/yyyy", PtBr);
        fromText = today.AddDays(-29).ToString("dd/MM/yyyy", PtBr);
        toText = issueText;
        SupplierOptions.Add(NoSupplier);
        Lines.CollectionChanged += (_, _) => OnPropertyChanged(nameof(EntryTotalText));
    }

    public ObservableCollection<StockEntry> Entries { get; } = new();
    public ObservableCollection<EntryLineVm> Lines { get; } = new();
    public ObservableCollection<Ingredient> IngredientOptions { get; } = new();
    public ObservableCollection<string> SupplierOptions { get; } = new();

    // Nova nota
    [ObservableProperty] private string numberText = "";
    [ObservableProperty] private string selectedSupplier = NoSupplier;
    [ObservableProperty] private string issueText;
    [ObservableProperty] private string notesText = "";
    [ObservableProperty] private Ingredient? ingredientToAdd;
    [ObservableProperty] private string quantityToAdd = "";
    [ObservableProperty] private string costToAdd = "";

    // Filtro da lista
    [ObservableProperty] private string fromText;
    [ObservableProperty] private string toText;

    public string EntryTotalText => DriverSettlementRules.Money(Lines.Sum(l => l.Total));
    public bool HasLines => Lines.Count > 0;
    public bool IsEmpty => Entries.Count == 0;

    [RelayCommand]
    private async Task LoadAsync() => await RunBusyAsync(async () =>
    {
        var suppliers = await _api.GetSuppliersAsync();
        _suppliers = suppliers.GroupBy(s => s.Name, StringComparer.OrdinalIgnoreCase)
            .ToDictionary(g => g.Key, g => g.First(), StringComparer.OrdinalIgnoreCase);
        SupplierOptions.Clear();
        SupplierOptions.Add(NoSupplier);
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
        var list = await _api.GetStockEntriesAsync(from, to);
        Entries.Clear();
        foreach (var e in list) Entries.Add(e);
        OnPropertyChanged(nameof(IsEmpty));
    }

    [RelayCommand]
    private void AddLine()
    {
        if (IngredientToAdd is null) { ErrorMessage = "Escolha o ingrediente."; return; }
        if (!IngredientRules.TryParseQty(QuantityToAdd, out var qty) || qty <= 0) { ErrorMessage = "Informe a quantidade."; return; }
        decimal cost = 0;
        if (!string.IsNullOrWhiteSpace(CostToAdd) && !IngredientRules.TryParseQty(CostToAdd, out cost))
        { ErrorMessage = "Custo unitário inválido."; return; }
        if (Lines.Any(l => l.Ingredient.Id == IngredientToAdd.Id)) { ErrorMessage = "Este ingrediente já está na nota."; return; }
        ErrorMessage = null;
        Lines.Add(new EntryLineVm(IngredientToAdd, qty, cost));
        IngredientToAdd = null;
        QuantityToAdd = CostToAdd = "";
        OnPropertyChanged(nameof(HasLines));
    }

    [RelayCommand]
    private void RemoveLine(EntryLineVm? line)
    {
        if (line is null) return;
        Lines.Remove(line);
        OnPropertyChanged(nameof(HasLines));
    }

    [RelayCommand]
    private async Task SaveAsync()
    {
        if (Lines.Count == 0) { ErrorMessage = "Inclua ao menos um item na nota."; return; }
        if (!DriverSettlementRules.TryBrToIso(IssueText, out var issueDate)) { ErrorMessage = "Data da nota inválida (use dd/mm/aaaa)."; return; }

        var supplierId = SelectedSupplier != NoSupplier && _suppliers.TryGetValue(SelectedSupplier, out var s) ? s.Id : null;
        var items = Lines.Select(l => (object)new { ingredientId = l.Ingredient.Id, quantity = l.Quantity, unitCost = l.UnitCost }).ToList();
        var number = NumberText.Trim();
        var notes = NotesText.Trim();
        var total = EntryTotalText;

        await RunBusyAsync(async () =>
        {
            await _api.CreateStockEntryAsync(new { number, supplierId, issueDate, notes, items });
            IngredientOptions.Clear();
            foreach (var i in await _api.GetIngredientsAsync()) IngredientOptions.Add(i);
            await ReloadAsync();
        });
        if (ErrorMessage is null)
        {
            Lines.Clear();
            NumberText = NotesText = "";
            SelectedSupplier = NoSupplier;
            OnPropertyChanged(nameof(HasLines));
            _dialogs.Info($"Nota lançada ({total}). O estoque e o custo médio foram atualizados.", "Notas de entrada");
        }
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
