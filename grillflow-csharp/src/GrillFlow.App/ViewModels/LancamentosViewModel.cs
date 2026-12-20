using System.Collections.ObjectModel;
using System.Globalization;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.App.Services;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;

namespace GrillFlow.App.ViewModels;

/// <summary>
/// Lançamentos financeiros: receitas e despesas (a pagar / a receber) por período, com vencimento,
/// situação (paga ou não), conta e método de pagamento. Pagar um lançamento movimenta o saldo da conta.
/// </summary>
public sealed partial class LancamentosViewModel : ViewModelBase
{
    private static readonly CultureInfo PtBr = new("pt-BR");
    private const string NoCategory = "(sem categoria)";
    private const string NoSupplier = "(sem fornecedor)";
    private const string AllCategories = "Todas";
    private const string Fmt = "dd/MM/yyyy";

    private readonly GrillApiService _api;
    private readonly IDialogService _dialogs;
    private List<FinanceCategory> _categories = [];
    private List<LedgerEntry> _loaded = [];
    private bool _ready;
    private bool _syncingPeriod;

    public LancamentosViewModel(GrillApiService api, IDialogService dialogs)
    {
        _api = api;
        _dialogs = dialogs;
        FormCategoryOptions.Add(NoCategory);
        FilterCategoryOptions.Add(AllCategories);
        SupplierOptions.Add(NoSupplier);
        ApplyPreset(PresetMonth);
        ResetForm();
    }

    public const string PresetToday = "hoje";
    public const string PresetWeek = "semana";
    public const string PresetMonth = "mes";
    public const string PresetCustom = "custom";

    public ObservableCollection<LedgerEntry> Entries { get; } = new();
    public ObservableCollection<string> FilterCategoryOptions { get; } = new();
    public ObservableCollection<string> FormCategoryOptions { get; } = new();
    public ObservableCollection<BankAccount> Accounts { get; } = new();
    public ObservableCollection<string> SupplierOptions { get; } = new();
    public IReadOnlyList<string> DateBasisOptions { get; } = ["Data de vencimento", "Data de emissão", "Data de pagamento"];
    public IReadOnlyList<string> PaymentMethodOptions { get; } =
        ["Dinheiro", "PIX", "Boleto", "Transferência", "Cartão Débito", "Cartão Crédito"];

    // Período
    [ObservableProperty] private string fromText = "";
    [ObservableProperty] private string toText = "";
    [ObservableProperty] private string periodLabel = "";
    [ObservableProperty] private string periodPreset = PresetMonth;
    [ObservableProperty] private string selectedDateBasis = "Data de vencimento";

    // Filtros: tipo (all | payable | receivable), situação (all | paid | unpaid)
    [ObservableProperty] private string typeFilter = "all";
    [ObservableProperty] private string statusFilter = "all";
    [ObservableProperty] private string selectedFilterCategory = AllCategories;
    [ObservableProperty] private string searchText = "";

    // Totais do período filtrado
    [ObservableProperty] private string incomeText = DriverSettlementRules.Money(0);
    [ObservableProperty] private string expenseText = DriverSettlementRules.Money(0);
    [ObservableProperty] private string balanceText = DriverSettlementRules.Money(0);
    [ObservableProperty] private bool balanceNegative;

    // Menu "+" (Despesa / Receita / Transferência) e modal do lançamento
    [ObservableProperty] private bool isMenuOpen;
    [ObservableProperty] private bool isFormOpen;

    /// <summary>true = transferência entre contas (modal próprio: origem, destino, valor, data).</summary>
    [ObservableProperty]
    [NotifyPropertyChangedFor(nameof(FormTitle), nameof(IsEntryForm))]
    private bool isTransferForm;

    /// <summary>"Detalhar": mostra emissão, vencimento e pagamento separados em vez de uma só data.</summary>
    [ObservableProperty] private bool showDetails;
    [ObservableProperty] private BankAccount? targetAccount;
    [ObservableProperty] private string selectedSupplier = NoSupplier;

    [ObservableProperty]
    [NotifyPropertyChangedFor(nameof(IsEditing), nameof(FormTitle), nameof(SaveLabel))]
    private LedgerEntry? editing;

