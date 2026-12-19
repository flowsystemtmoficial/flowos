using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;

namespace GrillFlow.App.ViewModels;

/// <summary>Cadastro dos dados fiscais (razão social, CNPJ, inscrições, regime e endereço fiscal).</summary>
public sealed partial class DadosFiscaisViewModel : ViewModelBase
{
    private readonly GrillApiService _api;

    public DadosFiscaisViewModel(GrillApiService api) => _api = api;

    public IReadOnlyList<TaxRegimeOption> Regimes => FiscalProfileRules.Regimes;

    [ObservableProperty] private string legalName = "";
    [ObservableProperty] private string tradeName = "";
    [ObservableProperty] private string cnpj = "";
    [ObservableProperty] private string stateRegistration = "";
    [ObservableProperty] private string municipalRegistration = "";
    [ObservableProperty] private string taxRegime = "";
    [ObservableProperty] private string zip = "";
    [ObservableProperty] private string street = "";
    [ObservableProperty] private string number = "";
    [ObservableProperty] private string complement = "";
    [ObservableProperty] private string neighborhood = "";
    [ObservableProperty] private string city = "";
    [ObservableProperty] private string state = "";

    [ObservableProperty]
    private string? statusMessage;

    [RelayCommand]
    private async Task LoadAsync() => await RunBusyAsync(async () =>
    {
        var p = await _api.GetFiscalProfileAsync();
        LegalName = p.LegalName; TradeName = p.TradeName; Cnpj = FormatCnpj(p.Cnpj);
        StateRegistration = p.StateRegistration; MunicipalRegistration = p.MunicipalRegistration;
        TaxRegime = p.TaxRegime ?? ""; Zip = p.Zip; Street = p.Street; Number = p.Number;
        Complement = p.Complement; Neighborhood = p.Neighborhood; City = p.City; State = p.State;
        StatusMessage = null;
    });

    [RelayCommand]
    private async Task SaveAsync()
    {
        StatusMessage = null;
        var profile = new FiscalProfile
        {
            LegalName = LegalName.Trim(), TradeName = TradeName.Trim(), Cnpj = StoreProfileRules.Digits(Cnpj),
            StateRegistration = StateRegistration.Trim(), MunicipalRegistration = MunicipalRegistration.Trim(),
            TaxRegime = TaxRegime ?? "", Zip = Zip.Trim(), Street = Street.Trim(), Number = Number.Trim(),
            Complement = Complement.Trim(), Neighborhood = Neighborhood.Trim(), City = City.Trim(),
            State = State.Trim().ToUpperInvariant(),
        };
        if (FiscalProfileRules.Validate(profile) is { } error)
        {
            ErrorMessage = error;
            return;
        }

        await RunBusyAsync(async () => await _api.SaveFiscalProfileAsync(profile));
        if (ErrorMessage is null)
        {
            Cnpj = FormatCnpj(profile.Cnpj);
            StatusMessage = "Dados fiscais salvos.";
        }
    }

    private static string FormatCnpj(string? raw)
    {
        var d = StoreProfileRules.Digits(raw);
        return d.Length == 14 ? $"{d[..2]}.{d[2..5]}.{d[5..8]}/{d[8..12]}-{d[12..]}" : d;
    }
}
