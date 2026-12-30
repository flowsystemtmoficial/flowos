using System.Collections.ObjectModel;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.App.Services;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;

namespace GrillFlow.App.ViewModels;

public sealed partial class EstoqueViewModel : ViewModelBase
{
    private readonly GrillApiService _api;
    private readonly IDialogService _dialogs;

    public ObservableCollection<MenuItem> Items { get; } = new();

    [ObservableProperty]
    private MenuItem? selected;

    [ObservableProperty]
    private decimal adjustQty;

    [ObservableProperty]
    private string reason = "";

    public EstoqueViewModel(GrillApiService api, IDialogService dialogs)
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
        foreach (var i in await _api.GetMenuItemsAsync()) Items.Add(i);
    }

    [RelayCommand]
    private async Task AdjustAsync()
    {
        if (Selected == null) return;
        await RunBusyAsync(async () =>
        {
            await _api.StockAdjustAsync(Selected.Id, AdjustQty, Reason);
            _dialogs.Info("Estoque ajustado.");
            await ReloadAsync();
        });
    }
}
