using System.Collections.ObjectModel;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.App.Services;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;

namespace GrillFlow.App.ViewModels;

/// <summary>Cadastro de categorias financeiras (receitas e despesas) com subcategorias, cor e ordem.</summary>
public sealed partial class CategoriasFinViewModel : ViewModelBase
{
    private readonly GrillApiService _api;
    private readonly IDialogService _dialogs;
    private readonly HashSet<string> _expanded = new();

    public CategoriasFinViewModel(GrillApiService api, IDialogService dialogs)
    {
        _api = api;
        _dialogs = dialogs;
    }

    public ObservableCollection<CategoryRowViewModel> Expenses { get; } = new();
    public ObservableCollection<CategoryRowViewModel> Incomes { get; } = new();

    /// <summary>Grupos do DRE que a categoria pode ter (o primeiro, vazio, é o padrão).</summary>
    public IReadOnlyList<FilterOption> DreGroups { get; } =
        DreRules.Groups.Select(g => new FilterOption(g.Value, g.Label)).ToList();

    /// <summary>true = aba Despesas; false = aba Receitas.</summary>
    [ObservableProperty]
    [NotifyPropertyChangedFor(nameof(IsIncomesTab))]
    private bool isExpensesTab = true;

    public bool IsIncomesTab
    {
        get => !IsExpensesTab;
        set => IsExpensesTab = !value;
    }

    [RelayCommand]
    private async Task LoadAsync() => await RunBusyAsync(ReloadAsync);

    private async Task ReloadAsync()
    {
        var list = await _api.GetFinanceCategoriesAsync();
        // Lembra quais categorias estavam expandidas para a lista não "fechar" ao recarregar.
        foreach (var r in Expenses.Concat(Incomes))
        {
            if (r.IsExpanded) _expanded.Add(r.Id); else _expanded.Remove(r.Id);
        }
        var parents = list.Where(c => !c.IsSubcategory).ToList();
        var childrenByParent = list.Where(c => c.IsSubcategory).ToLookup(c => c.ParentId!);

        Expenses.Clear();
        Incomes.Clear();
        foreach (var p in parents.OrderBy(c => c.SortOrder).ThenBy(c => c.Name, StringComparer.CurrentCultureIgnoreCase))
        {
            var row = new CategoryRowViewModel(p, DreGroups, null, _expanded.Contains(p.Id), OnRowEdited);
            foreach (var c in childrenByParent[p.Id]
                         .OrderBy(c => c.SortOrder).ThenBy(c => c.Name, StringComparer.CurrentCultureIgnoreCase))
                row.Children.Add(new CategoryRowViewModel(c, DreGroups, row, false, OnRowEdited));
            (p.IsExpense ? Expenses : Incomes).Add(row);
        }
    }

    /// <summary>Gera "Nova categoria", "Nova categoria 2"… sem repetir nome já usado.</summary>
    private string UniqueName(string baseName)
    {
        var used = Expenses.Concat(Incomes)
            .SelectMany(r => r.Children.Prepend(r))
            .Select(r => r.Model.Name.ToLowerInvariant())
            .ToHashSet();
        if (!used.Contains(baseName.ToLowerInvariant())) return baseName;
        for (var i = 2; ; i++)
        {
            var candidate = $"{baseName} {i}";
            if (!used.Contains(candidate.ToLowerInvariant())) return candidate;
        }
    }

    [RelayCommand]
    private async Task AddAsync()
    {
        var type = IsExpensesTab ? FinanceCategory.ExpenseType : FinanceCategory.IncomeType;
        var name = UniqueName("Nova categoria");
        await RunBusyAsync(async () =>
        {
            await _api.CreateFinanceCategoryAsync(name, type, "", CategoryRowViewModel.DefaultColor);
            await ReloadAsync();
        });
        MarkNew(name);
    }

    [RelayCommand]
    private async Task AddSubcategoryAsync(CategoryRowViewModel? parent)
    {
        if (parent is null || parent.IsSubcategory) return;
        var name = UniqueName("Nova subcategoria");
        _expanded.Add(parent.Id);
        await RunBusyAsync(async () =>
        {
            await _api.CreateFinanceCategoryAsync(name, parent.Model.Type, "", parent.Color, parent.Id);
            await ReloadAsync();
        });
        MarkNew(name);
    }

    private void MarkNew(string name)
    {
        var row = Expenses.Concat(Incomes).SelectMany(r => r.Children.Prepend(r))
            .FirstOrDefault(r => r.Model.Name == name);
        if (row != null) row.IsNew = true;
    }

    [RelayCommand]
    private async Task RemoveAsync(CategoryRowViewModel? row)
    {
        if (row is null) return;
        var extra = row.HasChildren ? " As subcategorias dela também serão apagadas." : "";
        if (!_dialogs.Confirm($"Apagar a categoria \"{row.Model.Name}\"?{extra} Lançamentos antigos continuam com o nome dela.", "Apagar categoria")) return;
        await RunBusyAsync(async () =>
        {
            await _api.RemoveFinanceCategoryAsync(row.Id);
            await ReloadAsync();
        });
    }

    /// <summary>Chamado pela linha quando nome, cor ou grupo do DRE mudam.</summary>
    private async void OnRowEdited(CategoryRowViewModel row)
    {
        var name = row.Name.Trim();
        if (name.Length == 0)
        {
            ErrorMessage = "Informe o nome da categoria.";
            await RunBusyAsync(ReloadAsync);
            ErrorMessage = "Informe o nome da categoria.";
            return;
        }
        await RunBusyAsync(async () =>
        {
            await _api.UpdateFinanceCategoryAsync(row.Id, name, row.Model.Type, row.DreGroupValue, row.Color);
            await ReloadAsync();
        });
        var error = ErrorMessage;
        if (error != null)
        {
            // Volta a linha ao que está salvo (ex.: nome repetido).
            await RunBusyAsync(ReloadAsync);
            ErrorMessage = error;
        }
    }

    /// <summary>Solta <paramref name="dragged"/> na posição de <paramref name="target"/> (só entre irmãs).</summary>
    public async Task MoveAsync(CategoryRowViewModel dragged, CategoryRowViewModel target)
    {
        if (ReferenceEquals(dragged, target)) return;
        var list = ContainerOf(dragged);
        if (!ReferenceEquals(list, ContainerOf(target))) return;
        var from = list.IndexOf(dragged);
        var to = list.IndexOf(target);
        if (from < 0 || to < 0) return;
        list.Move(from, to);
        var ids = list.Select(r => r.Id).ToList();
        await RunBusyAsync(() => _api.ReorderFinanceCategoriesAsync(ids));
        if (ErrorMessage != null)
        {
            var error = ErrorMessage;
            await RunBusyAsync(ReloadAsync);
            ErrorMessage = error;
        }
    }

    private ObservableCollection<CategoryRowViewModel> ContainerOf(CategoryRowViewModel row) =>
        row.Parent?.Children ?? (row.IsExpense ? Expenses : Incomes);
}