    /// <summary>true = despesa (a pagar); false = receita (a receber).</summary>
    [ObservableProperty]
    [NotifyPropertyChangedFor(nameof(FormTitle))]
    private bool isExpense = true;
    [ObservableProperty] private string selectedFormCategory = NoCategory;
    [ObservableProperty] private string descriptionText = "";
    [ObservableProperty] private string amountText = "";
    [ObservableProperty] private string dateText = "";
    [ObservableProperty] private string dueDateText = "";
    [ObservableProperty] private bool formPaid;
    [ObservableProperty] private string paidDateText = "";
    [ObservableProperty] private BankAccount? selectedAccount;
    [ObservableProperty] private string paymentMethodText = "";

    public bool IsEditing => Editing != null;
    public bool IsEntryForm => !IsTransferForm;
    public string FormTitle => IsTransferForm ? "Nova Transferência"
        : $"{(IsEditing ? "Editar" : "Nova")} {(IsExpense ? "Despesa" : "Receita")}";
    public string SaveLabel => "SALVAR";
    public bool IsEmpty => Entries.Count == 0;
    public bool IsCustomPeriod => PeriodPreset == PresetCustom;

    // Chips (RadioButton): o grupo escreve nas propriedades bool, que atualizam a string.
    public bool IsTypeAll { get => TypeFilter == "all"; set { if (value) TypeFilter = "all"; } }
    public bool IsTypePayable { get => TypeFilter == "payable"; set { if (value) TypeFilter = "payable"; } }
    public bool IsTypeReceivable { get => TypeFilter == "receivable"; set { if (value) TypeFilter = "receivable"; } }
    public bool IsStatusAll { get => StatusFilter == "all"; set { if (value) StatusFilter = "all"; } }
    public bool IsStatusPaid { get => StatusFilter == "paid"; set { if (value) StatusFilter = "paid"; } }
    public bool IsStatusUnpaid { get => StatusFilter == "unpaid"; set { if (value) StatusFilter = "unpaid"; } }
    public bool IsPresetToday { get => PeriodPreset == PresetToday; set { if (value) SetPreset(PresetToday); } }
    public bool IsPresetWeek { get => PeriodPreset == PresetWeek; set { if (value) SetPreset(PresetWeek); } }
    public bool IsPresetMonth { get => PeriodPreset == PresetMonth; set { if (value) SetPreset(PresetMonth); } }
    public bool IsPresetCustom { get => PeriodPreset == PresetCustom; set { if (value) SetPreset(PresetCustom); } }

    partial void OnTypeFilterChanged(string value)
    {
        OnPropertyChanged(nameof(IsTypeAll)); OnPropertyChanged(nameof(IsTypePayable)); OnPropertyChanged(nameof(IsTypeReceivable));
        ReloadSoon();
    }

    partial void OnStatusFilterChanged(string value)
    {
        OnPropertyChanged(nameof(IsStatusAll)); OnPropertyChanged(nameof(IsStatusPaid)); OnPropertyChanged(nameof(IsStatusUnpaid));
        ReloadSoon();
    }

    partial void OnPeriodPresetChanged(string value)
    {
        OnPropertyChanged(nameof(IsCustomPeriod));
        OnPropertyChanged(nameof(IsPresetToday)); OnPropertyChanged(nameof(IsPresetWeek));
        OnPropertyChanged(nameof(IsPresetMonth)); OnPropertyChanged(nameof(IsPresetCustom));
    }

    partial void OnSelectedDateBasisChanged(string value) => ReloadSoon();
    partial void OnSelectedFilterCategoryChanged(string value) => ReloadSoon();
    partial void OnSearchTextChanged(string value) => ApplySearch();
    partial void OnIsExpenseChanged(bool value) => RebuildFormCategories();

    /// <summary>Filtros que mudam o resultado do servidor refazem a busca (depois do carregamento inicial).</summary>
    private void ReloadSoon()
    {
        if (_ready && !_syncingPeriod) _ = SearchCommand.ExecuteAsync(null);
    }

    private void RebuildFormCategories()
    {
        FormCategoryOptions.Clear();
        FormCategoryOptions.Add(NoCategory);
        foreach (var c in _categories.Where(c => c.IsExpense == IsExpense)) FormCategoryOptions.Add(c.Name);
        SelectedFormCategory = NoCategory;
    }

    // —— Período ——

    private void SetPreset(string preset)
    {
        if (PeriodPreset == preset) return;
        ApplyPreset(preset);
        if (preset != PresetCustom) ReloadSoon();
    }

