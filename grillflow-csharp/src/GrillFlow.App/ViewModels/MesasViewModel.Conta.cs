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

        // Pagamentos parciais já recebidos: o servidor só cancela com confirmação explícita.
        var received = 0m;
        try
        {
            received = (await _api.GetTablePaymentsAsync(tableNo)).Sum(p => p.Amount);
        }
        catch
        {
            // servidor sem o recurso ou sem rede: segue o cancelamento normal
        }
        var discard = received > 0;

        var message = discard
            ? $"Cancelar mesa {tableNo}?\n\nJá foram registrados {received.ToString("C", Pt)} em pagamentos. " +
              "Ao cancelar, esses pagamentos são DESCARTADOS (devolva o valor ao cliente) e os pedidos abertos são perdidos."
            : $"Cancelar mesa {tableNo}?\n\nA mesa volta a Livre e os pedidos abertos são descartados (sem pagamento).";
        if (!_dialogs.Confirm(message))
            return;

        // Motivos cadastrados em Opções da loja; sem lista (offline/servidor antigo) cancela sem motivo.
        string? reason = null;
        try
        {
            var reasons = (await _api.GetCancelReasonsAsync()).Select(r => r.Name).ToList();
            if (reasons.Count > 0)
            {
                reason = _dialogs.PickOrType($"Motivo do cancelamento da mesa {tableNo} (escolha ou digite outro):",
                    "Cancelar mesa", reasons);
                if (reason == null) return;
                reason = string.IsNullOrWhiteSpace(reason) ? null : reason.Trim();
            }
        }
        catch
        {
            // segue sem motivo
        }

        await RunBusyAsync(async () =>
        {
            var payload = new { tableNumber = tableNo, discardPayments = discard, reason };
            var result = await _sync.MutateAsync(
                "grill:cancelTable",
                payload,
                async ct =>
                {
                    try
                    {
                        if (discard) await _api.CancelTableDiscardingPaymentsAsync(tableNo, reason, ct);
                        else await _api.CancelTableAsync(tableNo, reason, ct);
                    }
                    catch
                    {
                        // API antiga sem cancelTable — libera via close sem pagamento
                        await _api.CloseTableAsync(tableNo, null, ct);
                    }
                });

            // Venda cancelada: o que não foi enviado cai junto.
            CartLines.Clear();
            RefreshCartTotals();
            await RefreshCoreAsync(reloadMenu: false);
            ShowToast(result.QueuedOffline
                ? $"Mesa {tableNo} cancelada (offline)"
                : $"Mesa {tableNo} cancelada");
        });
    }

    /// <summary>Botão "Fechar conta": valida e abre a tela de fechamento (pagamentos parciais/divisão).</summary>
    [RelayCommand]
    private async Task CloseTableAsync()
    {
        if (SelectedTable == null || IsCaixaBlocked || !CanHandleMoney) return;

        if (CartLines.Count > 0)
        {
            switch (_dialogs.AskUnsentItems(
                        $"A mesa {SelectedTable.TableNumber} tem itens que ainda não foram para a cozinha.",
                        "Enviar e fechar", "Descartar e fechar", "Continuar na mesa"))
            {
                case UnsentChoice.Send:
                    if (!await SendCartCoreAsync()) return;
                    break;
                case UnsentChoice.Discard:
                    EmptyCart();
                    break;
                default:
                    return;
            }
            // Mesa que continuou livre (nada enviado antes) não tem conta para fechar.
            if (SelectedTable == null || SelectedTable.StatusKey == "livre") return;
        }

        if (OrderLines.Count == 0)
        {
            _dialogs.Info("A mesa não tem itens. Use \"Cancelar venda\" para liberá-la.");
            return;
        }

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

        await OpenCheckoutAsync();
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
        if (CartLines.Count > 0)
        {
            _dialogs.Info("Envie ou descarte os itens não enviados antes de trocar de mesa.");
            return;
        }
        var targetText = _dialogs.Prompt("Número da nova mesa:", "Trocar mesa");
        if (!int.TryParse(targetText, out var target) || target <= 0) return;
        var source = SelectedTable.TableNumber;
        if (target == source) return;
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
                    moveIfFree = true,
                },
                ct => _api.MergeTablesAsync(source, target, moveIfFree: true, ct));
            // A tela segue o pedido para a nova mesa.
            _userSelectedTableNumber = target;
            await RefreshCoreAsync(reloadMenu: false);
            ShowToast(result.QueuedOffline
                ? $"Troca para a mesa {target} salva offline"
                : $"Agora na mesa {target}");
        });
    }
}
