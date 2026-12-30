using System.Collections.ObjectModel;
using System.Globalization;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.App.Services;
using GrillFlow.Core;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;

namespace GrillFlow.App.ViewModels;

/// <summary>Linha da tabela: o grupo e os textos das colunas (um item de <see cref="Prices"/> por opção).</summary>
public sealed record OptionGroupRow(
    OptionGroupDef Group, string Name, IReadOnlyList<string> OptionNames, IReadOnlyList<string> Prices,
    string Products, string? ProductsTip);

/// <summary>
/// Telas "Variações &amp; Tamanhos" e "Opções" (adicionais): lista de grupos de opções globais do tipo em foco,
/// com criar, editar e excluir. Cada grupo vale para os produtos vinculados a ele.
/// </summary>
public sealed partial class OptionGroupsViewModel : ViewModelBase
{
    private static readonly CultureInfo Pt = CultureInfo.GetCultureInfo("pt-BR");

    private readonly GrillApiService _api;
    private readonly IDialogService _dialogs;
    private List<OptionGroupDef> _all = [];
    private List<MenuItem> _products = [];
    private bool _loaded;

    public OptionGroupsViewModel(GrillApiService api, IDialogService dialogs)
    {
        _api = api;
        _dialogs = dialogs;
    }

    /// <summary><see cref="OptionGroup.VariationType"/> ou <see cref="OptionGroup.AddonType"/>.</summary>
    [ObservableProperty]
    [NotifyPropertyChangedFor(nameof(Title), nameof(Subtitle), nameof(NewTooltip), nameof(NewButtonText),
        nameof(SearchLabel), nameof(EmptyText))]
    private string mode = OptionGroup.VariationType;

    public bool IsVariation => string.Equals(Mode, OptionGroup.VariationType, StringComparison.OrdinalIgnoreCase);
    public string Title => IsVariation ? "Variações & Tamanhos" : "Opções (adicionais)";

    public string Subtitle => IsVariation
        ? "Tamanhos: o cliente escolhe um e o preço dele substitui o do produto."
        : "Adicionais: o cliente marca até o máximo definido e o valor soma ao preço do produto.";

    public string NewTooltip => IsVariation ? "Nova variação" : "Nova opção";
    public string NewButtonText => "+ " + NewTooltip;
    public string SearchLabel => IsVariation ? "Buscar variação" : "Buscar opção";

    public string EmptyText => IsVariation
        ? "Nenhuma variação ainda. Exemplo: Cerveja, 300ml ou 600ml"
        : "Nenhuma opção ainda. Exemplo: Ponto da carne, mal passado ou bem passado";

    /// <summary>Há grupo deste tipo cadastrado (independe da busca).</summary>
    public bool HasGroups => _all.Any(g => g.IsVariation == IsVariation);
    public bool ShowEmptyState => _loaded && !HasGroups;
    public bool ShowNoResults => HasGroups && Rows.Count == 0;

    public ObservableCollection<OptionGroupRow> Rows { get; } = new();

    [ObservableProperty]
    private string searchText = "";

    partial void OnSearchTextChanged(string value) => ApplyFilters();

    [RelayCommand]
    private async Task LoadAsync() => await RunBusyAsync(ReloadAsync);

    private async Task ReloadAsync()
    {
        _all = await _api.GetOptionGroupsAsync();
        _products = await _api.GetMenuItemsAsync(includeInactive: true);
        _loaded = true;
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
        foreach (var g in list) Rows.Add(ToRow(g));

        OnPropertyChanged(nameof(HasGroups));
        OnPropertyChanged(nameof(ShowEmptyState));
        OnPropertyChanged(nameof(ShowNoResults));
    }

    private OptionGroupRow ToRow(OptionGroupDef group)
    {
        var linked = group.ProdutoIds.ToHashSet(StringComparer.OrdinalIgnoreCase);
        var products = _products.Where(p => linked.Contains(p.Id))
            .Select(p => p.Nome)
            .OrderBy(n => n, StringComparer.CurrentCultureIgnoreCase)
            .ToList();

        return new OptionGroupRow(
            group,
            group.Ativo ? group.Nome : $"{group.Nome} (inativo)",
            group.Opcoes.Select(o => o.Ativo ? o.Nome : $"{o.Nome} (inativa)").ToList(),
            group.Opcoes.Select(o => PriceText(group, o)).ToList(),
            products.Count == 0 ? "Nenhum produto" : string.Join(", ", products),
            products.Count == 0 ? null : string.Join(Environment.NewLine, products));
    }

    private static string PriceText(OptionGroupDef group, OptionChoice choice)
    {
        if (choice.Preco <= 0) return group.IsVariation ? "sem preço" : "grátis";
        var price = choice.Preco.ToString("C2", Pt);
        return group.IsVariation ? price : $"+ {price}";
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
