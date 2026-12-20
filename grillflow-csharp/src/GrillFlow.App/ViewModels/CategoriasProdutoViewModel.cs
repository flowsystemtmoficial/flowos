using System.Collections.ObjectModel;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.App.Services;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;

namespace GrillFlow.App.ViewModels;

/// <summary>Cadastro das categorias de produto: criar, renomear, ativar/desativar e ordenar.</summary>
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

    private async Task ReloadAsync()
    {
        var list = await _api.GetMenuCategoriesAdminAsync();
        Categories.Clear();
        var position = 1;
        foreach (var c in list) { c.Position = position++; Categories.Add(c); }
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
