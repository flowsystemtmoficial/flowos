using System.Collections.ObjectModel;
using System.Globalization;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.App.Services;
using GrillFlow.Core;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;

namespace GrillFlow.App.ViewModels;

/// <summary>Linha da grade de alteração de preços.</summary>
public sealed partial class PriceRowViewModel : ObservableObject
{
    private static readonly CultureInfo PtBr = new("pt-BR");

    public PriceRowViewModel(MenuItem item, string variacao = "Único", string? groupId = null,
        string? optionNome = null, decimal? precoAtual = null, int sharedCount = 1)
    {
        Id = item.Id;
        Nome = item.Nome;
        Categoria = item.Categoria;
        Variacao = variacao;
        GroupId = groupId;
        OptionNome = optionNome;
        PrecoAtual = precoAtual ?? item.Preco;
        SharedCount = sharedCount;
    }

    /// <summary>"Único" (preço-base do produto) ou o nome da variação (ex.: 700ml).</summary>
    public string Variacao { get; }
    /// <summary>Grupo global da variação; nulo na linha de preço-base.</summary>
    public string? GroupId { get; }
    public string? OptionNome { get; }
    /// <summary>Quantos produtos usam esta mesma opção (alterar uma linha altera todas).</summary>
    public int SharedCount { get; }
    public bool IsOption => GroupId is not null;
    /// <summary>Chave da opção compartilhada entre linhas; nula na linha de preço-base.</summary>
    public string? OptionKey => GroupId is null ? null : $"{GroupId}|{OptionNome?.Trim().ToLowerInvariant()}";
    public string? SharedTip => SharedCount > 1
        ? $"Variação compartilhada: a alteração vale para {SharedCount} produtos." : null;

    public string Id { get; }
    public string Nome { get; }
    public string Categoria { get; }
    public decimal PrecoAtual { get; }
    /// <summary>Preço atual sem símbolo, mostrado como sugestão no campo vazio.</summary>
    public string PrecoAtualInput => PrecoAtual.ToString("0.00", PtBr);
    public string PrecoAtualText => PrecoAtual.ToString("C2", PtBr);

    [ObservableProperty]
    [NotifyPropertyChangedFor(nameof(NovoPreco), nameof(IsChanged), nameof(IsInvalid))]
    private string novoPrecoText = "";

    /// <summary>Nulo se vazio ou inválido. Variação não aceita zero (o preço dela substitui o do produto).</summary>
    public decimal? NovoPreco =>
        PriceAdjustment.TryParseAmount(NovoPrecoText, out var v) && v >= 0 && (!IsOption || Math.Round(v, 2) > 0)
            ? Math.Round(v, 2)
            : null;

    public bool IsChanged => NovoPreco is { } n && n != PrecoAtual;
    public bool IsInvalid => !string.IsNullOrWhiteSpace(NovoPrecoText) && NovoPreco is null;

    public void SetNovoPreco(decimal value) => NovoPrecoText = value.ToString("0.00", PtBr);
}

public sealed partial class PrecosLoteViewModel : ViewModelBase
{
    private bool _syncing;
    private readonly GrillApiService _api;
    private readonly IDialogService _dialogs;
    private List<PriceRowViewModel> _all = [];
    private bool _suppressFilter;

    public PrecosLoteViewModel(GrillApiService api, IDialogService dialogs)
    {
        _api = api;
        _dialogs = dialogs;
    }

    public ObservableCollection<PriceRowViewModel> Rows { get; } = new();
    public ObservableCollection<string> Categories { get; } = new();

    [ObservableProperty]
    private string filterCategoria = "Todas";

    [ObservableProperty]
    private string searchText = "";

    [ObservableProperty]
    private string variationFilter = "";

    /// <summary>Valor do reajuste (ex.: "10" ou "-5,5").</summary>
    [ObservableProperty]
    private string adjustAmountText = "";

    /// <summary>true = percentual; false = valor fixo em reais.</summary>
    [ObservableProperty]
    private bool adjustPercent = true;

    // Opção compartilhada por vários produtos conta uma vez.
    public int ChangedCount => _all.Where(r => r.IsChanged).Select(r => r.OptionKey ?? "item:" + r.Id).Distinct().Count();
    public bool HasChanges => ChangedCount > 0;

    partial void OnFilterCategoriaChanged(string value) { if (!_suppressFilter) ApplyFilters(); }

    partial void OnSearchTextChanged(string value) => ApplyFilters();

    partial void OnVariationFilterChanged(string value) => ApplyFilters();

    [RelayCommand]
    private async Task LoadAsync() => await RunBusyAsync(async () =>
    {
        var items = await _api.GetMenuItemsAsync(includeInactive: true);
        var groups = await _api.GetOptionGroupsAsync();
        foreach (var old in _all) old.PropertyChanged -= OnRowChanged;
        _all = BuildRows(items, groups);
        foreach (var row in _all) row.PropertyChanged += OnRowChanged;

        _suppressFilter = true;
        try
        {
            var keep = FilterCategoria;
            Categories.Clear();
            Categories.Add("Todas");
            foreach (var c in _all.Select(r => r.Categoria).Distinct(StringComparer.CurrentCultureIgnoreCase)
                         .OrderBy(c => c, StringComparer.CurrentCultureIgnoreCase))
                Categories.Add(c);
            FilterCategoria = Categories.Contains(keep) ? keep : "Todas";
        }
        finally { _suppressFilter = false; }

        ApplyFilters();
        NotifyChanged();
    });

