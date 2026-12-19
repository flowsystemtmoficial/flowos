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

    public PriceRowViewModel(MenuItem item)
    {
        Id = item.Id;
        Nome = item.Nome;
        Categoria = item.Categoria;
        PrecoAtual = item.Preco;
    }

    public string Id { get; }
    public string Nome { get; }
    public string Categoria { get; }
    public decimal PrecoAtual { get; }
    public string PrecoAtualText => PrecoAtual.ToString("C2", PtBr);

    [ObservableProperty]
    [NotifyPropertyChangedFor(nameof(NovoPreco), nameof(IsChanged), nameof(IsInvalid))]
    private string novoPrecoText = "";

    public decimal? NovoPreco =>
        PriceAdjustment.TryParseAmount(NovoPrecoText, out var v) && v >= 0 ? Math.Round(v, 2) : null;

    public bool IsChanged => NovoPreco is { } n && n != PrecoAtual;
    public bool IsInvalid => !string.IsNullOrWhiteSpace(NovoPrecoText) && NovoPreco is null;

    public void SetNovoPreco(decimal value) => NovoPrecoText = value.ToString("0.00", PtBr);
}

public sealed partial class PrecosLoteViewModel : ViewModelBase
{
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

    /// <summary>Valor do reajuste (ex.: "10" ou "-5,5").</summary>
    [ObservableProperty]
    private string adjustAmountText = "";

    /// <summary>true = percentual; false = valor fixo em reais.</summary>
    [ObservableProperty]
    private bool adjustPercent = true;

    public int ChangedCount => _all.Count(r => r.IsChanged);
    public bool HasChanges => ChangedCount > 0;

    partial void OnFilterCategoriaChanged(string value) { if (!_suppressFilter) ApplyFilters(); }

    partial void OnSearchTextChanged(string value) => ApplyFilters();

    [RelayCommand]
    private async Task LoadAsync() => await RunBusyAsync(async () =>
    {
        var items = await _api.GetMenuItemsAsync(includeInactive: true);
        foreach (var old in _all) old.PropertyChanged -= OnRowChanged;
        _all = items.OrderBy(i => i.Categoria, StringComparer.CurrentCultureIgnoreCase)
            .ThenBy(i => i.Nome, StringComparer.CurrentCultureIgnoreCase)
            .Select(i => new PriceRowViewModel(i)).ToList();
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

    private void OnRowChanged(object? sender, System.ComponentModel.PropertyChangedEventArgs e)
    {
        if (e.PropertyName == nameof(PriceRowViewModel.NovoPrecoText)) NotifyChanged();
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

        if (!_dialogs.Confirm($"Salvar o novo preço de {changed.Count} produto(s)?", "Alterar preços")) return;

        await RunBusyAsync(async () =>
        {
            await _api.BulkUpdateMenuPricesAsync(changed.Select(r => (r.Id, r.NovoPreco!.Value)));
        });
        if (ErrorMessage is not null) return;

        await LoadAsync();
        _dialogs.Info($"{changed.Count} preço(s) atualizado(s).");
    }
}
