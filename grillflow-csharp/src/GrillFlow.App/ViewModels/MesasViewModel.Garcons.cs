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
            _myWaiterName = FindMyWaiterName(employees);
            ApplyWaiterOptions(employees.Where(e => e.Active).Select(e => e.Name));
        }
        catch
        {
            var cached = _sync.GetCachedEmployees();
            _myWaiterName = FindMyWaiterName(cached);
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
            var name = NormalizeWaiterName(SelectedTable?.WaiterName)
                       ?? NormalizeWaiterName(_pendingWaiter)
                       ?? _myWaiterName;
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
        // Mesa livre: só guarda o nome; grava no primeiro envio.
        if (SelectedTable.StatusKey == "livre")
        {
            _pendingWaiter = value;
            return;
        }
        if (SelectedTable.StatusKey is not ("ocupada" or "fechando")) return;
        _ = AssignWaiterAsync();
    }

    /// <summary>Colaborador do login atual, só quando quem opera é garçom.</summary>
    private string? FindMyWaiterName(IEnumerable<Employee> employees)
    {
        var info = _session.Context?.User;
        if ((_session.User?.Role ?? info?.Role) != GrillAccess.RoleGarcom) return null;

        var email = _session.User?.Email ?? info?.Email ?? "";
        var login = email.Split('@')[0];
        var username = info?.Username;
        bool Same(string? a, string? b) =>
            !string.IsNullOrWhiteSpace(a) && string.Equals(a, b, StringComparison.OrdinalIgnoreCase);

        var active = employees.Where(e => e.Active).ToList();
        var mine = active.FirstOrDefault(e => Same(e.LoginEmail, email) || Same(e.Email, email))
                   ?? active.FirstOrDefault(e => Same(e.Username, username) || Same(e.Username, login))
                   // Contas antigas: login derivado do nome, como no servidor.
                   ?? active.FirstOrDefault(e => Same(LoginFromName(e.Name), login));
        return mine?.Name.Trim();
    }

    private static string LoginFromName(string name)
    {
        static string Clean(string part) => new(part
            .Normalize(System.Text.NormalizationForm.FormD)
            .Where(c => char.IsAsciiLetterOrDigit(c))
            .ToArray());

        var parts = name.Trim().ToLowerInvariant().Split(' ', StringSplitOptions.RemoveEmptyEntries);
        if (parts.Length == 0) return "";
        return parts.Length == 1 ? Clean(parts[0]) : $"{Clean(parts[0])}.{Clean(parts[^1])}";
    }

    /// <summary>
    /// Garçom do envio. Sem nenhum definido, pede a escolha; false = não enviar.
    /// Loja sem garçom cadastrado não é bloqueada.
    /// </summary>
    private bool TryResolveWaiter(GrillTable table, out string? waiter)
    {
        waiter = NormalizeWaiterName(table.WaiterName) ?? NormalizeWaiterName(SelectedWaiter);
        var names = WaiterOptions.Where(w => w != SemGarcom).ToList();
        if (waiter != null || names.Count == 0) return true;

        var picked = _dialogs.PickOrType($"Quem está atendendo a mesa {table.TableNumber}?", "Garçom", names, "");
        if (picked == null) return false;

        var match = names.FirstOrDefault(n => string.Equals(n, picked.Trim(), StringComparison.CurrentCultureIgnoreCase));
        if (match == null)
        {
            ErrorMessage = "Escolha um garçom da lista para enviar.";
            return false;
        }

        waiter = match;
        _pendingWaiter = match;
        _suppressWaiterSync = true;
        try { SelectedWaiter = match; }
        finally { _suppressWaiterSync = false; }
        return true;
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
