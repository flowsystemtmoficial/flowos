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
    private async Task LoadAsync() => await RunBusyAsync(ReloadAsync);

    // RunBusyAsync ignora chamadas com a tela ocupada: quem já está dentro dele recarrega por aqui.
    private async Task ReloadAsync()
    {
        _listVersion++;
        var categories = await _api.GetMenuCategoriesAsync();
        // Sempre carrega o cardápio completo — filtro de categoria/busca é local e instantâneo.
        var items = await _api.GetMenuItemsAdminAsync();
        Show(categories, items);
    }

    /// <summary>Sobe a cada recarga feita pelo usuário; descarta respostas antigas da atualização automática.</summary>
    private int _listVersion;

    /// <summary>Janela do produto aberta: a lista fica parada.</summary>
    private bool _isEditing;

    /// <summary>Atualização automática: não mexe em mensagens nem recria a lista se nada mudou.</summary>
    [RelayCommand]
    private async Task RefreshAsync()
    {
        if (IsBusy || _isEditing) return;
        var version = _listVersion;
        try
        {
            var categories = await _api.GetMenuCategoriesAsync();
            var items = await _api.GetMenuItemsAdminAsync();
            if (IsBusy || _isEditing || version != _listVersion) return;
            var sameCategories = categories.Select(c => (c.Id, c.Nome))
                .SequenceEqual(Categories.Where(c => c.Id != "").Select(c => (c.Id, c.Nome)));
            if (sameCategories && items.Select(Snapshot).SequenceEqual(_allItems.Select(Snapshot))) return;
            Show(categories, items);
        }
        catch (Exception)
        {
            // Sem rede: mantém a lista atual e tenta de novo no próximo intervalo.
        }
    }

    private static (string, string, string, string?, decimal, string?, bool, bool) Snapshot(MenuItem i) =>
        (i.Id, i.Nome, i.Categoria, i.Descricao, i.Preco, i.ImagemUrl, i.Ativo, i.Vendido);

    private void Show(List<MenuCategory> categories, List<MenuItem> items)
    {
        var selectedFilter = string.IsNullOrWhiteSpace(FilterCategoria) ? "Todos" : FilterCategoria;
        var selectedId = SelectedItem?.Id;

        _suppressFilterReload = true;
        try
        {
            Categories.Clear();
            Categories.Add(new MenuCategory { Id = "", Nome = "Todos" });
            foreach (var c in categories) Categories.Add(c);
            FilterCategoria = selectedFilter;

            _allItems = items;
            ApplyFilters();
            SelectedItem = Items.FirstOrDefault(i => i.Id == selectedId);
        }
        finally
        {
            _suppressFilterReload = false;
        }
    }

    private void ApplyFilters()
    {
        IEnumerable<MenuItem> query = _allItems;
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
        _isEditing = true;
        try
        {
            var result = await EditItemAsync(null);
            if (result is null || !result.Saved) return;
            await SaveItemAsync(null, result);
        }
        finally
        {
            _isEditing = false;
        }
    }

    [RelayCommand]
    private async Task OpenItemAsync(MenuItem? item)
    {
        if (item is null) return;
        SelectedItem = item;
        _isEditing = true;
        try
        {
            var result = await EditItemAsync(item);
            if (result is null) return;
            if (result.Deleted) await DeleteItemAsync(item);
            else if (result.Saved) await SaveItemAsync(item.Id, result);
        }
        finally
        {
            _isEditing = false;
        }
    }

    private async Task SaveItemAsync(string? id, Views.MenuItemEditorResult result) => await RunBusyAsync(async () =>
    {
        var data = new Dictionary<string, object?>
        {
            ["nome"] = result.Nome,
            ["categoria"] = result.Categoria,
            ["descricao"] = result.Descricao,
            ["preco"] = result.Preco,
            ["imageUrl"] = result.ImagemUrl,
            ["ativo"] = result.Ativo,
        };
        if (id is null)
        {
            id = await _api.CreateMenuItemAsync(data);
        }
        else
        {
            data["id"] = id;
            await _api.UpdateMenuItemAsync(data);
        }

        // O produto já está salvo: falha no vínculo não pode parecer que nada foi gravado.
        string? linkError = null;
        try { await LinkGroupsAsync(id, result.Grupos); }
        catch (Exception ex) { linkError = GrillFlow.Core.Json.ApiErrorParser.ToUserMessage(ex.Message); }

        await ReloadAsync();
        if (linkError is null) _dialogs.Info("Item salvo.");
        else ErrorMessage = $"Produto salvo, mas as variações e adicionais não: {linkError} Abra o produto e marque de novo.";
    });

    private async Task LinkGroupsAsync(string productId, IReadOnlyDictionary<string, bool> wanted)
    {
        if (productId.Length == 0 || wanted.Count == 0) return;
        foreach (var group in await _api.GetOptionGroupsAsync())
        {
            if (!wanted.TryGetValue(group.Id, out var link) || link == group.ProdutoIds.Contains(productId)) continue;
            if (link) group.ProdutoIds.Add(productId);
            else group.ProdutoIds.Remove(productId);
            await _api.SaveOptionGroupAsync(group);
        }
    }

    private async Task<Views.MenuItemEditorResult?> EditItemAsync(MenuItem? item)
    {
        List<OptionGroupDef>? groups = null;
        await RunBusyAsync(async () => groups = await _api.GetOptionGroupsAsync());
        return groups is null ? null : EditItem(item, groups);
    }

    private Views.MenuItemEditorResult? EditItem(MenuItem? item, List<OptionGroupDef> groups) => _dialogs.EditMenuItem(
        item,
        Categories.Where(c => c.Id != "").Select(c => c.Nome).ToList(),
        (bytes, type) => _api.UploadImageAsync(bytes, type),
        groups,
        _allItems,
        group => _api.SaveOptionGroupAsync(group));

    [RelayCommand]
    private async Task ToggleActiveAsync(MenuItem? item)
    {
        if (item is null) return;
        if (item.Ativo && !_dialogs.Confirm(
                $"Desativar \"{item.Nome}\"? Ele deixa de aparecer nas vendas; o cadastro e o histórico continuam.",
                "Desativar produto")) return;
        await SetActiveAsync(item);
    }

    private async Task SetActiveAsync(MenuItem item) => await RunBusyAsync(async () =>
    {
        await _api.ToggleMenuItemStatusAsync(item.Id);
        await ReloadAsync();
    });

    /// <summary>Produto já vendido só pode ser desativado; o servidor também recusa a exclusão.</summary>
    [RelayCommand]
    private async Task DeleteItemAsync(MenuItem? item)
    {
        if (item is null) return;

        if (item.Vendido)
        {
            var reason = $"\"{item.Nome}\" já foi vendido e não pode ser excluído.";
            if (!item.Ativo) { _dialogs.Info($"{reason} Ele já está desativado.", "Excluir produto"); return; }
            if (!_dialogs.Confirm(
                    $"{reason} Deseja desativar? Ele deixa de aparecer nas vendas e o histórico continua.",
                    "Excluir produto")) return;
            await SetActiveAsync(item);
            return;
        }

        if (!_dialogs.Confirm($"Excluir \"{item.Nome}\"? Não dá para desfazer.", "Excluir produto")) return;
        await RunBusyAsync(async () =>
        {
            await _api.RemoveMenuItemAsync(item.Id);
            await ReloadAsync();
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
            await ReloadAsync();
        });
    }
}
