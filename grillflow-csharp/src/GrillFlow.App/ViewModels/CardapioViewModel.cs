using System.Collections.ObjectModel;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.App.Services;
using GrillFlow.Core;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;

namespace GrillFlow.App.ViewModels;

public sealed partial class CardapioViewModel : ViewModelBase
{
    private readonly GrillApiService _api;
    private readonly IDialogService _dialogs;
    private List<MenuItem> _allItems = [];

    public ObservableCollection<MenuItem> Items { get; } = new();
    public ObservableCollection<MenuCategory> Categories { get; } = new();

    [ObservableProperty]
    private MenuItem? selectedItem;

    [ObservableProperty]
    private string filterCategoria = "Todos";

    [ObservableProperty]
    private string searchText = "";

    [ObservableProperty]
    private bool showInactive;

    [ObservableProperty]
    private int inactiveCount;

    public string InactiveToggleText => ShowInactive ? "Ocultar inativos" : "visualizá-los?";

    partial void OnShowInactiveChanged(bool value)
    {
        OnPropertyChanged(nameof(InactiveToggleText));
        ApplyFilters();
    }

    [RelayCommand]
    private void ToggleShowInactive() => ShowInactive = !ShowInactive;

    private bool _suppressFilterReload;

    partial void OnFilterCategoriaChanged(string value)
    {
        if (_suppressFilterReload) return;
        ApplyFilters();
    }

    partial void OnSearchTextChanged(string value) => ApplyFilters();

    public CardapioViewModel(GrillApiService api, IDialogService dialogs)
    {
        _api = api;
        _dialogs = dialogs;
    }

    [RelayCommand]
    private async Task LoadAsync() => await RunBusyAsync(async () =>
    {
        var selectedFilter = string.IsNullOrWhiteSpace(FilterCategoria) ? "Todos" : FilterCategoria;
        var categories = await _api.GetMenuCategoriesAsync();
        // Sempre carrega o cardápio completo — filtro de categoria/busca é local e instantâneo.
        var items = await _api.GetMenuItemsAsync(includeInactive: true);

        _suppressFilterReload = true;
        try
        {
            Categories.Clear();
            Categories.Add(new MenuCategory { Id = "", Nome = "Todos" });
            foreach (var c in categories) Categories.Add(c);
            FilterCategoria = selectedFilter;

            _allItems = items;
            ApplyFilters();
        }
        finally
        {
            _suppressFilterReload = false;
        }
    });

    private void ApplyFilters()
    {
        InactiveCount = _allItems.Count(i => !i.Ativo);
        IEnumerable<MenuItem> query = _allItems;
        if (!ShowInactive) query = query.Where(i => i.Ativo);
        if (!string.IsNullOrWhiteSpace(FilterCategoria) &&
            !string.Equals(FilterCategoria, "Todos", StringComparison.OrdinalIgnoreCase))
        {
            query = query.Where(i =>
                string.Equals(i.Categoria, FilterCategoria, StringComparison.OrdinalIgnoreCase));
        }

        if (!string.IsNullOrWhiteSpace(SearchText))
        {
            var term = SearchText.Trim();
            query = query.Where(i =>
                TextSearch.ContainsIgnoreDiacritics(i.Nome, term) ||
                TextSearch.ContainsIgnoreDiacritics(i.Descricao, term));
        }

        var filtered = query.OrderBy(i => i.Nome, StringComparer.CurrentCultureIgnoreCase).ToList();
        Items.Clear();
        foreach (var i in filtered) Items.Add(i);
    }

    [RelayCommand]
    private async Task NewItemAsync()
    {
        var result = _dialogs.EditMenuItem(null);
        if (result is null) return;
        if (!result.Saved) return;

        await RunBusyAsync(async () =>
        {
            await _api.CreateMenuItemAsync(new
            {
                nome = result.Nome,
                categoria = result.Categoria,
                descricao = result.Descricao,
                preco = result.Preco,
                imageUrl = result.ImagemUrl,
                ativo = result.Ativo,
            });
            await LoadAsync();
            _dialogs.Info("Item salvo.");
        });
    }

    [RelayCommand]
    private async Task OpenItemAsync(MenuItem? item)
    {
        if (item is null) return;
        SelectedItem = item;
        var result = _dialogs.EditMenuItem(item);
        if (result is null) return;

        await RunBusyAsync(async () =>
        {
            if (result.Deleted)
            {
                await _api.RemoveMenuItemAsync(item.Id);
                await LoadAsync();
                return;
            }

            if (!result.Saved) return;

            await _api.UpdateMenuItemAsync(new
            {
                id = item.Id,
                nome = result.Nome,
                categoria = result.Categoria,
                descricao = result.Descricao,
                preco = result.Preco,
                imageUrl = result.ImagemUrl,
                ativo = result.Ativo,
            });
            await LoadAsync();
            _dialogs.Info("Item salvo.");
        });
    }

    [RelayCommand]
    private async Task DeleteItemAsync(MenuItem? item)
    {
        if (item is null) return;
        if (!_dialogs.Confirm($"Excluir \"{item.Nome}\"?", "Excluir produto")) return;
        await RunBusyAsync(async () =>
        {
            await _api.RemoveMenuItemAsync(item.Id);
            await LoadAsync();
        });
    }

    [RelayCommand]
    private async Task AddCategoryAsync()
    {
        var nome = _dialogs.Prompt("Nome da categoria:", "Nova categoria");
        if (string.IsNullOrWhiteSpace(nome)) return;
        await RunBusyAsync(async () =>
        {
            await _api.CreateMenuCategoryAsync(nome);
            await LoadAsync();
        });
    }
}
