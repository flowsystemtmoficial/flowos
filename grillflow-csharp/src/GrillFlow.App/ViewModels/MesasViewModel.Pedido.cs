using System.Collections.ObjectModel;
using System.Globalization;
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
    private static readonly CultureInfo Pt = CultureInfo.GetCultureInfo("pt-BR");

    /// <summary>Itens escolhidos e ainda não enviados à cozinha.</summary>
    public ObservableCollection<CartLineViewModel> CartLines { get; } = new();

    /// <summary>Itens já enviados, agrupados pelo horário do pedido.</summary>
    public ObservableCollection<SentOrderGroup> SentGroups { get; } = new();

    [ObservableProperty]
    private bool showSentItems = true;

    [ObservableProperty]
    private bool hasCart;

    [ObservableProperty]
    private string cartTotalText = "";

    private void RefreshOrderPanel()
    {
        FilteredOrders.Clear();
        OrderLines.Clear();
        SentGroups.Clear();
        if (SelectedTable == null) return;

        var tableOrders = Orders
            .Where(o => o.TableNumber == SelectedTable.TableNumber)
            .OrderBy(o => o.CreatedAt ?? 0)
            .ToList();

        foreach (var o in tableOrders)
            FilteredOrders.Add(o);

        foreach (var o in tableOrders)
        {
            var items = o.ParsedItems();
            // Pedidos com items[] vazio (após remoção) não devem virar linha fantasma "Pedido R$ 0,00"
            if (items.Count == 0)
                continue;

            var group = new List<MesaOrderLine>();
            foreach (var item in items)
            {
                var line = new MesaOrderLine
                {
                    OrderId = o.Id,
                    LineId = item.LineId,
                    Nome = string.IsNullOrWhiteSpace(item.Nome) ? "Item" : item.Nome,
                    Quantidade = item.EffectiveQty,
                    UnitPrice = item.Preco,
                    LineTotal = item.LineTotal,
                    Status = o.Status,
                    SortKey = o.CreatedAt ?? 0,
                    Note = string.IsNullOrWhiteSpace(item.Observacao) ? null : item.Observacao.Trim(),
                };
                group.Add(line);
                OrderLines.Add(line);
            }
            SentGroups.Add(new SentOrderGroup(FormatOrderTime(o.CreatedAt), group));
        }

        // Fechamento aberto: o refresh de 3 s pode ter trazido itens novos.
        if (IsCheckoutOpen) RebuildCheckoutItems();
    }

    private static string FormatOrderTime(long? createdAt)
    {
        if (createdAt is not long ms || ms <= 0) return "";
        var dt = ms > 10_000_000_000L
            ? DateTimeOffset.FromUnixTimeMilliseconds(ms).LocalDateTime
            : DateTimeOffset.FromUnixTimeSeconds(ms).LocalDateTime;
        return dt.ToString("dd/MM/yyyy 'às' HH:mm", Pt);
    }

    // ── Carrinho ────────────────────────────────────────────────────────────────

    [RelayCommand]
    private void AddMenuItem(MenuItem? item)
    {
        if (!CanLaunchItems || item == null || SelectedTable == null) return;
        SelectedMenuItem = item;
        var qty = Math.Max(1, Quantity);

        var existing = CartLines.FirstOrDefault(l =>
            l.MenuItemId != null && l.MenuItemId == item.Id && !l.HasNote);
        if (existing != null)
            existing.Qtd = Math.Min(999, existing.Qtd + qty);
        else
            CartLines.Add(new CartLineViewModel(item, qty));

        Quantity = 1;
        RefreshCartTotals();
    }

    [RelayCommand]
    private void IncrementCartLine(CartLineViewModel? line)
    {
        if (line == null) return;
        line.Qtd = Math.Min(999, line.Qtd + 1);
        RefreshCartTotals();
    }

    [RelayCommand]
    private void DecrementCartLine(CartLineViewModel? line)
    {
        if (line == null) return;
        if (line.Qtd <= 1) CartLines.Remove(line);
        else line.Qtd -= 1;
        RefreshCartTotals();
    }

    [RelayCommand]
    private void RemoveCartLine(CartLineViewModel? line)
    {
        if (line == null) return;
        CartLines.Remove(line);
        RefreshCartTotals();
    }

    [RelayCommand]
    private void EditCartNote(CartLineViewModel? line)
    {
        if (line == null) return;
        var note = _dialogs.Prompt($"Observação para {line.Nome}:", "Observação do item", line.Note ?? "");
        if (note == null) return;
        line.Note = string.IsNullOrWhiteSpace(note) ? null : note.Trim();
    }

    [RelayCommand]
    private void ClearCart()
    {
        CartLines.Clear();
        RefreshCartTotals();
    }

    private void RefreshCartTotals()
    {
        HasCart = CartLines.Count > 0;
        CartTotalText = CartLines.Sum(l => l.LineTotal).ToString("C", Pt);
    }

    /// <summary>Manda todo o carrinho para a cozinha em um único pedido.</summary>
    [RelayCommand]
    private async Task SendCartAsync()
    {
        if (!CanLaunchItems || SelectedTable == null || CartLines.Count == 0) return;

        var tableNo = SelectedTable.TableNumber;
        var lines = CartLines.ToList();
        var items = lines
            .Select(l => (object)new
            {
                lineId = l.LineId,
                menuItemId = l.MenuItemId,
                nome = l.Nome,
                quantidade = l.Qtd,
                qtd = l.Qtd,
                preco = l.Preco,
                observacao = l.Note,
                imageUrl = l.ImageUrl,
            })
            .ToArray();
        var payload = new { tableNumber = tableNo, items };

        await RunBusyAsync(async () =>
        {
            var result = await _sync.MutateAsync(
                "grill:placeOrder",
                payload,
                ct => _api.PlaceOrderAsync(tableNo, items, ct));

            CartLines.Clear();
            RefreshCartTotals();
            await RefreshCoreAsync(reloadMenu: false);

            var count = lines.Sum(l => l.Qtd);
            ShowToast(result.QueuedOffline
                ? $"{count} item(ns) enviados (offline)"
                : $"{count} item(ns) enviados à cozinha");

            if (!result.QueuedOffline && _printSettings.Settings.AutoPrintKitchen)
            {
                _print.PrintKitchenTicket(
                    $"Mesa {tableNo}",
                    lines.Select(l => new KitchenTicketLine(l.Nome, l.Qtd, l.Note)).ToList(),
                    SelectedWaiter);
            }
        });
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
        var note = _dialogs.Prompt($"Observação para {line.Nome}:", "Editar item", line.Note ?? "");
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
    private void PrintSentLine(MesaOrderLine? line)
    {
        if (line == null || SelectedTable == null) return;
        try
        {
            _print.PrintKitchenTicket(
                $"Mesa {SelectedTable.TableNumber} (2ª via)",
                [new KitchenTicketLine(line.Nome, line.Quantidade, line.Note)],
                SelectedWaiter);
            ShowToast($"{line.Nome} enviado para impressão");
        }
        catch (Exception ex)
        {
            ErrorMessage = GrillFlow.Core.Json.ApiErrorParser.ToUserMessage(ex.Message);
        }
    }
}
