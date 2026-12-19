using System.Collections.ObjectModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.App.Services;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;

namespace GrillFlow.App.ViewModels;

/// <summary>Grupos que organizam os ingredientes, em árvore (Carnes › Gado › Embutidos).</summary>
public sealed partial class GruposIngredienteViewModel : ViewModelBase
{
    private readonly GrillApiService _api;
    private readonly IDialogService _dialogs;

    public GruposIngredienteViewModel(GrillApiService api, IDialogService dialogs)
    {
        _api = api;
        _dialogs = dialogs;
    }

    /// <summary>Árvore achatada em ordem, com o nível de recuo de cada linha.</summary>
    public ObservableCollection<IngredientGroupRow> Groups { get; } = new();

    public bool IsEmpty => Groups.Count == 0;

    [RelayCommand]
    private async Task LoadAsync() => await RunBusyAsync(ReloadAsync);

    private async Task ReloadAsync()
    {
        var list = await _api.GetIngredientGroupsAsync();
        Groups.Clear();
        foreach (var row in IngredientGroupTree.Flatten(list)) Groups.Add(row);
        OnPropertyChanged(nameof(IsEmpty));
    }

    /// <summary>Botão vermelho "+" do topo: novo grupo principal.</summary>
    [RelayCommand]
    private Task AddRootAsync() => OpenEditorAsync(null, null);

    /// <summary>"+" da linha: novo subgrupo do grupo da linha.</summary>
    [RelayCommand]
    private Task AddChildAsync(IngredientGroupRow? row) =>
        row is null ? Task.CompletedTask : OpenEditorAsync(null, row.Group.Id);

    [RelayCommand]
    private Task EditAsync(IngredientGroupRow? row) =>
        row is null ? Task.CompletedTask : OpenEditorAsync(row.Group, null);

    private async Task OpenEditorAsync(IngredientGroup? existing, string? parentId)
    {
        ErrorMessage = null;
        var result = _dialogs.EditIngredientGroup(existing, parentId, Groups.ToList());
        if (result is null) return;
        await RunBusyAsync(async () =>
        {
            if (existing is null) await _api.CreateIngredientGroupAsync(result.Name, result.ParentId, result.ComposesCmv);
            else await _api.UpdateIngredientGroupAsync(existing.Id, result.Name, result.ParentId, result.ComposesCmv);
            await ReloadAsync();
        });
    }

    [RelayCommand]
    private async Task RemoveAsync(IngredientGroupRow? row)
    {
        if (row is null) return;
        var group = row.Group;
        if (Groups.Any(r => r.Group.ParentId == group.Id))
        {
            ErrorMessage = "O grupo tem subgrupos. Apague ou mova os subgrupos antes.";
            return;
        }
        if (group.IngredientCount > 0)
        {
            ErrorMessage = "O grupo tem ingredientes. Mude-os de grupo antes de apagar.";
            return;
        }
        ErrorMessage = null;
        if (!_dialogs.Confirm($"Apagar o grupo \"{group.Name}\"?", "Apagar grupo")) return;
        await RunBusyAsync(async () =>
        {
            await _api.RemoveIngredientGroupAsync(group.Id);
            await ReloadAsync();
        });
    }
}
