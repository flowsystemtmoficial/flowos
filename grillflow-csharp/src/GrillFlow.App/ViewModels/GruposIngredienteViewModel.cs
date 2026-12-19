using System.Collections.ObjectModel;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.App.Services;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;

namespace GrillFlow.App.ViewModels;

/// <summary>Grupos que organizam os ingredientes (Carnes, Bebidas, Hortifruti…).</summary>
public sealed partial class GruposIngredienteViewModel : ViewModelBase
{
    private readonly GrillApiService _api;
    private readonly IDialogService _dialogs;

    public GruposIngredienteViewModel(GrillApiService api, IDialogService dialogs)
    {
        _api = api;
        _dialogs = dialogs;
    }

    public ObservableCollection<IngredientGroup> Groups { get; } = new();

    [ObservableProperty]
    [NotifyPropertyChangedFor(nameof(IsEditing), nameof(FormTitle), nameof(SaveLabel))]
    private IngredientGroup? editing;

    [ObservableProperty] private string nameText = "";

    public bool IsEditing => Editing != null;
    public string FormTitle => IsEditing ? $"Editando: {Editing!.Name}" : "Novo grupo";
    public string SaveLabel => IsEditing ? "Salvar alterações" : "Adicionar";
    public bool IsEmpty => Groups.Count == 0;

    [RelayCommand]
    private async Task LoadAsync() => await RunBusyAsync(ReloadAsync);

    private async Task ReloadAsync()
    {
        var list = await _api.GetIngredientGroupsAsync();
        Groups.Clear();
        foreach (var g in list) Groups.Add(g);
        OnPropertyChanged(nameof(IsEmpty));
    }

    [RelayCommand]
    private void Edit(IngredientGroup? group)
    {
        if (group is null) return;
        ErrorMessage = null;
        Editing = group;
        NameText = group.Name;
    }

    [RelayCommand]
    private void CancelEdit()
    {
        ErrorMessage = null;
        Editing = null;
        NameText = "";
    }

    [RelayCommand]
    private async Task SaveAsync()
    {
        var name = NameText.Trim();
        if (name.Length == 0) { ErrorMessage = "Informe o nome do grupo."; return; }
        var current = Editing;
        await RunBusyAsync(async () =>
        {
            if (current is null) await _api.CreateIngredientGroupAsync(name);
            else await _api.UpdateIngredientGroupAsync(current.Id, name);
            await ReloadAsync();
        });
        if (ErrorMessage is null) { Editing = null; NameText = ""; }
    }

    [RelayCommand]
    private async Task RemoveAsync(IngredientGroup? group)
    {
        if (group is null) return;
        if (group.IngredientCount > 0)
        {
            ErrorMessage = "O grupo tem ingredientes. Mude-os de grupo antes de apagar.";
            return;
        }
        if (!_dialogs.Confirm($"Apagar o grupo \"{group.Name}\"?", "Apagar grupo")) return;
        await RunBusyAsync(async () =>
        {
            await _api.RemoveIngredientGroupAsync(group.Id);
            await ReloadAsync();
        });
        if (Editing?.Id == group.Id) CancelEdit();
    }
}
