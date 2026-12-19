using System.Collections.ObjectModel;
using System.Globalization;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.App.Services;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;

namespace GrillFlow.App.ViewModels;

/// <summary>Lançamentos financeiros: receitas e despesas avulsas por período e categoria.</summary>
public sealed partial class LancamentosViewModel : ViewModelBase
{
    private static readonly CultureInfo PtBr = new("pt-BR");
    private const string NoCategory = "(sem categoria)";
    private const string AllCategories = "Todas";

    private readonly GrillApiService _api;
    private readonly IDialogService _dialogs;
    private List<FinanceCategory> _categories = [];

    public LancamentosViewModel(GrillApiService api, IDialogService dialogs)
    {
        _api = api;
        _dialogs = dialogs;
        var today = DateTime.Today;
        fromText = new DateTime(today.Year, today.Month, 1).ToString("dd/MM/yyyy", PtBr);
        toText = today.ToString("dd/MM/yyyy", PtBr);
        dateText = toText;
        FormCategoryOptions.Add(NoCategory);
        FilterCategoryOptions.Add(AllCategories);
    }

    public ObservableCollection<LedgerEntry> Entries { get; } = new();
    public ObservableCollection<string> FilterCategoryOptions { get; } = new();
    public ObservableCollection<string> FormCategoryOptions { get; } = new();
    public IReadOnlyList<string> TypeOptions { get; } = ["Todos", "Receitas", "Despesas"];

    // Filtros
    [ObservableProperty] private string fromText;
    [ObservableProperty] private string toText;
    [ObservableProperty] private string selectedType = "Todos";
    [ObservableProperty] private string selectedFilterCategory = AllCategories;

    // Totais do período filtrado
    [ObservableProperty] private string incomeText = DriverSettlementRules.Money(0);
    [ObservableProperty] private string expenseText = DriverSettlementRules.Money(0);
    [ObservableProperty] private string balanceText = DriverSettlementRules.Money(0);
    [ObservableProperty] private bool balanceNegative;

    // Formulário de novo lançamento
    /// <summary>true = despesa; false = receita.</summary>
    [ObservableProperty] private bool isExpense = true;
    [ObservableProperty] private string selectedFormCategory = NoCategory;
    [ObservableProperty] private string descriptionText = "";
    [ObservableProperty] private string amountText = "";
    [ObservableProperty] private string dateText;

    public bool IsEmpty => Entries.Count == 0;

    partial void OnIsExpenseChanged(bool value) => RebuildFormCategories();

    private void RebuildFormCategories()
    {
        FormCategoryOptions.Clear();
        FormCategoryOptions.Add(NoCategory);
        foreach (var c in _categories.Where(c => c.IsExpense == IsExpense)) FormCategoryOptions.Add(c.Name);
        SelectedFormCategory = NoCategory;
    }

    [RelayCommand]
    private async Task LoadAsync() => await RunBusyAsync(async () =>
    {
        _categories = await _api.GetFinanceCategoriesAsync();
        FilterCategoryOptions.Clear();
        FilterCategoryOptions.Add(AllCategories);
        foreach (var c in _categories.OrderBy(c => c.Name, StringComparer.CurrentCultureIgnoreCase)) FilterCategoryOptions.Add(c.Name);
        SelectedFilterCategory = AllCategories;
        RebuildFormCategories();
        await SearchCoreAsync();
    });

    [RelayCommand]
    private async Task SearchAsync() => await RunBusyAsync(SearchCoreAsync);

    private async Task SearchCoreAsync()
    {
        if (DriverSettlementRules.ValidateRange(FromText, ToText, out var from, out var to) is { } error)
        {
            ErrorMessage = error;
            return;
        }

        var type = SelectedType switch { "Receitas" => LedgerEntry.IncomeType, "Despesas" => LedgerEntry.ExpenseType, _ => null };
        var category = SelectedFilterCategory == AllCategories ? null : SelectedFilterCategory;
        var result = await _api.GetLedgerAsync(from, to, type, category);

        Entries.Clear();
        foreach (var e in result.Entries) Entries.Add(e);
        IncomeText = DriverSettlementRules.Money(result.Income);
        ExpenseText = DriverSettlementRules.Money(result.Expense);
        BalanceText = DriverSettlementRules.Money(result.Balance);
        BalanceNegative = result.Balance < 0;
        OnPropertyChanged(nameof(IsEmpty));
    }

    [RelayCommand]
    private async Task AddAsync()
    {
        if (string.IsNullOrWhiteSpace(DescriptionText)) { ErrorMessage = "Informe a descrição do lançamento."; return; }
        if (!PriceAdjustment.TryParseAmount(AmountText, out var amount) || amount <= 0)
        { ErrorMessage = "Informe o valor do lançamento."; return; }
        if (!DriverSettlementRules.TryBrToIso(DateText, out var date)) { ErrorMessage = "Data inválida (use dd/mm/aaaa)."; return; }

        var type = IsExpense ? LedgerEntry.ExpenseType : LedgerEntry.IncomeType;
        var category = SelectedFormCategory == NoCategory ? "" : SelectedFormCategory;
        var description = DescriptionText.Trim();

        await RunBusyAsync(async () =>
        {
            await _api.CreateLedgerEntryAsync(new { type, amount, description, category, date });
            await SearchCoreAsync();
        });
        if (ErrorMessage is null)
        {
            DescriptionText = AmountText = "";
            SelectedFormCategory = NoCategory;
        }
    }

    [RelayCommand]
    private async Task RemoveAsync(LedgerEntry? entry)
    {
        if (entry is null) return;
        if (!_dialogs.Confirm(
                $"Apagar o lançamento \"{entry.Description}\" ({entry.AmountText})?\nEsta ação não pode ser desfeita.",
                "Apagar lançamento")) return;
        await RunBusyAsync(async () =>
        {
            await _api.RemoveLedgerEntryAsync(entry.Id);
            await SearchCoreAsync();
        });
    }
}
