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

/// <summary>Mesas: mapa/grade de mesas, seleção, filtros e flags de ação.</summary>
public sealed partial class MesasViewModel
{
    private void EnrichTableItemCounts()
    {
        var counts = new Dictionary<int, int>();
        var totals = new Dictionary<int, decimal>();
        foreach (var order in Orders)
        {
            if (order.TableNumber is not int tn) continue;
            var items = order.ParsedItems();
            var n = items.Sum(i => i.EffectiveQty);
            counts[tn] = counts.TryGetValue(tn, out var cur) ? cur + n : n;
            var sum = items.Sum(i => i.LineTotal);
            totals[tn] = totals.TryGetValue(tn, out var curT) ? curT + sum : sum;
        }

        foreach (var table in Tables)
        {
            table.ItemCount = counts.TryGetValue(table.TableNumber, out var c) ? c : 0;
            table.OrdersTotal = totals.TryGetValue(table.TableNumber, out var t) ? t : 0m;
        }
    }

    private void RebuildFilteredTables(int? preserveTableNumber = null)
    {
        var keep = preserveTableNumber ?? _userSelectedTableNumber ?? SelectedTable?.TableNumber;
        FilteredTables.Clear();
        IEnumerable<GrillTable> src = Tables;
        if (!string.IsNullOrWhiteSpace(StatusFilter))
            src = Tables.Where(t => t.DisplayStatusKey == StatusFilter);

        foreach (var t in src)
            FilteredTables.Add(t);

        if (keep is int n)
        {
            var match = FilteredTables.FirstOrDefault(t => t.TableNumber == n)
                        ?? Tables.FirstOrDefault(t => t.TableNumber == n);
            SetSelectedTablePreservingPin(match);
        }
    }

    private void SetSelectedTablePreservingPin(GrillTable? table)
    {
        _restoringSelection = true;
        try
        {
            SelectedTable = table;
        }
        finally
        {
            _restoringSelection = false;
        }
    }

    partial void OnStatusFilterChanged(string? value) => RebuildFilteredTables();

    private void MergeTableGrid(IEnumerable<GrillTable> remote)
    {
        var map = new Dictionary<int, GrillTable>();
        foreach (var t in remote)
        {
            if (t.TableNumber <= 0) continue;
            map[t.TableNumber] = t;
        }

        var layout = _orgSettings.TableNumbers.Count > 0
            ? _orgSettings.TableNumbers.ToList()
            : Enumerable.Range(1, Math.Max(1, TableCount)).ToList();

        // Inclui mesas ocupadas que não estão no layout (não some pedido aberto)
        foreach (var n in map.Keys.OrderBy(x => x))
        {
            // Mesa livre fora do layout foi removida ou renumerada: não volta ao mapa.
            var busy = map[n].StatusKey != "livre" || Orders.Any(o => o.TableNumber == n);
            if (busy && !layout.Contains(n)) layout.Add(n);
        }

        Tables.Clear();
        foreach (var n in layout)
        {
            if (map.TryGetValue(n, out var existing))
                Tables.Add(existing);
            else
            {
                Tables.Add(new GrillTable
                {
                    TableNumber = n,
                    Status = "livre",
                    CurrentTotal = 0,
                });
            }
        }
    }

    partial void OnSelectedTableChanged(GrillTable? value)
    {
        // Null costuma vir do ListBox ao limpar FilteredTables no refresh — não apaga o pin.
        if (!_restoringSelection && value != null)
            _userSelectedTableNumber = value.TableNumber;

        HasSelectedTable = value != null;
        LoadTableInfo(value);
        RefreshOrderPanel();
        UpdateSelectedSummary();
        UpdateActionFlags();
        SyncWaiterFromSelectedTable();
    }

    private void UpdateSelectedSummary()
    {
        if (SelectedTable == null)
        {
            SelectedSummary = "Selecione uma mesa";
            SelectedTotalText = "";
            ShowSelectedTotal = false;
            ElapsedText = "";
            SubtotalText = "";
            ServiceText = "";
            HasServiceFee = false;
            return;
        }

        SelectedSummary = $"Mesa {SelectedTable.TableNumber} — {SelectedTable.StatusLabel}";
        var total = SelectedTable.Total;
        if (OrderLines.Count > 0)
        {
            var linesTotal = OrderLines.Sum(l => l.LineTotal);
            if (total <= 0 || linesTotal > 0)
                total = linesTotal > 0 ? linesTotal : total;
        }

        // Itens + serviço (taxa configurada no restaurante); o desconto/acréscimo vêm na tela de pagamento.
        var fee = _orgSettings.ServiceFeeEnabled
            ? Math.Round(total * _orgSettings.ServiceFeePercent / 100m, 2, MidpointRounding.AwayFromZero)
            : 0m;
        HasServiceFee = fee > 0;
        SubtotalText = total.ToString("C", Pt);
        ServiceLabel = $"Serviço ({_orgSettings.ServiceFeePercent:0.##}%)";
        ServiceText = fee.ToString("C", Pt);

        ShowSelectedTotal = SelectedTable.StatusKey is "ocupada" or "fechando";
        SelectedTotalText = ShowSelectedTotal ? (total + fee).ToString("C", Pt) : "";

        var opened = ResolveOpenedAt(SelectedTable);
        if (opened is DateTime od)
        {
            var el = DateTime.Now - od;
            if (el < TimeSpan.Zero) el = TimeSpan.Zero;
            ElapsedText = $"{(int)el.TotalHours}h{el.Minutes}m";
        }
        else
        {
            ElapsedText = "";
        }
    }

