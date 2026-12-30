using System.Collections.ObjectModel;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.App.Services;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;

namespace GrillFlow.App.ViewModels;

public sealed partial class PlansViewModel : ViewModelBase
{
    private readonly GrillApiService _api;
    private readonly IDialogService _dialogs;

    public ObservableCollection<InvoiceDto> Invoices { get; } = new();

    [ObservableProperty]
    private SubscriptionInfo? subscription;

    [ObservableProperty]
    private string? pixPayload;

    public PlansViewModel(GrillApiService api, IDialogService dialogs)
    {
        _api = api;
        _dialogs = dialogs;
    }

    [RelayCommand]
    private async Task LoadAsync() => await RunBusyAsync(ReloadAsync);

    // RunBusyAsync ignora chamadas com a tela ocupada: quem já está dentro dele recarrega por aqui.
    private async Task ReloadAsync()
    {
        Subscription = await _api.GetSubscriptionAsync();
        Invoices.Clear();
        foreach (var i in await _api.GetInvoicesAsync()) Invoices.Add(i);
    }

    [RelayCommand]
    private async Task ActivateAsync(string plan) => await RunBusyAsync(async () =>
    {
        await _api.ActivatePlanAsync(plan);
        await ReloadAsync();
        _dialogs.Info($"Plano {plan} solicitado.");
    });

    [RelayCommand]
    private async Task CreatePaymentAsync() => await RunBusyAsync(async () =>
    {
        var result = await _api.CreatePaymentAsync(new { plan = "premium" });
        PixPayload = System.Text.Json.JsonSerializer.Serialize(result, new System.Text.Json.JsonSerializerOptions { WriteIndented = true });
        await ReloadAsync();
    });
}
