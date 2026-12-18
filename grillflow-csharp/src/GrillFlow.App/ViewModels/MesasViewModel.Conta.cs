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

/// <summary>Mesas: ciclo da conta (abrir, pedir conta, cancelar, fechar, fundir).</summary>
public sealed partial class MesasViewModel
{
    [RelayCommand]
    private void GoToCaixa() => _nav.Navigate("Caixa");

    [RelayCommand]
    private async Task OpenTableAsync()
    {
        if (IsCaixaBlocked || SelectedTable == null) return;
        var tableNo = SelectedTable.TableNumber;
        var waiter = NormalizeWaiterName(SelectedWaiter);
        var payload = new { tableNumber = tableNo, waiterName = waiter };
        await RunBusyAsync(async () =>
        {
            var result = await _sync.MutateAsync(
                "grill:openTable",
                payload,
                ct => _api.OpenTableAsync(tableNo, waiter, ct));
            await RefreshCoreAsync(reloadMenu: false);
            if (result.QueuedOffline)
                ShowToast(result.Message ?? "Mesa aberta offline");
            else if (waiter != null)
                ShowToast($"Mesa {tableNo} · {waiter}");
        });
    }

    [RelayCommand]
    private async Task RequestBillAsync()
    {
        if (SelectedTable == null) return;
        var tableNo = SelectedTable.TableNumber;
        await RunBusyAsync(async () =>
        {
            var result = await _sync.MutateAsync(
                "grill:requestBill",
                new { tableNumber = tableNo },
                ct => _api.RequestBillAsync(tableNo, ct));
            await RefreshCoreAsync(reloadMenu: false);
            ShowToast(result.QueuedOffline
                ? $"Conta pedida offline — Mesa {tableNo}"
                : $"Conta solicitada — Mesa {tableNo}");
        });
    }

    [RelayCommand]
    private async Task CancelTableAsync()
    {
        if (SelectedTable == null || !CanCancelTable) return;
        var tableNo = SelectedTable.TableNumber;
        if (!_dialogs.Confirm(
                $"Cancelar mesa {tableNo}?\n\nA mesa volta a Livre e os pedidos abertos são descartados (sem pagamento)."))
            return;

        await RunBusyAsync(async () =>
        {
            var payload = new { tableNumber = tableNo };
            var result = await _sync.MutateAsync(
                "grill:cancelTable",
                payload,
                async ct =>
                {
                    try
                    {
                        await _api.CancelTableAsync(tableNo, ct);
                    }
                    catch
                    {
                        // API antiga sem cancelTable — libera via close sem pagamento
                        await _api.CloseTableAsync(tableNo, null, ct);
                    }
                });

            await RefreshCoreAsync(reloadMenu: false);
            ShowToast(result.QueuedOffline
                ? $"Mesa {tableNo} cancelada (offline)"
                : $"Mesa {tableNo} cancelada");
        });
    }

