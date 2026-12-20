using System.Collections.ObjectModel;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.App.Services;
using GrillFlow.Core;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;

namespace GrillFlow.App.ViewModels;

/// <summary>
/// Telas "Variações &amp; Tamanhos" e "Opções" (adicionais): lista de grupos de opções globais do tipo em foco,
/// com criar, editar e excluir. Cada grupo vale para os produtos vinculados a ele.
/// </summary>
public sealed partial class OptionGroupsViewModel : ViewModelBase
{
    private readonly GrillApiService _api;
    private readonly IDialogService _dialogs;
    private List<OptionGroupDef> _all = [];
    private List<MenuItem> _products = [];

    public OptionGroupsViewModel(GrillApiService api, IDialogService dialogs)
    {
        _api = api;
        _dialogs = dialogs;
    }

    /// <summary><see cref="OptionGroup.VariationType"/> ou <see cref="OptionGroup.AddonType"/>.</summary>
    [ObservableProperty]
    [NotifyPropertyChangedFor(nameof(Title), nameof(Subtitle), nameof(NewTooltip))]
    private string mode = OptionGroup.VariationType;

    public bool IsVariation => string.Equals(Mode, OptionGroup.VariationType, StringComparison.OrdinalIgnoreCase);
    public string Title => IsVariation ? "Variações & Tamanhos" : "Opções (adicionais)";

    public string Subtitle => IsVariation
        ? "Tamanhos e sabores: o cliente escolhe uma opção e o preço dela substitui o do produto."
        : "Adicionais: o cliente marca até o máximo definido e o valor soma ao preço do produto.";

    public string NewTooltip => IsVariation ? "Nova variação" : "Nova opção";

    public ObservableCollection<OptionGroupDef> Rows { get; } = new();

    [ObservableProperty]
    private string searchText = "";

    partial void OnSearchTextChanged(string value) => ApplyFilters();

    [RelayCommand]
    private async Task LoadAsync() => await RunBusyAsync(ReloadAsync);

    private async Task ReloadAsync()
    {
        _all = await _api.GetOptionGroupsAsync();
        _products = await _api.GetMenuItemsAsync(includeInactive: true);
        ApplyFilters();
    }

    private void ApplyFilters()
    {
        var rows = _all.Where(g => g.IsVariation == IsVariation);
        if (!string.IsNullOrWhiteSpace(SearchText))
        {
            var term = SearchText.Trim();
            rows = rows.Where(g => TextSearch.ContainsIgnoreDiacritics(g.Nome, term));
        }

        var list = rows.OrderBy(g => g.Nome, StringComparer.CurrentCultureIgnoreCase).ToList();
        Rows.Clear();
        foreach (var g in list) Rows.Add(g);
    }

    [RelayCommand]
    private Task NewAsync() => SaveFromEditorAsync(null);

    [RelayCommand]
    private Task EditAsync(OptionGroupDef? group) => group is null ? Task.CompletedTask : SaveFromEditorAsync(group);

    private async Task SaveFromEditorAsync(OptionGroupDef? existing)
    {
        ErrorMessage = null;
        var result = _dialogs.EditOptionGroup(existing, Mode, _products);
        if (result is null) return;

        await RunBusyAsync(async () =>
        {
            await _api.SaveOptionGroupAsync(result);
            await ReloadAsync();
        });
    }

    [RelayCommand]
    private async Task DeleteAsync(OptionGroupDef? group)
    {
        if (group is null) return;
        if (!_dialogs.Confirm(
                $"Excluir \"{group.Nome}\"? Ele deixa de aparecer em {group.ProdutoIds.Count} produto(s). Vendas já feitas não mudam.",
                "Excluir grupo de opções")) return;

        await RunBusyAsync(async () =>
        {
            await _api.RemoveOptionGroupAsync(group.Id);
            await ReloadAsync();
        });
    }
}