    private void ApplyPreset(string preset)
    {
        var today = DateTime.Today;
        _syncingPeriod = true;
        PeriodPreset = preset;
        switch (preset)
        {
            case PresetToday:
                SetRange(today, today);
                break;
            case PresetWeek:
                var monday = today.AddDays(-(((int)today.DayOfWeek + 6) % 7));
                SetRange(monday, monday.AddDays(6));
                break;
            case PresetMonth:
                var first = new DateTime(today.Year, today.Month, 1);
                SetRange(first, first.AddMonths(1).AddDays(-1));
                break;
            default:
                if (string.IsNullOrWhiteSpace(FromText)) SetRange(today, today);
                break;
        }
        _syncingPeriod = false;
    }

    private void SetRange(DateTime from, DateTime to)
    {
        FromText = from.ToString(Fmt, PtBr);
        ToText = to.ToString(Fmt, PtBr);
        PeriodLabel = BuildLabel(from, to);
    }

    private static string BuildLabel(DateTime from, DateTime to) =>
        from.Date == to.Date
            ? from.ToString("d 'de' MMM", PtBr)
            : $"{from.ToString("d 'de' MMM", PtBr)} - {to.ToString("d 'de' MMM", PtBr)}";

    [RelayCommand]
    private async Task ShiftPeriodAsync(string? direction)
    {
        var dir = direction == "prev" ? -1 : 1;
        if (!DateTime.TryParseExact(FromText, Fmt, PtBr, DateTimeStyles.None, out var from)
            || !DateTime.TryParseExact(ToText, Fmt, PtBr, DateTimeStyles.None, out var to))
        {
            ErrorMessage = "Período inválido (use dd/mm/aaaa).";
            return;
        }
        _syncingPeriod = true;
        switch (PeriodPreset)
        {
            case PresetToday: SetRange(from.AddDays(dir), from.AddDays(dir)); break;
            case PresetWeek: SetRange(from.AddDays(7 * dir), to.AddDays(7 * dir)); break;
            case PresetMonth:
                var first = new DateTime(from.Year, from.Month, 1).AddMonths(dir);
                SetRange(first, first.AddMonths(1).AddDays(-1));
                break;
            default:
                var span = (to - from).Days + 1;
                SetRange(from.AddDays(span * dir), to.AddDays(span * dir));
                break;
        }
        _syncingPeriod = false;
        await SearchAsync();
    }

    // —— Dados ——

    [RelayCommand]
    private async Task LoadAsync() => await RunBusyAsync(async () =>
    {
        _ready = false;
        _categories = await _api.GetFinanceCategoriesAsync();
        FilterCategoryOptions.Clear();
        FilterCategoryOptions.Add(AllCategories);
        foreach (var c in _categories.OrderBy(c => c.Name, StringComparer.CurrentCultureIgnoreCase)) FilterCategoryOptions.Add(c.Name);
        SelectedFilterCategory = AllCategories;
        RebuildFormCategories();

        var accounts = await _api.GetBankAccountsAsync();
        Accounts.Clear();
        foreach (var a in accounts) Accounts.Add(a);
        SelectedAccount ??= Accounts.FirstOrDefault(a => a.IsDefault) ?? Accounts.FirstOrDefault();

        var suppliers = await _api.GetSuppliersAsync();
        SupplierOptions.Clear();
        SupplierOptions.Add(NoSupplier);
        foreach (var sp in suppliers.OrderBy(x => x.Name, StringComparer.CurrentCultureIgnoreCase)) SupplierOptions.Add(sp.Name);

        await SearchCoreAsync();
        _ready = true;
    });

    [RelayCommand]
    private async Task SearchAsync() => await RunBusyAsync(SearchCoreAsync);

    private string DateBasisKey => SelectedDateBasis switch
    {
        "Data de emissão" => "issue",
        "Data de pagamento" => "paid",
        _ => "due",
    };

    private async Task SearchCoreAsync()
    {
        if (DriverSettlementRules.ValidateRange(FromText, ToText, out var from, out var to) is { } error)
        {
            ErrorMessage = error;
            return;
        }
        if (DateTime.TryParseExact(FromText, Fmt, PtBr, DateTimeStyles.None, out var f)
            && DateTime.TryParseExact(ToText, Fmt, PtBr, DateTimeStyles.None, out var t))
            PeriodLabel = BuildLabel(f, t);

        var type = TypeFilter switch { "payable" => LedgerEntry.ExpenseType, "receivable" => LedgerEntry.IncomeType, _ => null };
        var status = StatusFilter == "all" ? null : StatusFilter;
        var category = SelectedFilterCategory == AllCategories ? null : SelectedFilterCategory;
        var result = await _api.GetLedgerAsync(from, to, type, category, status, DateBasisKey);

        _loaded = result.Entries;
        IncomeText = DriverSettlementRules.Money(result.Income);
        ExpenseText = DriverSettlementRules.Money(result.Expense);
        BalanceText = DriverSettlementRules.Money(result.Balance);
        BalanceNegative = result.Balance < 0;
        ApplySearch();
    }

