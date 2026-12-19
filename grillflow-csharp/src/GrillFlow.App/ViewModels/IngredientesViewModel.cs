using System.Collections.ObjectModel;
using System.Globalization;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.App.Services;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;

namespace GrillFlow.App.ViewModels;

/// <summary>Cadastro de ingredientes e insumos, com entrada, saída e ajuste de estoque.</summary>
public sealed partial class IngredientesViewModel : ViewModelBase
{
    private const string NoGroup = "(sem grupo)";
    private const string AllGroups = "Todos";
    private const string NoSupplier = "(nenhum)";
    private static readonly CultureInfo PtBr = new("pt-BR");

    private readonly GrillApiService _api;
    private readonly IDialogService _dialogs;
    private List<IngredientGroupRow> _groups = [];
    private List<Ingredient> _all = [];
    private List<Supplier> _suppliers = [];

    public IngredientesViewModel(GrillApiService api, IDialogService dialogs)
    {
        _api = api;
        _dialogs = dialogs;
        FormGroupOptions.Add(NoGroup);
        FilterGroupOptions.Add(AllGroups);
        SupplierOptions.Add(NoSupplier);
        selectedUnit = IngredientRules.UnitLabel("un");
    }

    public ObservableCollection<Ingredient> Ingredients { get; } = new();
    public ObservableCollection<string> FormGroupOptions { get; } = new();
    public ObservableCollection<string> FilterGroupOptions { get; } = new();
    public ObservableCollection<string> SupplierOptions { get; } = new();
    public IReadOnlyList<string> UnitOptions { get; } = IngredientRules.Units.Select(u => u.Label).ToList();

    [ObservableProperty]
    [NotifyPropertyChangedFor(nameof(IsEditing), nameof(FormTitle), nameof(SaveLabel))]
    private Ingredient? editing;

    [ObservableProperty] private string nameText = "";
    [ObservableProperty] private string selectedUnit;
    [ObservableProperty] private string selectedFormGroup = NoGroup;
    [ObservableProperty] private string selectedSupplier = NoSupplier;
    [ObservableProperty] private string minText = "";
    [ObservableProperty] private string costText = "";

    [ObservableProperty] private string searchText = "";
    [ObservableProperty] private string selectedFilterGroup = AllGroups;
    [ObservableProperty] private bool onlyLow;
    [ObservableProperty] private string summaryText = "";

    public bool IsEditing => Editing != null;
    public string FormTitle => IsEditing ? $"Editando: {Editing!.Name}" : "Novo ingrediente";
    public string SaveLabel => IsEditing ? "Salvar alterações" : "Adicionar";
    public bool IsEmpty => Ingredients.Count == 0;

    partial void OnSearchTextChanged(string value) => ApplyFilter();
    partial void OnSelectedFilterGroupChanged(string value) => ApplyFilter();
    partial void OnOnlyLowChanged(bool value) => ApplyFilter();

    [RelayCommand]
    private async Task LoadAsync() => await RunBusyAsync(ReloadAsync);

    private async Task ReloadAsync()
    {
        _groups = IngredientGroupTree.Flatten(await _api.GetIngredientGroupsAsync());
        _all = await _api.GetIngredientsAsync();
        _suppliers = (await _api.GetSuppliersAsync()).OrderBy(s => s.Name, StringComparer.CurrentCultureIgnoreCase).ToList();
        SupplierOptions.Clear();
        SupplierOptions.Add(NoSupplier);
        foreach (var s in _suppliers) SupplierOptions.Add(s.Name);

        var keepFilter = SelectedFilterGroup;
        FormGroupOptions.Clear();
        FormGroupOptions.Add(NoGroup);
        FilterGroupOptions.Clear();
        FilterGroupOptions.Add(AllGroups);
        foreach (var g in _groups) { FormGroupOptions.Add(g.Path); FilterGroupOptions.Add(g.Path); }
        SelectedFilterGroup = FilterGroupOptions.Contains(keepFilter) ? keepFilter : AllGroups;
        ApplyFilter();
    }

    private void ApplyFilter()
    {
        IEnumerable<Ingredient> q = _all;
        var term = SearchText.Trim();
        if (term.Length > 0) q = q.Where(i => i.Name.Contains(term, StringComparison.CurrentCultureIgnoreCase));
        if (SelectedFilterGroup != AllGroups)
        {
            var filterId = _groups.FirstOrDefault(g => g.Path == SelectedFilterGroup)?.Group.Id;
            q = q.Where(i => i.GroupId == filterId);
        }
        if (OnlyLow) q = q.Where(i => i.IsLow);
        var list = q.ToList();
        Ingredients.Clear();
        foreach (var i in list) Ingredients.Add(i);
        var low = _all.Count(i => i.IsLow);
        SummaryText = $"{list.Count} de {_all.Count} ingrediente(s)" + (low > 0 ? $" · {low} com estoque baixo" : "");
        OnPropertyChanged(nameof(IsEmpty));
    }

