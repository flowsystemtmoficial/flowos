using System.Collections.ObjectModel;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.App.Services;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;

namespace GrillFlow.App.ViewModels;

/// <summary>Cadastro das formas de pagamento: criar, editar, ativar/desativar e ordenar.</summary>
public sealed partial class FormasPagamentoViewModel : ViewModelBase
{
    private readonly GrillApiService _api;
    private readonly IDialogService _dialogs;

    public FormasPagamentoViewModel(GrillApiService api, IDialogService dialogs)
    {
        _api = api;
        _dialogs = dialogs;
        selectedType = PaymentTypes.Label("other");
    }

    private static readonly BankAccount NoAccount = new() { Id = "", Name = "(Nenhuma)" };

    public ObservableCollection<PaymentMethod> Methods { get; } = new();
    public ObservableCollection<BankAccount> Accounts { get; } = new() { NoAccount };

    [ObservableProperty] private bool allowsChange;
    [ObservableProperty] private string feeText = "0";
    [ObservableProperty] private string daysText = "0";
    [ObservableProperty] private BankAccount selectedAccount = NoAccount;
    public IReadOnlyList<string> TypeOptions { get; } = PaymentTypes.All.Select(t => t.Label).ToList();

    [ObservableProperty]
    [NotifyPropertyChangedFor(nameof(IsEditing), nameof(FormTitle), nameof(SaveLabel))]
    private PaymentMethod? editing;

    [ObservableProperty] private string nameText = "";
    [ObservableProperty] private string selectedType;

    [ObservableProperty] private bool isFormOpen;

    public bool IsEditing => Editing != null;
    public string FormTitle => IsEditing ? $"Editando: {Editing!.Name}" : "Nova forma de pagamento";
    public string SaveLabel => IsEditing ? "Salvar alterações" : "Adicionar";

    [RelayCommand]
    private void New()
    {
        ErrorMessage = null;
        ResetForm();
        IsFormOpen = true;
    }

    [RelayCommand]
    private async Task LoadAsync() => await RunBusyAsync(ReloadAsync);

    private async Task ReloadAsync()
    {
        var list = await _api.GetAllPaymentMethodsAsync();
        try
        {
            var accounts = await _api.GetBankAccountsAsync();
            Accounts.Clear();
            Accounts.Add(NoAccount);
            foreach (var a in accounts) Accounts.Add(a);
            SelectedAccount = Accounts.FirstOrDefault(a => a.Id == Editing?.BankAccountId) ?? NoAccount;
        }
        catch { /* sem a lista de contas o cadastro continua; só não dá para escolher a conta */ }
        Methods.Clear();
        var position = 1;
        foreach (var m in list) { m.Position = position++; Methods.Add(m); }
    }

    private void ResetForm()
    {
        Editing = null;
        NameText = "";
        SelectedType = PaymentTypes.Label("other");
        AllowsChange = false;
        FeeText = "0";
        DaysText = "0";
        SelectedAccount = NoAccount;
        IsFormOpen = false;
    }

    // Dinheiro dá troco por padrão ao escolher o tipo (o usuário ainda pode mudar).
    partial void OnSelectedTypeChanged(string value)
    {
        if (!IsEditing) AllowsChange = PaymentTypes.CodeOf(value) == "cash";
    }

    [RelayCommand]
    private void Edit(PaymentMethod? method)
    {
        if (method is null) return;
        ErrorMessage = null;
        Editing = method;
        IsFormOpen = true;
        NameText = method.Name;
        SelectedType = PaymentTypes.Label(method.Type);
        AllowsChange = method.AllowsChange;
        FeeText = method.FeePercent.ToString("0.##", Pt);
        DaysText = method.ReceiveDays.ToString();
        SelectedAccount = Accounts.FirstOrDefault(a => a.Id == method.BankAccountId) ?? NoAccount;
    }

    private static readonly System.Globalization.CultureInfo Pt = new("pt-BR");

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
        if (name.Length == 0) { ErrorMessage = "Informe o nome da forma de pagamento."; return; }
        var type = PaymentTypes.CodeOf(SelectedType);
        var current = Editing;

        if (!decimal.TryParse(FeeText.Trim().Replace('.', ','), System.Globalization.NumberStyles.Number, Pt, out var fee)
            || fee < 0 || fee > 100)
        { ErrorMessage = "Taxa inválida: informe um valor entre 0 e 100."; return; }
        if (!int.TryParse(DaysText.Trim(), out var days) || days < 0 || days > 365)
        { ErrorMessage = "Dias para recebimento inválidos: informe de 0 a 365."; return; }

        var model = new PaymentMethod
        {
            Id = current?.Id ?? "",
            Name = name,
            Type = type,
            Active = current?.Active ?? true,
            FeePercent = Math.Round(fee, 2),
            ReceiveDays = days,
            BankAccountId = string.IsNullOrEmpty(SelectedAccount?.Id) ? null : SelectedAccount.Id,
            AllowsChange = AllowsChange,
        };

        await RunBusyAsync(async () =>
        {
            if (current is null) await _api.CreatePaymentMethodAsync(model);
            else await _api.UpdatePaymentMethodAsync(model);
            await ReloadAsync();
        });
        if (ErrorMessage is null) ResetForm();
    }

    [RelayCommand]
    private async Task ToggleActiveAsync(PaymentMethod? method)
    {
        if (method is null) return;
        if (method.Active && !_dialogs.Confirm(
                $"Desativar \"{method.Name}\"? Ela deixa de aparecer no PDV; as vendas antigas continuam como estão.",
                "Desativar forma de pagamento")) return;
        await RunBusyAsync(async () =>
        {
            await _api.UpdatePaymentMethodAsync(method.Id, method.Name, method.Type, !method.Active);
            await ReloadAsync();
        });
    }

    [RelayCommand] private Task MoveUpAsync(PaymentMethod? method) => MoveAsync(method, -1);
    [RelayCommand] private Task MoveDownAsync(PaymentMethod? method) => MoveAsync(method, 1);

    private async Task MoveAsync(PaymentMethod? method, int delta)
    {
        if (method is null) return;
        var index = Methods.IndexOf(method);
        var target = index + delta;
        if (index < 0 || target < 0 || target >= Methods.Count) return;
        var ids = Methods.Select(m => m.Id).ToList();
        (ids[index], ids[target]) = (ids[target], ids[index]);
        await RunBusyAsync(async () =>
        {
            await _api.ReorderPaymentMethodsAsync(ids);
            await ReloadAsync();
        });
    }
}
