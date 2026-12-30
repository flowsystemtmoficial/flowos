using System.Collections.ObjectModel;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.App.Services;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;

namespace GrillFlow.App.ViewModels;

/// <summary>Cadastro das categorias de produto: criar, renomear, ativar/desativar, excluir e ordenar.</summary>
public sealed partial class CategoriasProdutoViewModel : ViewModelBase
{
    private readonly GrillApiService _api;
    private readonly IDialogService _dialogs;

    public CategoriasProdutoViewModel(GrillApiService api, IDialogService dialogs)
    {
        _api = api;
        _dialogs = dialogs;
    }

    public ObservableCollection<MenuCategory> Categories { get; } = new();

    [ObservableProperty]
    [NotifyPropertyChangedFor(nameof(IsEditing), nameof(FormTitle))]
    private MenuCategory? editing;

    [ObservableProperty] private string nameText = "";
    [ObservableProperty] private bool isFormOpen;

    public bool IsEditing => Editing != null;
    public string FormTitle => IsEditing ? $"Editando: {Editing!.Nome}" : "Nova categoria";

    [RelayCommand]
    private async Task LoadAsync() => await RunBusyAsync(ReloadAsync);

    /// <summary>Sobe a cada recarga feita pelo usuário; descarta respostas antigas da atualização automática.</summary>
    private int _listVersion;

    private async Task ReloadAsync()
    {
        _listVersion++;
        Show(await _api.GetMenuCategoriesAdminAsync());
    }

    /// <summary>Atualização automática: não mexe em mensagens nem recria a lista se nada mudou.</summary>
    [RelayCommand]
    private async Task RefreshAsync()
    {
        if (IsBusy || IsFormOpen) return;
        var version = _listVersion;
        try
        {
            var list = await _api.GetMenuCategoriesAdminAsync();
            if (IsBusy || IsFormOpen || version != _listVersion) return;
            if (!list.Select(Snapshot).SequenceEqual(Categories.Select(Snapshot))) Show(list);
        }
        catch (Exception)
        {
            // Sem rede: mantém a lista atual e tenta de novo no próximo intervalo.
        }
    }

    private static (string, string, bool, int, int) Snapshot(MenuCategory c) =>
        (c.Id, c.Nome, c.Ativo, c.Produtos, c.Ordem);

    private void Show(List<MenuCategory> list)
    {
        Categories.Clear();
        var position = 1;
        foreach (var c in list)
        {
            c.CanMoveUp = position > 1;
            c.CanMoveDown = position < list.Count;
            c.Position = position++;
            Categories.Add(c);
        }
    }

    [RelayCommand]
    private void New()
    {
        ErrorMessage = null;
        ResetForm();
        IsFormOpen = true;
    }

    [RelayCommand]
    private void Edit(MenuCategory? category)
    {
        if (category is null) return;
        ErrorMessage = null;
        Editing = category;
        NameText = category.Nome;
        IsFormOpen = true;
    }

    [RelayCommand]
    private void CancelEdit()
    {
        ErrorMessage = null;
        ResetForm();
    }

    private void ResetForm()
    {
        Editing = null;
        NameText = "";
        IsFormOpen = false;
    }

    [RelayCommand]
    private async Task SaveAsync()
    {
        var name = NameText.Trim();
        if (name.Length == 0) { ErrorMessage = "Informe o nome da categoria."; return; }
        var current = Editing;
        if (Categories.Any(c => c.Id != current?.Id && string.Equals(c.Nome, name, StringComparison.OrdinalIgnoreCase)))
        { ErrorMessage = "Já existe uma categoria com esse nome."; return; }

        await RunBusyAsync(async () =>
        {
            if (current is null) await _api.CreateMenuCategoryAsync(name);
            else if (current.Nome != name) await _api.UpdateMenuCategoryAsync(current.Id, name);
            await ReloadAsync();
        });
        if (ErrorMessage is null) ResetForm();
    }

    [RelayCommand]
    private async Task ToggleActiveAsync(MenuCategory? category)
    {
        if (category is null) return;
        if (category.Ativo && !_dialogs.Confirm(
                $"Desativar \"{category.Nome}\"? Ela deixa de aparecer nos filtros do cardápio; os produtos continuam cadastrados.",
                "Desativar categoria")) return;
        await RunBusyAsync(async () =>
        {
            await _api.SetMenuCategoryActiveAsync(category.Id, !category.Ativo);
            await ReloadAsync();
        });
    }

    [RelayCommand]
    private async Task DeleteAsync(MenuCategory? category)
    {
        if (category is null) return;

        if (category.Produtos > 0)
        {
            var reason = $"\"{category.Nome}\" tem {category.Produtos} produto(s) e não pode ser excluída.";
            if (!category.Ativo) { _dialogs.Info($"{reason} Ela já está desativada.", "Excluir categoria"); return; }
            if (!_dialogs.Confirm(
                    $"{reason} Deseja desativar? Ela deixa de aparecer nos filtros do cardápio e os produtos continuam cadastrados.",
                    "Excluir categoria")) return;
            await RunBusyAsync(async () =>
            {
                await _api.SetMenuCategoryActiveAsync(category.Id, false);
                await ReloadAsync();
            });
            return;
        }

        if (!_dialogs.Confirm($"Excluir a categoria \"{category.Nome}\"? Não dá para desfazer.", "Excluir categoria")) return;
        await RunBusyAsync(async () =>
        {
            await _api.RemoveMenuCategoryAsync(category.Id);
            if (Editing?.Id == category.Id) ResetForm();
            await ReloadAsync();
        });
    }

    [RelayCommand] private Task MoveUpAsync(MenuCategory? category) => MoveAsync(category, -1);
    [RelayCommand] private Task MoveDownAsync(MenuCategory? category) => MoveAsync(category, 1);

    private async Task MoveAsync(MenuCategory? category, int delta)
    {
        if (category is null) return;
        var index = Categories.IndexOf(category);
        var target = index + delta;
        if (index < 0 || target < 0 || target >= Categories.Count) return;
        var ids = Categories.Select(c => c.Id).ToList();
        (ids[index], ids[target]) = (ids[target], ids[index]);
        await RunBusyAsync(async () =>
        {
            await _api.ReorderMenuCategoriesAsync(ids);
            await ReloadAsync();
        });
    }
}
