using System.Collections.ObjectModel;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.App.Services;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;

namespace GrillFlow.App.ViewModels;

/// <summary>Contas: a pagar (despesas com vencimento) e a receber (fiado, tela existente).</summary>
public sealed partial class ContasViewModel : ViewModelBase
{
    private const string NoSupplier = "(sem fornecedor)";
    private const string NoCategory = "(sem categoria)";

    private readonly GrillApiService _api;
    private readonly IDialogService _dialogs;
    private Dictionary<string, Supplier> _suppliersByName = new(StringComparer.OrdinalIgnoreCase);

    public ContasViewModel(GrillApiService api, IDialogService dialogs, FiadoViewModel receber, BankAccountsViewModel contas)
    {
        _api = api;
        _dialogs = dialogs;
        Receber = receber;
        Contas = contas;
        dueText = DateTime.Today.ToString("dd/MM/yyyy", new System.Globalization.CultureInfo("pt-BR"));
    }

    /// <summary>Aba "A receber": a tela de fiado já existente.</summary>
    public FiadoViewModel Receber { get; }

    /// <summary>Aba "Contas": cadastro de contas financeiras (Cofre, Banco…).</summary>
    public BankAccountsViewModel Contas { get; }

    public ObservableCollection<AccountPayable> Payables { get; } = new();
    public ObservableCollection<string> SupplierOptions { get; } = new() { NoSupplier };
    public ObservableCollection<string> CategoryOptions { get; } = new() { NoCategory };
    public IReadOnlyList<string> StatusOptions { get; } = ["Em aberto", "Vencidas", "Pagas", "Todas"];

    [ObservableProperty] private string selectedStatus = "Em aberto";

    [ObservableProperty]
    [NotifyPropertyChangedFor(nameof(IsEditing), nameof(FormTitle), nameof(SaveLabel))]
    private AccountPayable? editing;

    public bool IsEditing => Editing != null;
    public string FormTitle => IsEditing ? $"Editando: {Editing!.Description}" : "Nova conta a pagar";
    public string SaveLabel => IsEditing ? "Salvar alterações" : "Adicionar conta";

    [ObservableProperty] private string selectedSupplier = NoSupplier;
    [ObservableProperty] private string selectedCategory = NoCategory;
    [ObservableProperty] private string descriptionText = "";
    [ObservableProperty] private string amountText = "";
    [ObservableProperty] private string dueText;
    [ObservableProperty] private string notesText = "";

    public string TotalsText =>
        $"Em aberto na lista: {DriverSettlementRules.Money(Payables.Where(p => !p.IsPaid).Sum(p => p.Remaining))}" +
        $" · vencidas: {DriverSettlementRules.Money(Payables.Where(p => p.IsOverdue).Sum(p => p.Remaining))}";

    [RelayCommand]
    private async Task LoadAsync()
    {
        Receber.LoadCommand.Execute(null);
        Contas.LoadCommand.Execute(null);
        await RunBusyAsync(async () =>
        {
            await LoadOptionsAsync();
            await ReloadAsync();
        });
    }

    [RelayCommand]
    private async Task SearchAsync() => await RunBusyAsync(ReloadAsync);

    private async Task LoadOptionsAsync()
    {
        var suppliers = await _api.GetSuppliersAsync();
        _suppliersByName = suppliers.GroupBy(s => s.Name, StringComparer.OrdinalIgnoreCase)
            .ToDictionary(g => g.Key, g => g.First(), StringComparer.OrdinalIgnoreCase);
        SupplierOptions.Clear();
        SupplierOptions.Add(NoSupplier);
        foreach (var s in suppliers) SupplierOptions.Add(s.Name);

        var categories = await _api.GetFinanceCategoriesAsync();
        CategoryOptions.Clear();
        CategoryOptions.Add(NoCategory);
        foreach (var c in categories.Where(c => c.IsExpense)) CategoryOptions.Add(c.Name);
    }

    private async Task ReloadAsync()
    {
        var status = SelectedStatus switch
        {
            "Em aberto" => "aberto",
            "Vencidas" => "vencido",
            "Pagas" => "pago",
            _ => "todos",
        };
        var list = await _api.GetPayablesAsync(status);
        Payables.Clear();
        foreach (var p in list) Payables.Add(p);
        OnPropertyChanged(nameof(TotalsText));
    }