    /// <summary>Busca por descrição, conta, categoria ou método no que já foi carregado.</summary>
    private void ApplySearch()
    {
        var term = SearchText.Trim();
        Entries.Clear();
        foreach (var e in _loaded)
        {
            if (term.Length == 0
                || e.Description.Contains(term, StringComparison.CurrentCultureIgnoreCase)
                || e.BankAccountName.Contains(term, StringComparison.CurrentCultureIgnoreCase)
                || e.Category.Contains(term, StringComparison.CurrentCultureIgnoreCase)
                || e.SupplierName.Contains(term, StringComparison.CurrentCultureIgnoreCase)
                || e.PaymentMethod.Contains(term, StringComparison.CurrentCultureIgnoreCase))
                Entries.Add(e);
        }
        OnPropertyChanged(nameof(IsEmpty));
    }

    // —— Formulário ——

    private void ResetForm()
    {
        var today = DateTime.Today.ToString(Fmt, PtBr);
        Editing = null;
        IsExpense = true;
        DescriptionText = AmountText = PaymentMethodText = "";
        DateText = DueDateText = PaidDateText = today;
        FormPaid = false;
        ShowDetails = false;
        IsTransferForm = false;
        SelectedSupplier = NoSupplier;
        TargetAccount = null;
        SelectedFormCategory = NoCategory;
        SelectedAccount = Accounts.FirstOrDefault(a => a.IsDefault) ?? Accounts.FirstOrDefault();
    }

    [RelayCommand]
    private void ToggleMenu() => IsMenuOpen = !IsMenuOpen;

    [RelayCommand]
    private void ToggleDetails() => ShowDetails = !ShowDetails;

    /// <summary>kind: expense | income | transfer (itens do menu "+").</summary>
    [RelayCommand]
    private void New(string? kind)
    {
        IsMenuOpen = false;
        ErrorMessage = null;
        ResetForm();
        if (kind == "transfer")
        {
            IsTransferForm = true;
            TargetAccount = Accounts.FirstOrDefault(a => a.Id != SelectedAccount?.Id);
        }
        else IsExpense = kind != "income";
        IsFormOpen = true;
    }

    [RelayCommand]
    private void Edit(LedgerEntry? entry)
    {
        if (entry is null) return;
        if (!entry.CanEdit) return;
        ErrorMessage = null;
        ResetForm();
        Editing = entry;
        IsExpense = !entry.IsIncome;
        if (!string.IsNullOrWhiteSpace(entry.Category))
        {
            if (!FormCategoryOptions.Contains(entry.Category)) FormCategoryOptions.Add(entry.Category);
            SelectedFormCategory = entry.Category;
        }
        DescriptionText = entry.Description;
        AmountText = entry.Amount.ToString("0.00", PtBr);
        DateText = DriverSettlementRules.DayToBr(entry.Day);
        DueDateText = entry.DueText;
        FormPaid = entry.IsPaid;
        PaidDateText = entry.IsPaid && entry.PaidText.Length > 0 ? entry.PaidText : DateTime.Today.ToString(Fmt, PtBr);
        PaymentMethodText = entry.PaymentMethod;
        SelectedAccount = Accounts.FirstOrDefault(a => a.Id == entry.BankAccountId) ?? SelectedAccount;
        SelectedSupplier = SupplierOptions.Contains(entry.SupplierName) ? entry.SupplierName : NoSupplier;
        ShowDetails = DateText != DueDateText || (FormPaid && PaidDateText != DateText);
        IsFormOpen = true;
    }

    [RelayCommand]
    private void Cancel()
    {
        ErrorMessage = null;
        CloseForm();
    }