    /// <summary>Carrega ident/pessoas só ao trocar de mesa: o refresh de 3 s não apaga o que está sendo digitado.</summary>
    private void LoadTableInfo(GrillTable? table)
    {
        if (table?.TableNumber == _infoTableNumber) return;
        _infoTableNumber = table?.TableNumber;
        _loadingInfo = true;
        try
        {
            TableIdent = table?.Ident ?? "";
            GuestCount = table?.GuestCount ?? 0;
        }
        finally
        {
            _loadingInfo = false;
        }
    }

    [RelayCommand]
    private async Task SaveTableInfoAsync()
    {
        if (_loadingInfo || SelectedTable == null) return;
        var tableNo = SelectedTable.TableNumber;
        var ident = string.IsNullOrWhiteSpace(TableIdent) ? null : TableIdent.Trim();
        var guests = Math.Clamp(GuestCount, 0, 99);
        try
        {
            await _sync.MutateAsync(
                "grill:setTableInfo",
                new { tableNumber = tableNo, ident, guestCount = guests },
                ct => _api.SetTableInfoAsync(tableNo, ident, guests, ct));
        }
        catch (Exception ex)
        {
            ErrorMessage = GrillFlow.Core.Json.ApiErrorParser.ToUserMessage(ex.Message);
        }
    }

    [RelayCommand]
    private async Task IncrementGuestsAsync()
    {
        GuestCount = Math.Min(99, GuestCount + 1);
        await SaveTableInfoAsync();
    }

    [RelayCommand]
    private async Task DecrementGuestsAsync()
    {
        GuestCount = Math.Max(0, GuestCount - 1);
        await SaveTableInfoAsync();
    }

    private void UpdateActionFlags()
    {
        if (IsCaixaBlocked)
        {
            CanOpenTable = false;
            CanCloseTable = false;
            CanCancelTable = false;
            CanRequestBill = false;
            CanMergeTables = false;
            CanLaunchItems = false;
            ActionHint = "Caixa fechado — abra o turno em Caixa & Balcão para operar as mesas";
            return;
        }

        var key = SelectedTable?.StatusKey;
        CanOpenTable = key == "livre";
        CanCloseTable = CanHandleMoney && key is "ocupada" or "fechando";
        CanCancelTable = CanHandleMoney && key is "ocupada" or "fechando";
        CanRequestBill = key == "ocupada";
        CanMergeTables = key is "ocupada" or "fechando";
        CanLaunchItems = key is "ocupada" or "fechando";
        ActionHint = key switch
        {
            "livre" => "Mesa disponível — abra para lançar pedidos",
            "ocupada" => CanHandleMoney ? "Em consumo — lance itens, cancele ou peça a conta" : "Em consumo — lance itens ou peça a conta",
            "fechando" => CanHandleMoney ? "Em pagamento — feche ao receber ou cancele a mesa" : "Em pagamento — o caixa vai receber",
            "agrupada" => "Mesa em consumo (agrupada)",
            _ => "Selecione uma mesa no mapa",
        };

        if (IsTableScreenOpen)
        {
            if (key is "ocupada" or "fechando" or "agrupada")
                _tableScreenSawActive = true;
            else if (_tableScreenSawActive)
                CloseTableScreen(); // mesa foi fechada/cancelada: volta ao mapa
        }
    }

    [RelayCommand]
    private void FilterStatus(string? key)
    {
        if (string.IsNullOrWhiteSpace(key) || string.Equals(StatusFilter, key, StringComparison.OrdinalIgnoreCase))
            StatusFilter = null;
        else
            StatusFilter = key;
    }

    /// <summary>Clique na mesa do mapa: abre a mesa (se disponível) e entra na tela da mesa.</summary>
    [RelayCommand]
    private async Task OpenTableScreenAsync(GrillTable? table)
    {
        if (IsCaixaBlocked) return;
        if (table == null || !table.CanSelect) return;
        if (SelectedTable?.TableNumber != table.TableNumber)
        {
            CartLines.Clear();
            RefreshCartTotals();
        }
        _userSelectedTableNumber = table.TableNumber;
        SelectedTable = table;
        _tableScreenSawActive = table.StatusKey != "livre";

        if (table.StatusKey == "livre")
        {
            await OpenTableAsync();
            // Falhou (erro/sem rede): continua no mapa.
            if (SelectedTable == null || SelectedTable.TableNumber != table.TableNumber ||
                SelectedTable.StatusKey == "livre")
            {
                _userSelectedTableNumber = null;
                SetSelectedTablePreservingPin(null);
                return;
            }
            _tableScreenSawActive = true;
        }

        IsTableScreenOpen = true;
    }

    [RelayCommand]
    private void BackToMap()
    {
        if (CartLines.Count > 0 &&
            !_dialogs.Confirm("Há itens não enviados à cozinha. Descartar e voltar ao mapa?", "Itens não enviados"))
            return;
        CloseTableScreen();
    }

    private void CloseTableScreen()
    {
        CartLines.Clear();
        RefreshCartTotals();
        ChargeRows.Clear();
        ShowPaymentsModal = false;
        ShowSplitModal = false;
        IsCheckoutOpen = false;
        IsTableScreenOpen = false;
        _tableScreenSawActive = false;
        _userSelectedTableNumber = null;
        SelectedTable = null;
    }
}
