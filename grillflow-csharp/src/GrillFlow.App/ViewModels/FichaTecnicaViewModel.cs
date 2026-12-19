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

/// <summary>Ficha técnica: lista de produtos (filtros, paginação) e editor dos ingredientes, com custo e margem.</summary>
public sealed partial class FichaTecnicaViewModel : ViewModelBase
{
    private readonly GrillApiService _api;
    private readonly IDialogService _dialogs;
    private List<RecipeProduct> _all = [];
    private List<RecipeProduct> _filtered = [];
    private List<Ingredient> _ingredients = [];
    // Filtros aplicados (só mudam ao clicar em BUSCAR).
    private string _appliedTerm = "", _appliedGroup = RecipeListRules.All, _appliedSupplier = RecipeListRules.All, _appliedStock = RecipeListRules.All;

    public FichaTecnicaViewModel(GrillApiService api, IDialogService dialogs)
    {
        _api = api;
        _dialogs = dialogs;
        GroupOptions.Add(RecipeListRules.All);
        SupplierOptions.Add(RecipeListRules.All);
        StockOptions.Add(RecipeListRules.All);
        StockOptions.Add(RecipeListRules.Controlled);
        StockOptions.Add(RecipeListRules.NotControlled);
        Lines.CollectionChanged += (_, e) =>
        {
            if (e.NewItems != null) foreach (RecipeLineVm l in e.NewItems) l.PropertyChanged += (_, _) => RefreshTotals();
            RefreshTotals();
        };
    }

    public ObservableCollection<RecipeProduct> Products { get; } = new();
    public ObservableCollection<RecipeProduct> NewProductOptions { get; } = new();
    public ObservableCollection<RecipeLineVm> Lines { get; } = new();
    public ObservableCollection<Ingredient> IngredientOptions { get; } = new();
    public ObservableCollection<string> GroupOptions { get; } = new();
    public ObservableCollection<string> SupplierOptions { get; } = new();
    public ObservableCollection<string> StockOptions { get; } = new();
    public IReadOnlyList<int> PageSizes => RecipeListRules.PageSizes;

    [ObservableProperty] private string searchText = "";
    [ObservableProperty] private string selectedGroup = RecipeListRules.All;
    [ObservableProperty] private string selectedSupplier = RecipeListRules.All;
    [ObservableProperty] private string selectedStock = RecipeListRules.All;
    [ObservableProperty] private string listSummary = "";

    [ObservableProperty] private int pageSize = 10;
    [ObservableProperty] private int pageIndex;
    [ObservableProperty] private int pageCount = 1;
    [ObservableProperty] private string pageText = "";
    [ObservableProperty] private bool hasPrev;
    [ObservableProperty] private bool hasNext;

    [ObservableProperty]
    [NotifyPropertyChangedFor(nameof(IsListOpen))]
    private bool isEditorOpen;

    [ObservableProperty] private bool isPickingNew;
    [ObservableProperty] private RecipeProduct? newProduct;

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

    public bool IsListOpen => !IsEditorOpen;
    public bool HasSelection => Selected != null;
    public string EditorTitle => Selected is null ? "Nova ficha técnica" : $"Ficha técnica: {Selected.Name}";
    public bool IsEmpty => Products.Count == 0;
    public bool HasLines => Lines.Count > 0;

    partial void OnPageSizeChanged(int value) { PageIndex = 0; Rebuild(); }

    partial void OnSelectedChanged(RecipeProduct? value)
    {
        if (value is null) { Lines.Clear(); IsDirty = false; return; }
        _ = LoadRecipeAsync(value);
    }

    partial void OnNewProductChanged(RecipeProduct? value)
    {
        if (value is null) return;
        IsPickingNew = false;
        Selected = value;
    }

    [RelayCommand]
    private async Task LoadAsync() => await RunBusyAsync(ReloadAsync);

    private async Task ReloadAsync()
    {
        _all = await _api.GetRecipeProductsAsync();
        _ingredients = await _api.GetIngredientsAsync();
        IngredientOptions.Clear();
        foreach (var i in _ingredients) IngredientOptions.Add(i);
        RebuildFilterOptions();
        Rebuild();
    }