    private void ResetForm()
    {
        Editing = null;
        NameText = MinText = CostText = "";
        SelectedUnit = IngredientRules.UnitLabel("un");
        SelectedFormGroup = NoGroup;
        SelectedSupplier = NoSupplier;
    }

    [RelayCommand]
    private void Edit(Ingredient? ingredient)
    {
        if (ingredient is null) return;
        ErrorMessage = null;
        Editing = ingredient;
        NameText = ingredient.Name;
        SelectedUnit = IngredientRules.UnitLabel(ingredient.Unit);
        SelectedFormGroup = _groups.FirstOrDefault(g => g.Group.Id == ingredient.GroupId)?.Path ?? NoGroup;
        SelectedSupplier = _suppliers.FirstOrDefault(s => s.Id == ingredient.SupplierId)?.Name ?? NoSupplier;
        MinText = ingredient.MinStock > 0 ? IngredientRules.Qty(ingredient.MinStock) : "";
        CostText = ingredient.Cost > 0 ? ingredient.Cost.ToString("0.00", PtBr) : "";
    }

    [RelayCommand]
    private void CancelEdit()
    {
        ErrorMessage = null;
        ResetForm();
    }

    [RelayCommand]
    private async Task SaveAsync()
    {
        var name = NameText.Trim();
        if (name.Length == 0) { ErrorMessage = "Informe o nome do ingrediente."; return; }
        decimal min = 0, cost = 0;
        if (!string.IsNullOrWhiteSpace(MinText) && !IngredientRules.TryParseQty(MinText, out min))
        { ErrorMessage = "Estoque mínimo inválido."; return; }
        if (!string.IsNullOrWhiteSpace(CostText) && !IngredientRules.TryParseQty(CostText, out cost))
        { ErrorMessage = "Custo inválido."; return; }

        var groupId = SelectedFormGroup == NoGroup ? null : _groups.FirstOrDefault(g => g.Path == SelectedFormGroup)?.Group.Id;
        var supplierId = SelectedSupplier == NoSupplier ? null : _suppliers.FirstOrDefault(s => s.Name == SelectedSupplier)?.Id;
        var unit = IngredientRules.UnitCode(SelectedUnit);
        var current = Editing;

        await RunBusyAsync(async () =>
        {
            if (current is null)
                await _api.CreateIngredientAsync(new { name, unit, groupId, supplierId, minStock = min, cost });
            else
                await _api.UpdateIngredientAsync(new { id = current.Id, name, unit, groupId, supplierId, minStock = min, cost });
            await ReloadAsync();
        });
        if (ErrorMessage is null) ResetForm();
    }

    [RelayCommand]
    private async Task RemoveAsync(Ingredient? ingredient)
    {
        if (ingredient is null) return;
        if (!_dialogs.Confirm(
                $"Remover \"{ingredient.Name}\"? Ele sai da lista; o histórico de movimentações fica guardado.",
                "Remover ingrediente")) return;
        await RunBusyAsync(async () =>
        {
            await _api.RemoveIngredientAsync(ingredient.Id);
            await ReloadAsync();
        });
        if (Editing?.Id == ingredient.Id) ResetForm();
    }

    [RelayCommand] private Task EntryAsync(Ingredient? i) => MoveStockAsync(i, "entrada", "Entrada de estoque", "Quantidade que entrou");
    [RelayCommand] private Task ExitAsync(Ingredient? i) => MoveStockAsync(i, "saida", "Saída de estoque", "Quantidade que saiu (perda, uso, consumo)");
    [RelayCommand] private Task AdjustAsync(Ingredient? i) => MoveStockAsync(i, "ajuste", "Ajustar estoque", "Novo saldo (contagem)");

    private async Task MoveStockAsync(Ingredient? ingredient, string mode, string title, string label)
    {
        if (ingredient is null) return;
        ErrorMessage = null;
        var text = _dialogs.Prompt($"{label} — {ingredient.Name} ({ingredient.Unit}).\nSaldo atual: {ingredient.StockText}",
            title, mode == "ajuste" ? IngredientRules.Qty(ingredient.CurrentStock) : "");
        if (text is null) return;
        if (!IngredientRules.TryParseQty(text, out var qty)) { ErrorMessage = "Quantidade inválida."; return; }
        await RunBusyAsync(async () =>
        {
            await _api.AdjustIngredientAsync(ingredient.Id, mode, qty, null);
            await ReloadAsync();
        });
    }
}
