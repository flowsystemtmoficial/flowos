using System.Collections.ObjectModel;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.App.Services;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;

namespace GrillFlow.App.ViewModels;

/// <summary>Linha editável da ficha: ingrediente e quantidade usada por unidade do produto.</summary>
public sealed partial class RecipeLineVm : ObservableObject
{
    public RecipeLineVm(string ingredientId, string name, string unit, decimal unitCost, decimal quantity)
    {
        IngredientId = ingredientId;
        Name = name;
        Unit = unit;
        UnitCost = unitCost;
        quantityText = IngredientRules.Qty(quantity);
    }

    public string IngredientId { get; }
    public string Name { get; }
    public string Unit { get; }
    public decimal UnitCost { get; }

    [ObservableProperty]
    [NotifyPropertyChangedFor(nameof(Quantity), nameof(LineCostText))]
    private string quantityText;

    public decimal Quantity => IngredientRules.TryParseQty(QuantityText, out var q) ? q : 0m;
    public string LineCostText => DriverSettlementRules.Money(Quantity * UnitCost);
    public string CostHint => UnitCost > 0 ? $"{DriverSettlementRules.Money(UnitCost)}/{Unit}" : "sem custo";
}

/// <summary>Ficha técnica: ingredientes de cada produto, com custo e margem calculados.</summary>
public sealed partial class FichaTecnicaViewModel : ViewModelBase
{
    private readonly GrillApiService _api;
    private readonly IDialogService _dialogs;
    private List<RecipeProduct> _all = [];
    private List<Ingredient> _ingredients = [];

    public FichaTecnicaViewModel(GrillApiService api, IDialogService dialogs)
    {
        _api = api;
        _dialogs = dialogs;
        Lines.CollectionChanged += (_, e) =>
        {
            if (e.NewItems != null) foreach (RecipeLineVm l in e.NewItems) l.PropertyChanged += (_, _) => RefreshTotals();
            RefreshTotals();
        };
    }

    public ObservableCollection<RecipeProduct> Products { get; } = new();
    public ObservableCollection<RecipeLineVm> Lines { get; } = new();
    public ObservableCollection<Ingredient> IngredientOptions { get; } = new();

    [ObservableProperty] private string searchText = "";
    [ObservableProperty] private bool onlyWithout;
    [ObservableProperty] private string listSummary = "";

    [ObservableProperty]
    [NotifyPropertyChangedFor(nameof(HasSelection), nameof(EditorTitle))]
    private RecipeProduct? selected;

    [ObservableProperty] private Ingredient? ingredientToAdd;
    [ObservableProperty] private string quantityToAdd = "";

    [ObservableProperty] private decimal price;
    [ObservableProperty] private string costText = DriverSettlementRules.Money(0);
    [ObservableProperty] private string priceText = DriverSettlementRules.Money(0);
    [ObservableProperty] private string profitText = DriverSettlementRules.Money(0);
    [ObservableProperty] private string marginText = "0%";
    [ObservableProperty] private bool marginNegative;
    [ObservableProperty] private bool isDirty;

    public bool HasSelection => Selected != null;
    public string EditorTitle => Selected is null ? "Selecione um produto" : $"Ficha técnica: {Selected.Name}";
    public bool IsEmpty => Products.Count == 0;
    public bool HasLines => Lines.Count > 0;

    partial void OnSearchTextChanged(string value) => ApplyFilter();
    partial void OnOnlyWithoutChanged(bool value) => ApplyFilter();

    partial void OnSelectedChanged(RecipeProduct? value)
    {
        if (value is null) { Lines.Clear(); IsDirty = false; return; }
        _ = LoadRecipeAsync(value);
    }

    [RelayCommand]
    private async Task LoadAsync() => await RunBusyAsync(ReloadAsync);

    private async Task ReloadAsync()
    {
        _all = await _api.GetRecipeProductsAsync();
        _ingredients = await _api.GetIngredientsAsync();
        IngredientOptions.Clear();
        foreach (var i in _ingredients) IngredientOptions.Add(i);
        ApplyFilter();
    }

