using System.Collections.ObjectModel;
using CommunityToolkit.Mvvm.ComponentModel;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;

namespace GrillFlow.App.ViewModels;

/// <summary>Um endereço do cliente como botão do cartão (clicar abre o pedido com ele).</summary>
public sealed record AddressOptionViewModel(CustomerCardViewModel Card, CustomerAddress Address)
{
    public string Text => Address.Display;
    public string? Reference => Address.Reference;
}

/// <summary>Cartão de cliente do resultado da busca do Delivery.</summary>
public sealed partial class CustomerCardViewModel : ObservableObject
{
    public CustomerCardViewModel(Customer customer)
    {
        Customer = customer;
        Refresh();
    }

    public Customer Customer { get; private set; }

    public string Name => Customer.Name;
    public string Phone => Customer.Phone ?? "";
    public string? Notes => string.IsNullOrWhiteSpace(Customer.Notes) ? null : Customer.Notes.Trim();
    public bool HasNotes => Notes != null;
    public bool HasAddresses => Addresses.Count > 0;

    public ObservableCollection<AddressOptionViewModel> Addresses { get; } = new();

    /// <summary>Aplica os dados salvos (depois de editar ou de mudar os endereços) sem nova ida ao servidor.</summary>
    public void Apply(CustomerDraft draft)
    {
        Customer.Name = draft.Name;
        Customer.Phone = draft.Phone;
        Customer.Email = string.IsNullOrWhiteSpace(draft.Email) ? null : draft.Email;
        Customer.Document = string.IsNullOrWhiteSpace(draft.Document) ? null : draft.Document;
        Customer.Notes = string.IsNullOrWhiteSpace(draft.Notes) ? null : draft.Notes;
        Customer.Addresses = draft.AddressList.ToList();
        Customer.Address = draft.AddressList.Count > 0 ? draft.AddressList[0].Display : null;
        Refresh();
    }

    private void Refresh()
    {
        Addresses.Clear();
        foreach (var address in Customer.AllAddresses)
            Addresses.Add(new AddressOptionViewModel(this, address));

        OnPropertyChanged(nameof(Name));
        OnPropertyChanged(nameof(Phone));
        OnPropertyChanged(nameof(Notes));
        OnPropertyChanged(nameof(HasNotes));
        OnPropertyChanged(nameof(HasAddresses));
    }
}