    private void ResetForm()
    {
        Editing = null;
        SelectedSupplier = NoSupplier;
        SelectedCategory = NoCategory;
        DescriptionText = AmountText = NotesText = "";
        DueText = DateTime.Today.ToString("dd/MM/yyyy", new System.Globalization.CultureInfo("pt-BR"));
    }

    [RelayCommand]
    private void Edit(AccountPayable? payable)
    {
        if (payable is null) return;
        ErrorMessage = null;
        if (!payable.CanEdit) { ErrorMessage = "Conta com pagamento não pode ser editada."; return; }
        Editing = payable;
        SelectedSupplier = !string.IsNullOrWhiteSpace(payable.SupplierName) && SupplierOptions.Contains(payable.SupplierName)
            ? payable.SupplierName : NoSupplier;
        SelectedCategory = !string.IsNullOrWhiteSpace(payable.Category) && CategoryOptions.Contains(payable.Category)
            ? payable.Category : NoCategory;
        DescriptionText = payable.Description;
        AmountText = payable.Amount.ToString("0.00", new System.Globalization.CultureInfo("pt-BR"));
        DueText = payable.DueText;
        NotesText = payable.Notes ?? "";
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
        if (string.IsNullOrWhiteSpace(DescriptionText)) { ErrorMessage = "Informe a descrição da conta."; return; }
        if (!PriceAdjustment.TryParseAmount(AmountText, out var amount) || amount <= 0)
        { ErrorMessage = "Informe o valor da conta."; return; }
        if (!DriverSettlementRules.TryBrToIso(DueText, out var due)) { ErrorMessage = "Vencimento inválido (use dd/mm/aaaa)."; return; }

        string? supplierId = SelectedSupplier != NoSupplier && _suppliersByName.TryGetValue(SelectedSupplier, out var s) ? s.Id : null;
        var category = SelectedCategory == NoCategory ? "" : SelectedCategory;
        var description = DescriptionText.Trim();
        var notes = NotesText.Trim();
        var editingId = Editing?.Id;

        await RunBusyAsync(async () =>
        {
            if (editingId is null)
                await _api.CreatePayableAsync(new { supplierId, description, category, amount, dueDate = due, notes });
            else
                await _api.UpdatePayableAsync(new { id = editingId, supplierId, description, category, amount, dueDate = due, notes });
            await ReloadAsync();
        });
        if (ErrorMessage is null) ResetForm();
    }

    [RelayCommand]
    private async Task PayAsync(AccountPayable? payable)
    {
        if (payable is null || !payable.CanPay) return;
        var text = _dialogs.Prompt($"Valor a pagar (saldo {payable.RemainingText}):", "Pagar conta",
            payable.Remaining.ToString("0.00", new System.Globalization.CultureInfo("pt-BR")));
        if (text is null) return;
        if (!PriceAdjustment.TryParseAmount(text, out var amount) || amount <= 0)
        { ErrorMessage = "Valor do pagamento inválido."; return; }

        var fromCaixa = _dialogs.Confirm(
            $"Pagar {DriverSettlementRules.Money(amount)} com o dinheiro do caixa aberto?\n\nSim = sai do caixa.\nNão = só registra o pagamento (Pix, banco).",
            "Origem do pagamento");

        await RunBusyAsync(async () =>
        {
            await _api.PayPayableAsync(payable.Id, amount, fromCaixa);
            await ReloadAsync();
        });
    }

    [RelayCommand]
    private async Task RemoveAsync(AccountPayable? payable)
    {
        if (payable is null) return;
        if (!payable.CanEdit) { ErrorMessage = "Conta com pagamento não pode ser apagada."; return; }
        if (!_dialogs.Confirm($"Apagar a conta \"{payable.Description}\"?", "Apagar conta")) return;
        await RunBusyAsync(async () =>
        {
            await _api.RemovePayableAsync(payable.Id);
            await ReloadAsync();
        });
        if (Editing?.Id == payable.Id) ResetForm();
    }
}
