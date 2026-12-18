using System.Collections.ObjectModel;
using System.Windows;
using System.Windows.Threading;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.App.Converters;
using GrillFlow.App.Services;
using GrillFlow.Core;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;

namespace GrillFlow.App.ViewModels;

/// <summary>Mesas: painel do pedido (lançar, remover itens).</summary>
public sealed partial class MesasViewModel
{
    private void RefreshOrderPanel()
    {
        FilteredOrders.Clear();
        OrderLines.Clear();
        if (SelectedTable == null) return;

        var tableOrders = Orders
            .Where(o => o.TableNumber == SelectedTable.TableNumber)
            .OrderByDescending(o => o.CreatedAt ?? 0)
            .ToList();

        foreach (var o in tableOrders)
            FilteredOrders.Add(o);

        var lines = new List<MesaOrderLine>();
        foreach (var o in tableOrders)
        {
            var items = o.ParsedItems();
            // Pedidos com items[] vazio (após remoção) não devem virar linha fantasma "Pedido R$ 0,00"
            if (items.Count == 0)
                continue;

            foreach (var item in items)
            {
                lines.Add(new MesaOrderLine
                {
                    OrderId = o.Id,
                    LineId = item.LineId,
                    Nome = string.IsNullOrWhiteSpace(item.Nome) ? "Item" : item.Nome,
                    Quantidade = item.EffectiveQty,
                    UnitPrice = item.Preco,
                    LineTotal = item.LineTotal,
                    Status = o.Status,
                    SortKey = o.CreatedAt ?? 0,
                });
            }
        }

        foreach (var line in lines)
            OrderLines.Add(line);
    }

    [RelayCommand]
    private async Task AddMenuItemAsync(MenuItem? item)
    {
        if (!CanLaunchItems || item == null || SelectedTable == null) return;
        SelectedMenuItem = item;
        var qty = Math.Max(1, Quantity);
        var tableNo = SelectedTable.TableNumber;
        var itemName = item.Nome;
        var lineId = Guid.NewGuid().ToString("N");
        var payload = new
        {
            tableNumber = tableNo,
            items = new[]
            {
                new
                {
                    lineId,
                    menuItemId = item.Id,
                    nome = item.Nome,
                    quantidade = qty,
                    qtd = qty,
                    preco = item.Preco,
                    imageUrl = item.ImagemUrl,
                }
            }
        };
        await RunBusyAsync(async () =>
        {
            var result = await _sync.MutateAsync(
                "grill:placeOrder",
                payload,
                ct => _api.PlaceOrderAsync(tableNo, payload.items, ct));
            Quantity = 1;
            await RefreshCoreAsync(reloadMenu: false);
            ShowToast(result.QueuedOffline
                ? $"{qty}× {itemName} (offline)"
                : $"{qty}× {itemName} adicionada");
            if (!result.QueuedOffline && _printSettings.Settings.AutoPrintKitchen)
            {
                _print.PrintKitchenTicket(
                    $"Mesa {tableNo}",
                    [new KitchenTicketLine(itemName, qty)],
                    SelectedWaiter);
            }
        });
    }

    [RelayCommand]
    private async Task PlaceOrderAsync()
    {
        if (SelectedTable == null || SelectedMenuItem == null) return;
        await AddMenuItemAsync(SelectedMenuItem);
    }

    [RelayCommand]
    private async Task RemoveOrderLineAsync(MesaOrderLine? line)
    {
        if (line == null || !line.CanRemove || SelectedTable == null || !CanLaunchItems) return;
        if (!_dialogs.Confirm($"Remover 1× {line.Nome}?")) return;

        var tableNo = SelectedTable.TableNumber;
        var payload = new
        {
            tableNumber = tableNo,
            itemName = line.Nome,
            itemPrice = line.UnitPrice,
            lineId = line.LineId,
        };

        await RunBusyAsync(async () =>
        {
            var result = await _sync.MutateAsync(
                "grill:removeOrderItem",
                payload,
                ct => _api.RemoveOrderItemAsync(tableNo, line.Nome, line.UnitPrice, line.LineId, ct));
            await RefreshCoreAsync(reloadMenu: false);
            ShowToast(result.QueuedOffline
                ? $"1× {line.Nome} removida (offline)"
                : $"1× {line.Nome} removida");
        });
    }
}
