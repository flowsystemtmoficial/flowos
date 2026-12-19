using System.Collections.ObjectModel;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.App.Services;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;

namespace GrillFlow.App.ViewModels;

/// <summary>Aba "Contas": cadastro de contas financeiras (Cofre, Banco, Itaú…).</summary>
public sealed partial class BankAccountsViewModel : ViewModelBase
{
    private readonly GrillApiService _api;
    private readonly IDialogService _dialogs;

    public BankAccountsViewModel(GrillApiService api, IDialogService dialogs)
    {
        _api = api;
        _dialogs = dialogs;
    }

    public ObservableCollection<BankAccount> Accounts { get; } = new();
    public IReadOnlyList<string> IconOptions => BankAccount.Icons;

    [ObservableProperty] private bool isFormOpen;

    [ObservableProperty]
    [NotifyPropertyChangedFor(nameof(IsEditing), nameof(FormTitle), nameof(SaveLabel))]
    private BankAccount? editing;

    [ObservableProperty] private string nameText = "";
    [ObservableProperty] private string selectedIcon = "banco";

    public bool IsEditing => Editing != null;
    public string FormTitle => IsEditing ? $"Editando: {Editing!.Name}" : "Nova conta";
    public string SaveLabel => IsEditing ? "Salvar alterações" : "Adicionar conta";

    public static string GlyphFor(string icon) => BankAccount.IconGlyphFor(icon);

    [RelayCommand]
    private async Task LoadAsync() => await RunBusyAsync(ReloadAsync);

    private async Task ReloadAsync()
    {
        var list = await _api.GetBankAccountsAsync();
        Accounts.Clear();
        foreach (var a in list) Accounts.Add(a);
    }

    private void CloseForm()
    {
        Editing = null;
        NameText = "";
        SelectedIcon = "banco";
        IsFormOpen = false;
    }

    [RelayCommand]
    private void Add()
    {
        ErrorMessage = null;
        Editing = null;
        NameText = "";
        SelectedIcon = "banco";
        IsFormOpen = true;
    }

    [RelayCommand]
    private void Edit(BankAccount? account)
    {
        if (account is null) return;
        ErrorMessage = null;
        Editing = account;
        NameText = account.Name;
        SelectedIcon = account.Icon;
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
        if (BankAccount.Validate(NameText) is { } error) { ErrorMessage = error; return; }
        var name = NameText.Trim();
        var icon = SelectedIcon;
        var editingId = Editing?.Id;

        await RunBusyAsync(async () =>
        {
            if (editingId is null) await _api.CreateBankAccountAsync(name, icon);
            else await _api.UpdateBankAccountAsync(editingId, name, icon);
            await ReloadAsync();
        });
        if (ErrorMessage is null) CloseForm();
    }

    [RelayCommand]
    private async Task RemoveAsync(BankAccount? account)
    {
        if (account is null) return;
        if (!account.CanDelete) { ErrorMessage = "Esta conta não pode ser apagada."; return; }
        if (!_dialogs.Confirm($"Apagar a conta \"{account.Name}\"?", "Apagar conta")) return;
        await RunBusyAsync(async () =>
        {
            await _api.RemoveBankAccountAsync(account.Id);
            await ReloadAsync();
        });
        if (Editing?.Id == account.Id) CloseForm();
    }
}
