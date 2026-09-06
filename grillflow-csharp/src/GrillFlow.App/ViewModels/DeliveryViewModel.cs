using System.Collections.ObjectModel;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.App.Services;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;
using GrillFlow.Offline;

namespace GrillFlow.App.ViewModels;

public sealed partial class DeliveryViewModel : ViewModelBase
{
    private readonly GrillApiService _api;
    private readonly SyncEngineAdapter _sync;
    private readonly IDialogService _dialogs;

    public ObservableCollection<DeliveryOrder> Orders { get; } = new();

    [ObservableProperty]
    private DeliveryOrder? selected;

    [ObservableProperty]
    private string customerName = "";

    [ObservableProperty]
    private string phone = "";

    [ObservableProperty]
    private string address = "";

    [ObservableProperty]
    private decimal total;

    [ObservableProperty]
    private string notes = "";

    public DeliveryViewModel(GrillApiService api, SyncEngineAdapter sync, IDialogService dialogs)
    {
        _api = api;
        _sync = sync;
        _dialogs = dialogs;
    }

    [RelayCommand]
    private async Task LoadAsync() => await RunBusyAsync(async () =>
    {
        Orders.Clear();
        try
        {
            foreach (var o in await _api.GetDeliveriesAsync()) Orders.Add(o);
        }
        catch (Exception ex) when (NetworkErrors.IsTransient(ex))
        {
            foreach (var o in _sync.GetCachedDeliveries()) Orders.Add(o);
            ErrorMessage = "Delivery offline — último sync";
        }
    });

    [RelayCommand]
    private async Task CreateAsync()
    {
        if (string.IsNullOrWhiteSpace(CustomerName))
        {
            ErrorMessage = "Informe o cliente";
            return;
        }
        var order = new
        {
            customerName = CustomerName,
            phone = Phone,
            address = Address,
            total = Total,
            notes = Notes,
            items = Array.Empty<object>(),
        };
        await RunBusyAsync(async () =>
        {
            var result = await _sync.MutateAsync(
                "grill:delivery:create",
                order,
                ct => _api.CreateDeliveryAsync(order, ct));
            CustomerName = Phone = Address = Notes = "";
            Total = 0;
            if (result.QueuedOffline)
                ErrorMessage = result.Message;
            await LoadAsync();
        });
    }

    [RelayCommand]
    private async Task SetStatusAsync(string status)
    {
        if (Selected == null) return;
        var id = Selected.Id;
        await RunBusyAsync(async () =>
        {
            var result = await _sync.MutateAsync(
                "grill:delivery:updateStatus",
                new { id, status },
                ct => _api.UpdateDeliveryStatusAsync(id, status, ct));
            if (result.QueuedOffline)
                ErrorMessage = result.Message;
            await LoadAsync();
        });
    }
}