    [RelayCommand]
    private async Task CloseTableAsync()
    {
        if (SelectedTable == null) return;

        var waiterOnTable = NormalizeWaiterName(SelectedTable.WaiterName)
            ?? NormalizeWaiterName(SelectedWaiter);
        if (waiterOnTable == null)
        {
            ErrorMessage = "Defina o garçom da mesa antes de finalizar.";
            _dialogs.Info("Defina o garçom da mesa antes de finalizar.");
            return;
        }

        // Garante garçom persistido se só estava selecionado no combo
        if (string.IsNullOrWhiteSpace(SelectedTable.WaiterName))
        {
            var tableNoSet = SelectedTable.TableNumber;
            await RunBusyAsync(async () =>
            {
                await _sync.MutateAsync(
                    "grill:setTableWaiter",
                    new { tableNumber = tableNoSet, waiterName = waiterOnTable },
                    ct => _api.SetTableWaiterAsync(tableNoSet, waiterOnTable, ct));
                await RefreshCoreAsync(reloadMenu: false);
            });
        }

        if (!_dialogs.Confirm($"Fechar mesa {SelectedTable.TableNumber}?")) return;

        var guestsText = _dialogs.Prompt("Quantas pessoas na mesa?", "Divisão da conta", "2");
        var guestCount = 1;
        if (int.TryParse(guestsText, out var g) && g > 0)
            guestCount = Math.Clamp(g, 1, 99);

        var customer = _dialogs.Prompt("Nome do cliente (opcional):", "Cliente", "");
        var customerName = string.IsNullOrWhiteSpace(customer) ? null : customer.Trim();

        var config = await _api.GetConfigAsync();
        var payment = _dialogs.PickPayment(config?.PaymentMethods ?? [], $"Pagamento — Mesa {SelectedTable.TableNumber}");
        if (payment == null) return;

        var tableNo = SelectedTable.TableNumber;
        var waiter = waiterOnTable;
        var openedAt = ResolveOpenedAt(SelectedTable);
        var linesSnapshot = await BuildConsumptionLinesAsync(tableNo);
        var subtotal = linesSnapshot.Sum(l => l.LineTotal);
        if (subtotal <= 0 && SelectedTable.Total > 0)
            subtotal = SelectedTable.Total;
        var serviceFee = payment.ServiceFee;
        var discount = payment.Discount;
        var total = subtotal + serviceFee - discount;
        if (total < 0) total = 0;

        var paymentPayload = new
        {
            tableNumber = tableNo,
            paymentMethodId = payment.PaymentMethodId,
            paymentMethodName = payment.PaymentMethodName,
            paymentType = payment.PaymentType,
            serviceFee,
            discount,
            isOnCredit = payment.IsOnCredit,
        };

        await RunBusyAsync(async () =>
        {
            var result = await _sync.MutateAsync(
                "grill:closeTable",
                paymentPayload,
                ct => _api.CloseTableAsync(tableNo, paymentPayload, ct));

            var storeName = string.IsNullOrWhiteSpace(_branding.AppName) ? "GrillFlow" : _branding.AppName;
            _print.PrintConsumptionReceipt(new ConsumptionReceipt
            {
                StoreName = storeName,
                TableNumber = tableNo,
                CustomerName = customerName,
                WaiterName = waiter,
                OpenedAt = openedAt,
                ClosedAt = DateTime.Now,
                GuestCount = guestCount,
                Lines = linesSnapshot,
                Subtotal = subtotal,
                ServiceFee = serviceFee,
                Discount = discount,
                Total = total,
                PaymentMethodName = payment.PaymentMethodName,
                OfflinePending = result.QueuedOffline,
            });

            await RefreshCoreAsync(reloadMenu: false);
            if (result.QueuedOffline)
                ShowToast(result.Message ?? "Fechamento salvo offline");
            else
                ShowToast($"Mesa {tableNo} fechada — cupom impresso");
        });
    }

    private async Task<List<ConsumptionLine>> BuildConsumptionLinesAsync(int tableNo)
    {
        var fromPanel = OrderLines
            .Select(l => new ConsumptionLine(l.Nome, l.Quantidade, l.UnitPrice, l.LineTotal))
            .Where(l => !string.IsNullOrWhiteSpace(l.Name) && l.Qty > 0)
            .ToList();
        if (fromPanel.Count > 0)
            return fromPanel;

        // Painel vazio (parse/cache) — puxa pedidos ativos de novo antes de imprimir.
        try
        {
            var orders = await _sync.GetActiveOrdersAsync();
            return orders
                .Where(o => o.TableNumber == tableNo)
                .SelectMany(o => o.ParsedItems())
                .Select(i => new ConsumptionLine(
                    string.IsNullOrWhiteSpace(i.Nome) ? "Item" : i.Nome,
                    Math.Max(1, i.EffectiveQty),
                    i.Preco,
                    i.LineTotal))
                .ToList();
        }
        catch
        {
            return [];
        }
    }

    private static DateTime? ResolveOpenedAt(GrillTable table)
    {
        var ms = table.OpenedAt ?? table.UpdatedAt;
        if (ms is not long v || v <= 0) return null;
        return v > 10_000_000_000L
            ? DateTimeOffset.FromUnixTimeMilliseconds(v).LocalDateTime
            : DateTimeOffset.FromUnixTimeSeconds(v).LocalDateTime;
    }

    [RelayCommand]
    private async Task MergeAsync()
    {
        if (SelectedTable == null) return;
        var targetText = _dialogs.Prompt("Número da mesa destino:", "Fundir mesas");
        if (!int.TryParse(targetText, out var target)) return;
        var source = SelectedTable.TableNumber;
        await RunBusyAsync(async () =>
        {
            var result = await _sync.MutateAsync(
                "grill:mergeTables",
                new
                {
                    sourceTableNumber = source,
                    targetTableNumber = target,
                    sourceTable = source,
                    targetTable = target,
                },
                ct => _api.MergeTablesAsync(source, target, ct));
            await RefreshCoreAsync(reloadMenu: false);
            if (result.QueuedOffline)
                ShowToast(result.Message ?? "Fusão salva offline");
        });
    }
}
