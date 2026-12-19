using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;

namespace GrillFlow.App.ViewModels;

/// <summary>Cadastro dos dados da loja (identificação, contato, endereço e horário).</summary>
public sealed partial class DadosLojaViewModel : ViewModelBase
{
    private readonly GrillApiService _api;

    public DadosLojaViewModel(GrillApiService api) => _api = api;

    [ObservableProperty] private string name = "";
    [ObservableProperty] private string description = "";
    [ObservableProperty] private string phone = "";
    [ObservableProperty] private string whatsapp = "";
    [ObservableProperty] private string email = "";
    [ObservableProperty] private string instagram = "";
    [ObservableProperty] private string zip = "";
    [ObservableProperty] private string street = "";
    [ObservableProperty] private string number = "";
    [ObservableProperty] private string complement = "";
    [ObservableProperty] private string neighborhood = "";
    [ObservableProperty] private string city = "";
    [ObservableProperty] private string state = "";
    [ObservableProperty] private string hours = "";

    [ObservableProperty]
    private string? statusMessage;

    [RelayCommand]
    private async Task LoadAsync() => await RunBusyAsync(async () =>
    {
        var p = await _api.GetStoreProfileAsync();
        Name = p.Name; Description = p.Description; Phone = p.Phone; Whatsapp = p.Whatsapp;
        Email = p.Email; Instagram = p.Instagram; Zip = p.Zip; Street = p.Street; Number = p.Number;
        Complement = p.Complement; Neighborhood = p.Neighborhood; City = p.City; State = p.State; Hours = p.Hours;
        StatusMessage = null;
    });

    [RelayCommand]
    private async Task SaveAsync()
    {
        StatusMessage = null;
        var profile = new StoreProfile
        {
            Name = Name.Trim(), Description = Description.Trim(), Phone = Phone.Trim(), Whatsapp = Whatsapp.Trim(),
            Email = Email.Trim(), Instagram = Instagram.Trim(), Zip = Zip.Trim(), Street = Street.Trim(),
            Number = Number.Trim(), Complement = Complement.Trim(), Neighborhood = Neighborhood.Trim(),
            City = City.Trim(), State = State.Trim().ToUpperInvariant(), Hours = Hours.Trim(),
        };
        if (StoreProfileRules.Validate(profile) is { } error)
        {
            ErrorMessage = error;
            return;
        }

        await RunBusyAsync(async () => await _api.SaveStoreProfileAsync(profile));
        if (ErrorMessage is null) StatusMessage = "Dados da loja salvos.";
    }
}