    private void RebuildFilterOptions()
    {
        void Fill(ObservableCollection<string> target, IEnumerable<string> values, string selected, Action<string> select)
        {
            target.Clear();
            target.Add(RecipeListRules.All);
            foreach (var v in values.Where(v => !string.IsNullOrWhiteSpace(v)).Distinct(StringComparer.CurrentCultureIgnoreCase)
                         .OrderBy(v => v, StringComparer.CurrentCultureIgnoreCase)) target.Add(v);
            select(target.Contains(selected) ? selected : RecipeListRules.All);
        }
        Fill(GroupOptions, _all.Select(p => p.Category ?? ""), SelectedGroup, v => SelectedGroup = v);
        Fill(SupplierOptions, _all.SelectMany(p => p.Suppliers), SelectedSupplier, v => SelectedSupplier = v);
    }

    /// <summary>Aplica os filtros digitados (botão BUSCAR / Enter) e volta à primeira página.</summary>
    [RelayCommand]
    private void Search()
    {
        _appliedTerm = SearchText;
        _appliedGroup = SelectedGroup;
        _appliedSupplier = SelectedSupplier;
        _appliedStock = SelectedStock;
        PageIndex = 0;
        Rebuild();
    }

    private void Rebuild()
    {
        _filtered = RecipeListRules.Filter(_all, _appliedTerm, _appliedGroup, _appliedSupplier, _appliedStock);
        var page = RecipeListRules.Page(_filtered, PageIndex, PageSize);
        PageIndex = page.PageIndex;
        PageCount = page.PageCount;
        Products.Clear();
        foreach (var p in page.Items) Products.Add(p);
        HasPrev = PageIndex > 0;
        HasNext = PageIndex < PageCount - 1;
        PageText = $"{PageIndex + 1} / {PageCount}";
        ListSummary = $"{_filtered.Count} ficha(s) · {_all.Count(p => p.HasRecipe)} de {_all.Count} produto(s) com ficha";
        OnPropertyChanged(nameof(IsEmpty));
    }

    [RelayCommand] private void PrevPage() { if (PageIndex > 0) { PageIndex--; Rebuild(); } }
    [RelayCommand] private void NextPage() { if (PageIndex < PageCount - 1) { PageIndex++; Rebuild(); } }
    [RelayCommand] private void SetPageSize(int size) => PageSize = size;

    // —— Abrir / fechar o editor ——

    [RelayCommand]
    private void New()
    {
        ErrorMessage = null;
        NewProductOptions.Clear();
        foreach (var p in _all.Where(p => !p.HasRecipe)) NewProductOptions.Add(p);
        NewProduct = null;
        Selected = null;
        IsPickingNew = true;
        IsEditorOpen = true;
    }

    [RelayCommand]
    private void Edit(RecipeProduct? product)
    {
        if (product is null) return;
        ErrorMessage = null;
        IsPickingNew = false;
        IsEditorOpen = true;
        if (ReferenceEquals(Selected, product)) { _ = LoadRecipeAsync(product); return; }
        Selected = product;
    }

    [RelayCommand]
    private void Back()
    {
        if (IsDirty && !_dialogs.Confirm("Há alterações não salvas nesta ficha. Descartar?", "Ficha técnica")) return;
        CloseEditor();
    }

    private void CloseEditor()
    {
        ErrorMessage = null;
        IsEditorOpen = false;
        IsPickingNew = false;
        NewProduct = null;
        Selected = null;
        Rebuild();
    }

    [RelayCommand]
    private async Task DeleteAsync(RecipeProduct? product)
    {
        if (product is null) return;
        if (!product.HasRecipe) { _dialogs.Info("Este produto não tem ficha técnica.", "Ficha técnica"); return; }
        if (!_dialogs.Confirm($"Excluir a ficha de \"{product.Name}\"? O custo já gravado no produto não muda.", "Excluir ficha")) return;
        await RunBusyAsync(async () =>
        {
            await _api.SaveRecipeAsync(product.MenuItemId, new List<object>());
            _all = await _api.GetRecipeProductsAsync();
            RebuildFilterOptions();
            Rebuild();
        });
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
            RebuildFilterOptions();
            Rebuild();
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
