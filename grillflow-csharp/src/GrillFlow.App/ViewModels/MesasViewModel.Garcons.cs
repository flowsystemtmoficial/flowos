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

/// <summary>Mesas: lista de garçons e atribuição à mesa.</summary>
public sealed partial class MesasViewModel
{
    private async Task LoadWaitersAsync()
    {
        try
        {
            var employees = await _api.GetEmployeesAsync();
            ApplyWaiterOptions(employees.Where(e => e.Active).Select(e => e.Name));
        }
        catch
        {
            var cached = _sync.GetCachedEmployees();
            if (cached.Count > 0)
                ApplyWaiterOptions(cached.Where(e => e.Active).Select(e => e.Name));
            else if (WaiterOptions.Count == 0)
                ApplyWaiterOptions([]);
        }
    }

    private void ApplyWaiterOptions(IEnumerable<string> names)
    {
        void Apply()
        {
            var current = SelectedWaiter;
            WaiterOptions.Clear();
            WaiterOptions.Add(SemGarcom);
            foreach (var name in names
                         .Where(n => !string.IsNullOrWhiteSpace(n))
                         .Distinct(StringComparer.OrdinalIgnoreCase)
                         .OrderBy(n => n, StringComparer.OrdinalIgnoreCase))
                WaiterOptions.Add(name.Trim());

            _suppressWaiterSync = true;
            try
            {
                SelectedWaiter = WaiterOptions.Contains(current, StringComparer.OrdinalIgnoreCase)
                    ? WaiterOptions.First(w => string.Equals(w, current, StringComparison.OrdinalIgnoreCase))
                    : SemGarcom;
            }
            finally
            {
                _suppressWaiterSync = false;
            }
            SyncWaiterFromSelectedTable();
        }

        var dispatcher = Application.Current?.Dispatcher;
        if (dispatcher != null && !dispatcher.CheckAccess())
            dispatcher.Invoke(Apply);
        else
            Apply();
    }

    private void SyncWaiterFromSelectedTable()
    {
        _suppressWaiterSync = true;
        try
        {
            var name = SelectedTable?.WaiterName?.Trim();
            if (string.IsNullOrWhiteSpace(name))
            {
                SelectedWaiter = SemGarcom;
                return;
            }

            if (!WaiterOptions.Contains(name, StringComparer.OrdinalIgnoreCase))
                WaiterOptions.Add(name);
            SelectedWaiter = WaiterOptions.First(w => string.Equals(w, name, StringComparison.OrdinalIgnoreCase));
        }
        finally
        {
            _suppressWaiterSync = false;
        }
    }

    private static string? NormalizeWaiterName(string? value) =>
        string.IsNullOrWhiteSpace(value) || string.Equals(value, SemGarcom, StringComparison.OrdinalIgnoreCase)
            ? null
            : value.Trim();

    partial void OnSelectedWaiterChanged(string value)
    {
        if (_suppressWaiterSync || SelectedTable == null) return;
        // Mesa livre: só prepara o nome; grava ao abrir.
        if (CanOpenTable) return;
        if (SelectedTable.StatusKey is not ("ocupada" or "fechando")) return;
        _ = AssignWaiterAsync();
    }

    private async Task AssignWaiterAsync()
    {
        if (SelectedTable == null) return;
        var tableNo = SelectedTable.TableNumber;
        var waiter = NormalizeWaiterName(SelectedWaiter);
        var payload = new { tableNumber = tableNo, waiterName = waiter };
        await RunBusyAsync(async () =>
        {
            var result = await _sync.MutateAsync(
                "grill:setTableWaiter",
                payload,
                ct => _api.SetTableWaiterAsync(tableNo, waiter, ct));
            await RefreshCoreAsync(reloadMenu: false);
            ShowToast(result.QueuedOffline
                ? (waiter == null ? "Garçom removido (offline)" : $"Garçom: {waiter} (offline)")
                : (waiter == null ? "Garçom removido" : $"Garçom: {waiter}"));
        });
    }
}
