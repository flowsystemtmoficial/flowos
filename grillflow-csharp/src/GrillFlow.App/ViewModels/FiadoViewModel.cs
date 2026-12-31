using System.Collections.ObjectModel;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.App.Services;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;

namespace GrillFlow.App.ViewModels;

public sealed partial class FiadoViewModel : ViewModelBase
{
    private readonly GrillApiService _api;
    private readonly IDialogService _dialogs;

    public ObservableCollection<AccountReceivable> Items { get; } = new();

    [ObservableProperty]
    private AccountReceivable? selected;

    public FiadoViewModel(GrillApiService api, IDialogService dialogs)
    {
        _api = api;
        _dialogs = dialogs;
    }

    [RelayCommand]
    private async Task LoadAsync() => await RunBusyAsync(ReloadAsync);

    // RunBusyAsync ignora chamadas com a tela ocupada: quem já está dentro dele recarrega por aqui.
    private async Task ReloadAsync()
    {
        Items.Clear();
        foreach (var i in await _api.GetAccountsReceivableAsync()) Items.Add(i);
    }

    [RelayCommand]
    private async Task PayAsync()
    {
        if (Selected == null) return;
        var text = _dialogs.Prompt("Valor a receber:", defaultValue: Selected.Amount.ToString("0.00"));
        if (!decimal.TryParse(text, out var amount)) return;
        await RunBusyAsync(async () =>
        {
            // config:get (e não a lista do cadastro): o operador de caixa também recebe fiado.
            var methods = (await _api.GetConfigAsync())?.PaymentMethods
                .Where(m => m.Active && m.Type != "credit_account").ToList() ?? new();
            if (methods.Count == 0) methods = OrderScreenViewModel.DefaultPaymentMethods()
                .Where(m => m.Type != "credit_account").ToList();
            var picked = _dialogs.PickOrType("Forma de pagamento:", "Receber fiado", methods.Select(m => m.Name).ToList())?.Trim();
            if (picked is null) return;
            var method = methods.FirstOrDefault(m => string.Equals(m.Name, picked, StringComparison.OrdinalIgnoreCase))
                ?? throw new InvalidOperationException("Escolha uma forma de pagamento da lista.");
            await _api.PayReceivableAsync(Selected.Id, amount, method);
            await ReloadAsync();
        });
    }
}
