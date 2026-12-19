using System.Collections.ObjectModel;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.App.Services;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;

namespace GrillFlow.App.ViewModels;

/// <summary>Cadastro de categorias financeiras (receitas e despesas).</summary>
public sealed partial class CategoriasFinViewModel : ViewModelBase
{
    private readonly GrillApiService _api;
    private readonly IDialogService _dialogs;

    public CategoriasFinViewModel(GrillApiService api, IDialogService dialogs)
    {
        _api = api;
        _dialogs = dialogs;
        selectedDreGroup = DreGroups[0];
    }

    public ObservableCollection<FinanceCategory> Categories { get; } = new();

    /// <summary>Grupos do DRE que a categoria pode ter (o primeiro, vazio, é o padrão).</summary>
    public IReadOnlyList<FilterOption> DreGroups { get; } =
        DreRules.Groups.Select(g => new FilterOption(g.Value, g.Label)).ToList();

    [ObservableProperty]
    private FilterOption? selectedDreGroup;

    [ObservableProperty]
    [NotifyPropertyChangedFor(nameof(IsEditing), nameof(FormTitle), nameof(SaveLabel))]
    private FinanceCategory? editing;

    public bool IsEditing => Editing != null;
    public string FormTitle => IsEditing ? $"Editando: {Editing!.Name}" : "Nova categoria";
    public string SaveLabel => IsEditing ? "Salvar alterações" : "Adicionar categoria";

    [ObservableProperty]
    private string nameText = "";

    /// <summary>true = despesa; false = receita.</summary>
    [ObservableProperty]
    private bool isExpense = true;

    [RelayCommand]
    private async Task LoadAsync() => await RunBusyAsync(ReloadAsync);

    private async Task ReloadAsync()
    {
        var list = await _api.GetFinanceCategoriesAsync();
        Categories.Clear();
        foreach (var c in list) Categories.Add(c);
    }

    private void ResetForm()
    {
        Editing = null;
        NameText = "";
        IsExpense = true;
        SelectedDreGroup = DreGroups[0];
    }

    [RelayCommand]
    private void Edit(FinanceCategory? category)
    {
        if (category is null) return;
        ErrorMessage = null;
        Editing = category;
        NameText = category.Name;
        IsExpense = category.IsExpense;
        SelectedDreGroup = DreGroups.FirstOrDefault(g => g.Value == (category.DreGroup ?? "")) ?? DreGroups[0];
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
        if (name.Length == 0) { ErrorMessage = "Informe o nome da categoria."; return; }
        var type = IsExpense ? FinanceCategory.ExpenseType : FinanceCategory.IncomeType;
        var editingId = Editing?.Id;
        var dreGroup = SelectedDreGroup?.Value ?? "";

        await RunBusyAsync(async () =>
        {
            if (editingId is null) await _api.CreateFinanceCategoryAsync(name, type, dreGroup);
            else await _api.UpdateFinanceCategoryAsync(editingId, name, type, dreGroup);
            await ReloadAsync();
        });
        if (ErrorMessage is null) ResetForm();
    }

    [RelayCommand]
    private async Task RemoveAsync(FinanceCategory? category)
    {
        if (category is null) return;
        if (!_dialogs.Confirm($"Apagar a categoria \"{category.Name}\"? Lançamentos antigos continuam com o nome dela.", "Apagar categoria")) return;
        await RunBusyAsync(async () =>
        {
            await _api.RemoveFinanceCategoryAsync(category.Id);
            await ReloadAsync();
        });
        if (Editing?.Id == category.Id) ResetForm();
    }
}
