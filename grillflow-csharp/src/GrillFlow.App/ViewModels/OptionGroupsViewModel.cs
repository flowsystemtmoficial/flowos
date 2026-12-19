using System.Collections.ObjectModel;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.App.Services;
using GrillFlow.Core;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;

namespace GrillFlow.App.ViewModels;

/// <summary>Produto com o resumo dos grupos de opções do tipo em foco.</summary>
public sealed class OptionItemRow
{
    public required MenuItem Item { get; init; }
    public int GroupCount { get; init; }
    public string Summary { get; init; } = "";
    public string Nome => Item.Nome;
    public string Categoria => Item.Categoria;
    public bool HasGroups => GroupCount > 0;
}

/// <summary>
/// Telas "Variações &amp; Tamanhos" e "Opções" (adicionais): lista os produtos com os grupos do tipo
/// escolhido e abre o editor do produto. Os grupos continuam sendo por produto.
/// </summary>
public sealed partial class OptionGroupsViewModel : ViewModelBase
{
    private readonly GrillApiService _api;
    private readonly IDialogService _dialogs;
    private List<MenuItem> _all = [];

    public OptionGroupsViewModel(GrillApiService api, IDialogService dialogs)
    {
        _api = api;
        _dialogs = dialogs;
    }

    /// <summary><see cref="OptionGroup.VariationType"/> ou <see cref="OptionGroup.AddonType"/>.</summary>
    [ObservableProperty]
    [NotifyPropertyChangedFor(nameof(Title), nameof(Subtitle), nameof(OnlyWithLabel))]
    private string mode = OptionGroup.VariationType;

    public bool IsVariation => string.Equals(Mode, OptionGroup.VariationType, StringComparison.OrdinalIgnoreCase);
    public string Title => IsVariation ? "Variações & Tamanhos" : "Opções (adicionais)";

    public string Subtitle => IsVariation
        ? "Tamanhos e sabores: o cliente escolhe uma opção e o preço dela substitui o do produto."
        : "Adicionais: o cliente marca até o máximo definido e o valor soma ao preço do produto.";

    public string OnlyWithLabel => IsVariation ? "Só produtos com variações" : "Só produtos com adicionais";

    public ObservableCollection<OptionItemRow> Rows { get; } = new();

    [ObservableProperty]
    private bool onlyWithGroups = true;

    [ObservableProperty]
    private string searchText = "";

    partial void OnOnlyWithGroupsChanged(bool value) => ApplyFilters();

    partial void OnSearchTextChanged(string value) => ApplyFilters();

    [RelayCommand]
    private async Task LoadAsync() => await RunBusyAsync(async () =>
    {
        _all = await _api.GetMenuItemsAsync(includeInactive: true);
        ApplyFilters();
    });

    private void ApplyFilters()
    {
        var rows = _all.Select(ToRow);
        if (OnlyWithGroups) rows = rows.Where(r => r.HasGroups);
        if (!string.IsNullOrWhiteSpace(SearchText))
        {
            var term = SearchText.Trim();
            rows = rows.Where(r => TextSearch.ContainsIgnoreDiacritics(r.Nome, term));
        }

        var list = rows.OrderBy(r => r.Categoria, StringComparer.CurrentCultureIgnoreCase)
            .ThenBy(r => r.Nome, StringComparer.CurrentCultureIgnoreCase).ToList();
        Rows.Clear();
        foreach (var r in list) Rows.Add(r);
    }

    private OptionItemRow ToRow(MenuItem item)
    {
        var groups = item.OptionGroups.Where(g => g.IsVariation == IsVariation).ToList();
        var summary = string.Join("  •  ", groups.Select(g =>
            $"{g.Nome} ({string.Join(", ", g.Opcoes.Take(4).Select(o => o.Nome))}{(g.Opcoes.Count > 4 ? "…" : "")})"));
        return new OptionItemRow { Item = item, GroupCount = groups.Count, Summary = summary };
    }

    [RelayCommand]
    private async Task EditAsync(OptionItemRow? row)
    {
        if (row is null) return;
        var item = row.Item;
        var result = _dialogs.EditMenuItem(item);
        if (result is null || !result.Saved) return;

        await RunBusyAsync(async () =>
        {
            await _api.UpdateMenuItemAsync(new
            {
                id = item.Id,
                nome = result.Nome,
                categoria = result.Categoria,
                descricao = result.Descricao,
                preco = result.Preco,
                imageUrl = result.ImagemUrl,
                ativo = result.Ativo,
                optionGroups = result.OptionGroups,
            });
            _all = await _api.GetMenuItemsAsync(includeInactive: true);
            ApplyFilters();
        });
    }
}
