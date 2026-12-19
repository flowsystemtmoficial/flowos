using System.Collections.ObjectModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.App.Services;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;

namespace GrillFlow.App.ViewModels;

/// <summary>Cadastro de canais de venda (telefone, iFood, balcão…) usados nos pedidos de delivery.</summary>
public sealed partial class CanaisVendaViewModel : ViewModelBase
{
    private readonly GrillApiService _api;
    private readonly IDialogService _dialogs;

    public CanaisVendaViewModel(GrillApiService api, IDialogService dialogs)
    {
        _api = api;
        _dialogs = dialogs;
    }

    public ObservableCollection<SalesChannel> Channels { get; } = new();

    [RelayCommand]
    private async Task LoadAsync() => await RunBusyAsync(ReloadAsync);

    private async Task ReloadAsync()
    {
        var list = await _api.GetSalesChannelsAsync();
        Channels.Clear();
        foreach (var c in list) Channels.Add(c);
    }

    [RelayCommand]
    private async Task AddAsync()
    {
        var name = _dialogs.Prompt("Nome do canal de venda:", "Novo canal");
        if (string.IsNullOrWhiteSpace(name)) return;
        await RunBusyAsync(async () =>
        {
            await _api.CreateSalesChannelAsync(name.Trim());
            await ReloadAsync();
        });
    }

    [RelayCommand]
    private async Task RenameAsync(SalesChannel? channel)
    {
        if (channel is null || string.IsNullOrWhiteSpace(channel.Id)) return;
        var name = _dialogs.Prompt("Novo nome do canal:", "Renomear canal", channel.Name);
        if (string.IsNullOrWhiteSpace(name) || name.Trim() == channel.Name) return;
        await RunBusyAsync(async () =>
        {
            await _api.RenameSalesChannelAsync(channel.Id, name.Trim());
            await ReloadAsync();
        });
    }

    [RelayCommand]
    private async Task RemoveAsync(SalesChannel? channel)
    {
        if (channel is null || string.IsNullOrWhiteSpace(channel.Id)) return;
        if (!_dialogs.Confirm($"Remover o canal \"{channel.Name}\"?", "Remover canal")) return;
        await RunBusyAsync(async () =>
        {
            await _api.RemoveSalesChannelAsync(channel.Id);
            await ReloadAsync();
        });
    }
}
