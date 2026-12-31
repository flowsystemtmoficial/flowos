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

/// <summary>Mesas: pedido da mesa (carrinho "não enviados", envio à cozinha, itens enviados).</summary>
public sealed partial class MesasViewModel
{
    protected override bool HasTarget => SelectedTable != null;

    protected override void OnCartChanged() => UpdateCanCloseTable();

    private void RefreshOrderPanel()
    {
        FilteredOrders.Clear();
        var tableOrders = SelectedTable == null
            ? []
            : Orders
                .Where(o => o.TableNumber == SelectedTable.TableNumber)
                .OrderBy(o => o.CreatedAt ?? 0)
                .ToList();

        foreach (var o in tableOrders)
            FilteredOrders.Add(o);

        ShowSentOrders(tableOrders);
        UpdateCanCloseTable();

        // Fechamento aberto: o refresh de 3 s pode ter trazido itens novos.
        if (IsCheckoutOpen) RebuildCheckoutItems();
    }

    /// <summary>Envia o carrinho num único pedido, abrindo a mesa se ainda estiver livre.</summary>
    protected override async Task<bool> SendCartCoreAsync()
    {
        if (!CanLaunchItems || SelectedTable == null || CartLines.Count == 0 || IsBusy) return false;

        var table = SelectedTable;
        var tableNo = table.TableNumber;
        if (!TryResolveWaiter(table, out var waiter)) return false;

        var wasFree = table.StatusKey == "livre";
        var setWaiter = !wasFree && waiter != null && NormalizeWaiterName(table.WaiterName) == null;
        var ident = string.IsNullOrWhiteSpace(TableIdent) ? null : TableIdent.Trim();
        var guests = Math.Clamp(GuestCount, 0, 99);
        var sent = false;
        var lines = CartLines.ToList();
        var items = CartPayload(lines);
        var payload = new { tableNumber = tableNo, items };

        await RunBusyAsync(async () =>
        {
            if (wasFree)
            {
                await _sync.MutateAsync(
                    "grill:openTable",
                    new { tableNumber = tableNo, waiterName = waiter },
                    ct => _api.OpenTableAsync(tableNo, waiter, ct));
                try
                {
                    await _sync.MutateAsync(
                        "grill:setTableInfo",
                        new { tableNumber = tableNo, ident, guestCount = guests },
                        ct => _api.SetTableInfoAsync(tableNo, ident, guests, ct));
                }
                catch (Exception ex)
                {
                    // nome/pessoas não podem segurar o pedido
                    GrillFlow.Core.Logging.AppLog.Warn("Mesas", $"Nome/pessoas da mesa {tableNo} não gravados", ex);
                }
            }
            else if (setWaiter)
            {
                await _sync.MutateAsync(
                    "grill:setTableWaiter",
                    new { tableNumber = tableNo, waiterName = waiter },
                    ct => _api.SetTableWaiterAsync(tableNo, waiter, ct));
            }

            var result = await _sync.MutateAsync(
                "grill:placeOrder",
                payload,
                ct => _api.PlaceOrderAsync(tableNo, items, ct));

            sent = true;
            CartLines.Clear();
            RefreshCartTotals();

            var count = lines.Sum(l => l.Qtd);
            ShowToast(result.QueuedOffline
                ? $"{count} item(ns) enviados (offline)"
                : $"{count} item(ns) enviados");

            // A impressora é local: imprime também offline, e antes de recarregar as mesas.
            await _print.PrintKitchenIfEnabledAsync($"Mesa {tableNo}", KitchenLines(lines), waiter ?? SemGarcom);
            await RefreshCoreAsync(reloadMenu: false);
        });
        return sent;
    }

    // ── Itens já enviados ───────────────────────────────────────────────────────

    [RelayCommand]
    private async Task RemoveOrderLineAsync(MesaOrderLine? line)
    {
        if (line == null || !line.CanRemove || SelectedTable == null || !CanLaunchItems || !CanHandleMoney) return;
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

    /// <summary>Edita a observação de um item já enviado.</summary>
    [RelayCommand]
    private async Task EditSentLineAsync(MesaOrderLine? line)
    {
        if (line == null || !line.CanEdit || SelectedTable == null || !CanLaunchItems) return;
        var note = _dialogs.Prompt($"Observação para {line.Nome}:", "Editar item", line.Observacao ?? "");
        if (note == null) return;

        var tableNo = SelectedTable.TableNumber;
        var lineId = line.LineId!;
        var clean = string.IsNullOrWhiteSpace(note) ? null : note.Trim();
        var payload = new { tableNumber = tableNo, lineId, note = clean };

        await RunBusyAsync(async () =>
        {
            var result = await _sync.MutateAsync(
                "grill:setOrderItemNote",
                payload,
                ct => _api.SetOrderItemNoteAsync(tableNo, lineId, clean, ct));
            await RefreshCoreAsync(reloadMenu: false);
            ShowToast(result.QueuedOffline ? "Observação salva (offline)" : "Observação atualizada");
        });
    }

    /// <summary>Reimprime o item na cozinha (2ª via).</summary>
    [RelayCommand]
    private async Task PrintSentLineAsync(MesaOrderLine? line)
    {
        if (line == null || SelectedTable == null) return;
        try
        {
            var result = await _print.PrintKitchenTicketAsync(
                $"Mesa {SelectedTable.TableNumber} (2ª via)",
                [new KitchenTicketLine(line.Nome, line.Quantidade, line.Note)],
                SelectedWaiter,
                preview: true);
            if (result.Warning != null)
                _dialogs.Info(result.Warning, "Impressão");
            else if (result.Printed)
                ShowToast($"{line.Nome} enviado para impressão");
        }
        catch (Exception ex)
        {
            ErrorMessage = GrillFlow.Core.Json.ApiErrorParser.ToUserMessage(ex.Message);
        }
    }
}