    [RelayCommand]
    private async Task SaveAsync()
    {
        if (!PriceAdjustment.TryParseAmount(AmountText, out var amount) || amount <= 0)
        { ErrorMessage = "Informe o valor."; return; }
        if (!DriverSettlementRules.TryBrToIso(DateText, out var date)) { ErrorMessage = "Data inválida (use dd/mm/aaaa)."; return; }

        if (IsTransferForm)
        {
            if (SelectedAccount is null || TargetAccount is null) { ErrorMessage = "Escolha a conta de origem e a de destino."; return; }
            if (SelectedAccount.Id == TargetAccount.Id) { ErrorMessage = "Origem e destino devem ser contas diferentes."; return; }
            var fromId = SelectedAccount.Id;
            var toId = TargetAccount.Id;
            var note = DescriptionText.Trim();
            await RunBusyAsync(async () =>
            {
                await _api.CreateLedgerTransferAsync(fromId, toId, amount, date, note);
                await LoadAccountsAsync();
                await SearchCoreAsync();
            });
            if (ErrorMessage is null) CloseForm();
            return;
        }

        if (string.IsNullOrWhiteSpace(DescriptionText)) { ErrorMessage = "Informe a descrição do lançamento."; return; }

        // Sem "Detalhar", a data única vale para emissão, vencimento e pagamento.
        var dueDate = date;
        string? paidDate = FormPaid ? date : null;
        if (ShowDetails)
        {
            if (!DriverSettlementRules.TryBrToIso(DueDateText, out dueDate)) { ErrorMessage = "Vencimento inválido (use dd/mm/aaaa)."; return; }
            if (FormPaid)
            {
                if (!DriverSettlementRules.TryBrToIso(PaidDateText, out var pd)) { ErrorMessage = "Data de pagamento inválida (use dd/mm/aaaa)."; return; }
                paidDate = pd;
            }
        }
        if (FormPaid && SelectedAccount is null) { ErrorMessage = "Escolha a conta para lançar como pago."; return; }

        var type = IsExpense ? LedgerEntry.ExpenseType : LedgerEntry.IncomeType;
        var category = SelectedFormCategory == NoCategory ? "" : SelectedFormCategory;
        var description = DescriptionText.Trim();
        var bankAccountId = SelectedAccount?.Id;
        var paymentMethod = PaymentMethodText.Trim();
        var supplierName = SelectedSupplier == NoSupplier ? "" : SelectedSupplier;
        var paid = FormPaid;
        var editingId = Editing?.Id;

        await RunBusyAsync(async () =>
        {
            if (editingId is null)
                await _api.CreateLedgerEntryAsync(new { type, amount, description, category, date, dueDate, paid, paidDate, bankAccountId, paymentMethod, supplierName });
            else
                await _api.UpdateLedgerEntryAsync(new { id = editingId, type, amount, description, category, date, dueDate, paid, paidDate, bankAccountId, paymentMethod, supplierName });
            await LoadAccountsAsync();
            await SearchCoreAsync();
        });
        if (ErrorMessage is null) CloseForm();
    }

    private void CloseForm()
    {
        IsFormOpen = false;
        ResetForm();
    }

    /// <summary>Recarrega as contas (o saldo muda ao pagar/transferir).</summary>
    private async Task LoadAccountsAsync()
    {
        var keep = SelectedAccount?.Id;
        var accounts = await _api.GetBankAccountsAsync();
        Accounts.Clear();
        foreach (var a in accounts) Accounts.Add(a);
        SelectedAccount = Accounts.FirstOrDefault(a => a.Id == keep) ?? Accounts.FirstOrDefault(a => a.IsDefault) ?? Accounts.FirstOrDefault();
    }

    // —— Ações da linha ——

    /// <summary>Não pago → paga na conta do lançamento (ou na padrão), hoje. Pago → desfaz.</summary>
    [RelayCommand]
    private async Task TogglePaidAsync(LedgerEntry? entry)
    {
        if (entry is null) return;
        if (entry.IsPaid)
        {
            if (!_dialogs.Confirm($"Marcar \"{entry.Description}\" como não pago?\nO saldo da conta volta ao que era.", "Desfazer pagamento")) return;
            await RunBusyAsync(async () =>
            {
                await _api.SetLedgerPaidAsync(entry.Id, false, null, null, null);
                await SearchCoreAsync();
            });
            return;
        }

        var account = Accounts.FirstOrDefault(a => a.Id == entry.BankAccountId)
                      ?? Accounts.FirstOrDefault(a => a.IsDefault) ?? Accounts.FirstOrDefault();
        if (account is null) { ErrorMessage = "Cadastre uma conta em Contas antes de marcar como pago."; return; }
        var paidDate = DateTime.Today.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture);
        await RunBusyAsync(async () =>
        {
            await _api.SetLedgerPaidAsync(entry.Id, true, account.Id, paidDate, entry.PaymentMethod);
            await SearchCoreAsync();
        });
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
        if (Editing?.Id == entry.Id) Cancel();
    }
}
