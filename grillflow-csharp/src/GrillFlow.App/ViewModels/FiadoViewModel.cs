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
            await _api.PayReceivableAsync(Selected.Id, amount);
            await ReloadAsync();
        });
    }
}
