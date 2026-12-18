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
        foreach (var order in Orders)
        {
            if (order.TableNumber is not int tn) continue;
            var n = order.ParsedItems().Sum(i => i.EffectiveQty);
            counts[tn] = counts.TryGetValue(tn, out var cur) ? cur + n : n;
        }

        foreach (var table in Tables)
            table.ItemCount = counts.TryGetValue(table.TableNumber, out var c) ? c : 0;
    }

    private void RebuildFilteredTables(int? preserveTableNumber = null)
    {
        var keep = preserveTableNumber ?? _userSelectedTableNumber ?? SelectedTable?.TableNumber;
        FilteredTables.Clear();
        IEnumerable<GrillTable> src = Tables;
        if (!string.IsNullOrWhiteSpace(StatusFilter))
            src = Tables.Where(t => t.StatusKey == StatusFilter);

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
            if (!layout.Contains(n)) layout.Add(n);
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

        ShowSelectedTotal = SelectedTable.StatusKey is "ocupada" or "fechando";
        SelectedTotalText = ShowSelectedTotal ? total.ToString("C") : "";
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
        CanCloseTable = key is "ocupada" or "fechando";
        CanCancelTable = key is "ocupada" or "fechando";
        CanRequestBill = key == "ocupada";
        CanMergeTables = key is "ocupada" or "fechando";
        CanLaunchItems = key is "ocupada" or "fechando";
        ActionHint = key switch
        {
            "livre" => "Mesa livre — abra para lançar pedidos",
            "ocupada" => "Mesa ocupada — lance itens, cancele ou peça a conta",
            "fechando" => "Conta pedida — feche ao receber ou cancele a mesa",
            "agrupada" => "Mesa agrupada",
            _ => "Selecione uma mesa no mapa",
        };
    }

    [RelayCommand]
    private void FilterStatus(string? key)
    {
        if (string.IsNullOrWhiteSpace(key) || string.Equals(StatusFilter, key, StringComparison.OrdinalIgnoreCase))
            StatusFilter = null;
        else
            StatusFilter = key;
    }

    [RelayCommand]
    private void SelectTable(GrillTable? table)
    {
        if (IsCaixaBlocked) return;
        if (table == null || !table.CanSelect) return;
        _userSelectedTableNumber = table.TableNumber;
        SelectedTable = table;
    }

    [RelayCommand]
    private async Task OpenOrSelectAsync(GrillTable? table)
    {
        if (IsCaixaBlocked) return;
        if (table == null || !table.CanSelect) return;
        _userSelectedTableNumber = table.TableNumber;
        SelectedTable = table;
        if (table.StatusKey == "livre")
            await OpenTableAsync();
    }
}
