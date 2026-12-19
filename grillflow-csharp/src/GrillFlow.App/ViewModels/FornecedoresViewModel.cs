using System.Collections.ObjectModel;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.App.Services;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;

namespace GrillFlow.App.ViewModels;

/// <summary>Cadastro de fornecedores (nome, CPF/CNPJ, contato, telefone, e-mail e observações).</summary>
public sealed partial class FornecedoresViewModel : ViewModelBase
{
    private readonly GrillApiService _api;
    private readonly IDialogService _dialogs;

    public FornecedoresViewModel(GrillApiService api, IDialogService dialogs)
    {
        _api = api;
        _dialogs = dialogs;
    }

    public ObservableCollection<Supplier> Suppliers { get; } = new();

    [ObservableProperty]
    [NotifyPropertyChangedFor(nameof(IsEditing), nameof(FormTitle), nameof(SaveLabel))]
    private Supplier? editing;

    public bool IsEditing => Editing != null;
    public string FormTitle => IsEditing ? $"Editando: {Editing!.Name}" : "Novo fornecedor";
    public string SaveLabel => IsEditing ? "Salvar alterações" : "Adicionar fornecedor";

    [ObservableProperty] private string nameText = "";
    [ObservableProperty] private string documentText = "";
    [ObservableProperty] private string contactText = "";
    [ObservableProperty] private string phoneText = "";
    [ObservableProperty] private string emailText = "";
    [ObservableProperty] private string notesText = "";

    [RelayCommand]
    private async Task LoadAsync() => await RunBusyAsync(ReloadAsync);

    private async Task ReloadAsync()
    {
        var list = await _api.GetSuppliersAsync();
        Suppliers.Clear();
        foreach (var s in list) Suppliers.Add(s);
    }

    private void ResetForm()
    {
        Editing = null;
        NameText = DocumentText = ContactText = PhoneText = EmailText = NotesText = "";
    }

    [RelayCommand]
    private void Edit(Supplier? supplier)
    {
        if (supplier is null) return;
        ErrorMessage = null;
        Editing = supplier;
        NameText = supplier.Name;
        DocumentText = SupplierRules.FormatDocument(supplier.Document);
        ContactText = supplier.Contact ?? "";
        PhoneText = SupplierRules.FormatPhone(supplier.Phone);
        EmailText = supplier.Email ?? "";
        NotesText = supplier.Notes ?? "";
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
        if (SupplierRules.Validate(NameText, DocumentText, PhoneText, EmailText) is { } error)
        {
            ErrorMessage = error;
            return;
        }

        var editingId = Editing?.Id;
        var name = NameText.Trim();
        var document = StoreProfileRules.Digits(DocumentText);
        var phone = StoreProfileRules.Digits(PhoneText);
        var email = EmailText.Trim();
        var contact = ContactText.Trim();
        var notes = NotesText.Trim();

        await RunBusyAsync(async () =>
        {
            if (editingId is null)
                await _api.CreateSupplierAsync(new { name, document, contact, phone, email, notes });
            else
                await _api.UpdateSupplierAsync(new { id = editingId, name, document, contact, phone, email, notes });
            await ReloadAsync();
        });
        if (ErrorMessage is null) ResetForm();
    }

    [RelayCommand]
    private async Task RemoveAsync(Supplier? supplier)
    {
        if (supplier is null) return;
        if (!_dialogs.Confirm($"Apagar o fornecedor \"{supplier.Name}\"?", "Apagar fornecedor")) return;
        await RunBusyAsync(async () =>
        {
            await _api.RemoveSupplierAsync(supplier.Id);
            await ReloadAsync();
        });
        if (Editing?.Id == supplier.Id) ResetForm();
    }
}
