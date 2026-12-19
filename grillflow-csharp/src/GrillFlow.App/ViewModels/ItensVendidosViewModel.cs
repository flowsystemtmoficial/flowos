using System.Collections.ObjectModel;
using System.Globalization;
using System.IO;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.App.Services;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;

namespace GrillFlow.App.ViewModels;

/// <summary>Categoria do cardápio marcável no filtro da tela.</summary>
public sealed partial class CategoryOption : ObservableObject
{
    public CategoryOption(string name) => Name = name;
    public string Name { get; }
    [ObservableProperty] private bool isSelected = true;
}

/// <summary>Tela "Itens vendidos": filtros, categorias, agrupamentos e os painéis Itens e Opções.</summary>
public sealed partial class ItensVendidosViewModel : ViewModelBase
{
    private readonly GrillApiService _api;
    private readonly IDialogService _dialogs;
    private SoldItemsReport? _last;

    public ItensVendidosViewModel(GrillApiService api, IDialogService dialogs)
    {
        _api = api;
        _dialogs = dialogs;
        var pt = new CultureInfo("pt-BR");
        var today = DateTime.Today;
        fromText = today.AddDays(-6).ToString("dd/MM/yyyy", pt);
        toText = today.ToString("dd/MM/yyyy", pt);

        foreach (var (value, label) in SalesPeriodRules.Turns) TurnOptions.Add(new FilterOption(value, label));
        selectedTurn = TurnOptions[0];
    }

    public ObservableCollection<FilterOption> TurnOptions { get; } = new();
    public ObservableCollection<CategoryOption> Categories { get; } = new();
    public ObservableCollection<SoldNode> ItemNodes { get; } = new();
    public ObservableCollection<SoldNode> OptionNodes { get; } = new();

    [ObservableProperty] private string fromText;
    [ObservableProperty] private string toText;
    [ObservableProperty] private FilterOption selectedTurn;
    [ObservableProperty] private bool includeDelivery = true;
    [ObservableProperty] private bool includePickup = true;
    [ObservableProperty] private bool includeHall = true;
    [ObservableProperty] private bool includeFicha = true;
    [ObservableProperty] private bool groupByCategory = true;
    [ObservableProperty] private bool groupByOptions;
    [ObservableProperty] private bool hasSearched;
    [ObservableProperty] private string summaryText = "";

    public bool HasCategories => Categories.Count > 0;
    public bool NoItems =>HasSearched && ItemNodes.Count == 0;
    public bool NoOptions => HasSearched && OptionNodes.Count == 0;

    // Mudar um agrupamento depois de buscar refaz a busca (o servidor monta os grupos).
    partial void OnGroupByCategoryChanged(bool value) => RefreshIfSearched();
    partial void OnGroupByOptionsChanged(bool value) => RefreshIfSearched();

    private void RefreshIfSearched()
    {
        if (HasSearched && !IsBusy) SearchCommand.Execute(null);
    }

    [RelayCommand]
    private async Task LoadAsync()
    {
        await RunBusyAsync(async () =>
        {
            if (Categories.Count == 0)
            {
                try
                {
                    foreach (var c in (await _api.GetMenuCategoriesAsync()).Where(c => c.Ativo && !string.IsNullOrWhiteSpace(c.Nome))
                                 .OrderBy(c => c.Nome, StringComparer.CurrentCultureIgnoreCase))
                        Categories.Add(new CategoryOption(c.Nome));
                }
                catch { /* o filtro de categorias é opcional: sem lista, busca todas */ }
                OnPropertyChanged(nameof(HasCategories));
            }
            await SearchCoreAsync();
        });
    }

    [RelayCommand]
    private async Task SearchAsync() => await RunBusyAsync(SearchCoreAsync);

    private async Task SearchCoreAsync()
    {
        if (DriverSettlementRules.ValidateRange(FromText, ToText, out var from, out var to) is { } error)
        {
            ErrorMessage = error;
            return;
        }

        var selected = Categories.Where(c => c.IsSelected).Select(c => c.Name).ToList();
        var report = await _api.GetSoldItemsReportAsync(from, to,
            SalesPeriodRules.OriginsArg(IncludeDelivery, IncludePickup, IncludeHall, IncludeFicha),
            SelectedTurn?.Value ?? "",
            SoldItemsRules.CategoriesArg(selected, Categories.Count),
            GroupByCategory, GroupByOptions);

        _last = report;
        Replace(ItemNodes, SoldItemsRules.ItemNodes(report, GroupByCategory));
        Replace(OptionNodes, SoldItemsRules.OptionNodes(report));
        SummaryText = $"{report.Totals.Count} item(ns) · {report.Totals.Qty} unidade(s) · receita {DriverSettlementRules.Money(report.Totals.Revenue)}";
        HasSearched = true;
        OnPropertyChanged(nameof(NoItems));
        OnPropertyChanged(nameof(NoOptions));
    }

    private static void Replace(ObservableCollection<SoldNode> target, IEnumerable<SoldNode> nodes)
    {
        target.Clear();
        foreach (var n in nodes) target.Add(n);
    }

    [RelayCommand]
    private void SelectAllCategories()
    {
        foreach (var c in Categories) c.IsSelected = true;
    }

    [RelayCommand]
    private void ClearCategories()
    {
        foreach (var c in Categories) c.IsSelected = false;
    }

    [RelayCommand]
    private void Export()
    {
        if (_last is null || _last.Items.Count == 0)
        {
            _dialogs.Info("Não há itens para exportar. Faça uma busca primeiro.");
            return;
        }
        var dialog = new Microsoft.Win32.SaveFileDialog
        {
            Title = "Exportar itens vendidos",
            Filter = "CSV (*.csv)|*.csv",
            FileName = $"itens-vendidos-{DateTime.Today:yyyy-MM-dd}.csv",
        };
        if (dialog.ShowDialog() != true) return;
        try
        {
            File.WriteAllText(dialog.FileName, SoldItemsRules.ToCsv(_last), new System.Text.UTF8Encoding(true));
        }
        catch (Exception ex)
        {
            ErrorMessage = $"Não foi possível salvar o arquivo: {ex.Message}";
        }
    }
}