    /// <summary>Uma linha por produto sem variação ("Único") ou por variação com preço de cada produto.</summary>
    public static List<PriceRowViewModel> BuildRows(IEnumerable<MenuItem> items, IEnumerable<OptionGroupDef> groups)
    {
        var itemList = items.ToList();
        var ids = itemList.Select(i => i.Id).ToHashSet();
        var variationGroups = groups.Where(g => g.IsVariation && g.Ativo).ToList();

        var rows = new List<PriceRowViewModel>();
        foreach (var item in itemList
                     .OrderBy(i => i.Categoria, StringComparer.CurrentCultureIgnoreCase)
                     .ThenBy(i => i.Nome, StringComparer.CurrentCultureIgnoreCase))
        {
            var added = false;
            foreach (var g in variationGroups.Where(g => g.ProdutoIds.Contains(item.Id)))
            {
                var shared = g.ProdutoIds.Count(ids.Contains);
                foreach (var o in g.Opcoes.Where(o => o.Ativo && o.Preco > 0))
                {
                    rows.Add(new PriceRowViewModel(item, o.Nome, g.Id, o.Nome, o.Preco, shared));
                    added = true;
                }
            }
            if (!added) rows.Add(new PriceRowViewModel(item));
        }
        return rows;
    }

    private void OnRowChanged(object? sender, System.ComponentModel.PropertyChangedEventArgs e)
    {
        if (e.PropertyName != nameof(PriceRowViewModel.NovoPrecoText)) return;

        // Linhas da mesma variação (produtos diferentes) andam juntas.
        if (!_syncing && sender is PriceRowViewModel row && row.OptionKey is { } key)
        {
            _syncing = true;
            try
            {
                foreach (var other in _all.Where(r => r != row && r.OptionKey == key))
                    other.NovoPrecoText = row.NovoPrecoText;
            }
            finally { _syncing = false; }
        }
        NotifyChanged();
    }

    private void NotifyChanged()
    {
        OnPropertyChanged(nameof(ChangedCount));
        OnPropertyChanged(nameof(HasChanges));
    }

    private void ApplyFilters()
    {
        IEnumerable<PriceRowViewModel> query = _all;
        if (!string.IsNullOrWhiteSpace(FilterCategoria) && FilterCategoria != "Todas")
            query = query.Where(r => string.Equals(r.Categoria, FilterCategoria, StringComparison.OrdinalIgnoreCase));
        if (!string.IsNullOrWhiteSpace(SearchText))
        {
            var term = SearchText.Trim();
            query = query.Where(r => TextSearch.ContainsIgnoreDiacritics(r.Nome, term));
        }

        if (!string.IsNullOrWhiteSpace(VariationFilter))
        {
            var term = VariationFilter.Trim();
            query = query.Where(r => TextSearch.ContainsIgnoreDiacritics(r.Variacao, term));
        }

        var list = query.ToList();
        Rows.Clear();
        foreach (var r in list) Rows.Add(r);
    }

    /// <summary>Aplica o reajuste a todas as linhas visíveis (partindo do preço atual).</summary>
    [RelayCommand]
    private void ApplyAdjustment()
    {
        if (!PriceAdjustment.TryParseAmount(AdjustAmountText, out var amount))
        {
            ErrorMessage = "Informe o valor do reajuste (ex.: 10 ou -5,5).";
            return;
        }

        ErrorMessage = null;
        foreach (var row in Rows)
            row.SetNovoPreco(PriceAdjustment.Apply(row.PrecoAtual, amount, AdjustPercent));
    }

    [RelayCommand]
    private void ClearChanges()
    {
        foreach (var row in _all) row.NovoPrecoText = "";
        ErrorMessage = null;
    }

    [RelayCommand]
    private async Task SaveAsync()
    {
        if (_all.Any(r => r.IsInvalid))
        {
            ErrorMessage = "Há preços inválidos na grade. Corrija ou limpe antes de salvar.";
            return;
        }

        var changed = _all.Where(r => r.IsChanged).ToList();
        if (changed.Count == 0)
        {
            ErrorMessage = "Nenhum preço foi alterado.";
            return;
        }

        var total = ChangedCount;
        var sharedOptions = changed.Where(r => r.SharedCount > 1).Select(r => r.OptionKey).Distinct().Count();
        var aviso = sharedOptions > 0
            ? $"\n\n{sharedOptions} variação(ões) é(são) compartilhada(s): a alteração vale para todos os produtos que a usam."
            : "";
        if (!_dialogs.Confirm($"Salvar {total} novo(s) preço(s)?{aviso}", "Alterar preços")) return;

        await RunBusyAsync(async () =>
        {
            var itemPrices = changed.Where(r => !r.IsOption).Select(r => (r.Id, r.NovoPreco!.Value));
            var optionPrices = changed.Where(r => r.IsOption)
                .GroupBy(r => r.OptionKey!)
                .Select(g => g.First())
                .Select(r => (r.GroupId!, r.OptionNome!, r.NovoPreco!.Value));
            await _api.BulkUpdateMenuPricesAsync(itemPrices, optionPrices);
        });
        if (ErrorMessage is not null) return;

        await LoadAsync();
        _dialogs.Info($"{total} preço(s) atualizado(s).");
    }
}