    private void ApplyFilter()
    {
        IEnumerable<RecipeProduct> q = _all;
        var term = SearchText.Trim();
        if (term.Length > 0) q = q.Where(p => p.Name.Contains(term, StringComparison.CurrentCultureIgnoreCase));
        if (OnlyWithout) q = q.Where(p => !p.HasRecipe);
        var list = q.ToList();
        var keep = Selected?.MenuItemId;
        Products.Clear();
        foreach (var p in list) Products.Add(p);
        ListSummary = $"{_all.Count(p => p.HasRecipe)} de {_all.Count} produto(s) com ficha";
        OnPropertyChanged(nameof(IsEmpty));
        if (keep != null && Selected != null && Selected.MenuItemId == keep)
            Selected = Products.FirstOrDefault(p => p.MenuItemId == keep) ?? Selected;
    }

    private async Task LoadRecipeAsync(RecipeProduct product)
    {
        try
        {
            ErrorMessage = null;
            var detail = await _api.GetRecipeAsync(product.MenuItemId);
            Price = detail.Price;
            Lines.Clear();
            foreach (var l in detail.Lines) Lines.Add(new RecipeLineVm(l.IngredientId, l.Name, l.Unit, l.UnitCost, l.Quantity));
            RefreshTotals();
            IsDirty = false; // carregar não é alteração
        }
        catch (Exception ex)
        {
            ErrorMessage = ex.Message;
        }
    }

    private void RefreshTotals()
    {
        var cost = RecipeRules.Cost(Lines.Select(l => (l.Quantity, l.UnitCost)));
        CostText = DriverSettlementRules.Money(cost);
        PriceText = DriverSettlementRules.Money(Price);
        ProfitText = DriverSettlementRules.Money(Price - cost);
        var margin = RecipeRules.MarginPercent(Price, cost);
        MarginText = RecipeRules.Percent(margin);
        MarginNegative = margin < 0;
        OnPropertyChanged(nameof(HasLines));
        if (Selected != null) IsDirty = true;
    }

    partial void OnPriceChanged(decimal value) => RefreshTotals();

    [RelayCommand]
    private void AddLine()
    {
        if (Selected is null) return;
        if (IngredientToAdd is null) { ErrorMessage = "Escolha o ingrediente."; return; }
        if (!IngredientRules.TryParseQty(QuantityToAdd, out var qty) || qty <= 0) { ErrorMessage = "Informe a quantidade."; return; }
        if (Lines.Any(l => l.IngredientId == IngredientToAdd.Id)) { ErrorMessage = "Este ingrediente já está na ficha."; return; }
        ErrorMessage = null;
        Lines.Add(new RecipeLineVm(IngredientToAdd.Id, IngredientToAdd.Name, IngredientToAdd.Unit, IngredientToAdd.Cost, qty));
        IngredientToAdd = null;
        QuantityToAdd = "";
    }

    [RelayCommand]
    private void RemoveLine(RecipeLineVm? line)
    {
        if (line != null) Lines.Remove(line);
    }

    [RelayCommand]
    private async Task SaveAsync()
    {
        if (Selected is null) return;
        if (Lines.Any(l => l.Quantity <= 0)) { ErrorMessage = "Todas as quantidades devem ser maiores que zero."; return; }
        var product = Selected;
        var items = Lines.Select(l => (object)new { ingredientId = l.IngredientId, quantity = l.Quantity }).ToList();
        await RunBusyAsync(async () =>
        {
            await _api.SaveRecipeAsync(product.MenuItemId, items);
            _all = await _api.GetRecipeProductsAsync();
            ApplyFilter();
        });
        if (ErrorMessage is null)
        {
            IsDirty = false;
            if (Lines.Count > 0)
                _dialogs.Info($"Ficha salva. O custo do produto passou a ser {CostText}.", "Ficha técnica");
        }
    }

    [RelayCommand]
    private async Task ClearAsync()
    {
        if (Selected is null || Lines.Count == 0) return;
        if (!_dialogs.Confirm($"Limpar a ficha de \"{Selected.Name}\"? O custo já gravado no produto não muda.", "Limpar ficha")) return;
        Lines.Clear();
        await SaveAsync();
    }
}
