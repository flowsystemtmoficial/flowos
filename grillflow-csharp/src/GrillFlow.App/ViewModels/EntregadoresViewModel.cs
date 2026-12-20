using System.Collections.ObjectModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.App.Services;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;

namespace GrillFlow.App.ViewModels;

/// <summary>Cadastro de entregadores (o servidor só desativa ao remover; pedidos antigos guardam o nome).</summary>
public sealed partial class EntregadoresViewModel : ViewModelBase
{
    private readonly GrillApiService _api;
    private readonly IDialogService _dialogs;

    public EntregadoresViewModel(GrillApiService api, IDialogService dialogs)
    {
        _api = api;
        _dialogs = dialogs;
    }

    public ObservableCollection<Driver> Items { get; } = new();

    [RelayCommand]
    private async Task LoadAsync() => await RunBusyAsync(ReloadAsync);

    private async Task ReloadAsync()
    {
        var list = await _api.GetDriversAsync();
        Items.Clear();
        foreach (var d in list) Items.Add(d);
    }

    [RelayCommand]
    private async Task AddAsync()
    {
        var name = _dialogs.Prompt("Nome do entregador:", "Novo entregador");
        if (string.IsNullOrWhiteSpace(name)) return;
        await RunBusyAsync(async () =>
        {
            await _api.CreateDriverAsync(name.Trim());
            await ReloadAsync();
        });
    }

    [RelayCommand]
    private async Task RemoveAsync(Driver? driver)
    {
        if (driver is null || string.IsNullOrWhiteSpace(driver.Id)) return;
        if (!_dialogs.Confirm($"Remover o entregador \"{driver.Name}\"?", "Remover entregador")) return;
        await RunBusyAsync(async () =>
        {
            await _api.RemoveDriverAsync(driver.Id);
            await ReloadAsync();
        });
    }
}
