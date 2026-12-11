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

public sealed partial class MesasViewModel : ViewModelBase
{
    private readonly GrillApiService _api;
    private readonly SyncEngineAdapter _sync;
    private readonly IDialogService _dialogs;
    private readonly INavigationService _nav;
    private readonly PrintService _print;
    private readonly OrgSettingsService _orgSettings;
    private readonly PrinterSettingsService _printSettings;
    private readonly BrandingService _branding;
    private DispatcherTimer? _liveTimer;
    private DispatcherTimer? _toastTimer;
    private bool _silentRefreshing;
    private bool _menuLoaded;
    private bool _suppressWaiterSync;
    private bool _restoringSelection;
    /// <summary>Última mesa escolhida pelo usuário — sobrevive a Clear() do ListBox no refresh.</summary>
    private int? _userSelectedTableNumber;
    private const string SemGarcom = "Sem garçom";

    public ObservableCollection<GrillTable> Tables { get; } = new();
    public ObservableCollection<GrillTable> FilteredTables { get; } = new();
    public ObservableCollection<GrillOrder> Orders { get; } = new();
    public ObservableCollection<GrillOrder> FilteredOrders { get; } = new();
    public ObservableCollection<MesaOrderLine> OrderLines { get; } = new();
    public ObservableCollection<MenuItem> Menu { get; } = new();
    public ObservableCollection<MenuItem> FilteredMenu { get; } = new();
    public ObservableCollection<string> Categories { get; } = new();
    public ObservableCollection<string> WaiterOptions { get; } = new();

    [ObservableProperty]
    private GrillTable? selectedTable;

    [ObservableProperty]
    private MenuItem? selectedMenuItem;

    [ObservableProperty]
    private string selectedWaiter = SemGarcom;

    [ObservableProperty]
    private int quantity = 1;

    [ObservableProperty]
    private int tableCount = 12;

    [ObservableProperty]
    private string selectedSummary = "Selecione uma mesa";

    [ObservableProperty]
    private string selectedTotalText = "";

    [ObservableProperty]
    private bool showSelectedTotal;

    [ObservableProperty]
    private string menuSearch = "";

    [ObservableProperty]
    private string selectedCategory = "Todos";

    [ObservableProperty]
    private string? statusFilter;

    [ObservableProperty]
    private bool canOpenTable;

    [ObservableProperty]
    private bool canCloseTable;

    [ObservableProperty]
    private bool canCancelTable;

    [ObservableProperty]
    private bool canRequestBill;

    [ObservableProperty]
    private bool canMergeTables;

    [ObservableProperty]
    private bool canLaunchItems;

    [ObservableProperty]
    private string actionHint = "Selecione uma mesa no mapa";

    [ObservableProperty]
    private string? toastMessage;

    [ObservableProperty]
    private bool toastVisible;

    [ObservableProperty]
    private bool hasSelectedTable;

    [ObservableProperty]
    private bool isCaixaBlocked = true;

    public MesasViewModel(
        GrillApiService api,
        SyncEngineAdapter sync,
        IDialogService dialogs,
        INavigationService nav,
        PrintService print,
        OrgSettingsService orgSettings,
        PrinterSettingsService printSettings,
        BrandingService branding)
    {
        _api = api;
        _sync = sync;
        _dialogs = dialogs;
        _nav = nav;
        _print = print;
        _orgSettings = orgSettings;
        _printSettings = printSettings;
        _branding = branding;
        TableCount = _orgSettings.TableCount;
        _sync.SnapshotUpdated += OnSnapshotUpdated;
    }

    private void OnOrgSettingsChanged()
    {
        TableCount = _orgSettings.TableCount;
        MergeTableGrid(Tables.ToList());
        RebuildFilteredTables();
    }

    private void OnSnapshotUpdated()
    {
        var dispatcher = Application.Current?.Dispatcher;
        if (dispatcher == null) return;
        _ = dispatcher.InvokeAsync(async () =>
        {
            if (_silentRefreshing || IsBusy) return;
            await RefreshSilentAsync();
        });
    }

    public void StartLiveRefresh()
    {
        StopLiveRefresh();
        TableCount = _orgSettings.TableCount;
        _orgSettings.Changed += OnOrgSettingsChanged;
        _liveTimer = new DispatcherTimer { Interval = TimeSpan.FromSeconds(3) };
        _liveTimer.Tick += LiveTimer_OnTick;
        _liveTimer.Start();
    }

    public void StopLiveRefresh()
    {
        _orgSettings.Changed -= OnOrgSettingsChanged;
        if (_liveTimer == null) return;
        _liveTimer.Tick -= LiveTimer_OnTick;
        _liveTimer.Stop();
        _liveTimer = null;
    }

    private async void LiveTimer_OnTick(object? sender, EventArgs e)
    {
        try
        {
            await RefreshSilentAsync();
        }
        catch
        {
            // falha transitória de rede — próximo tick tenta de novo
        }
    }

    [RelayCommand]
    private async Task LoadAsync() => await RunBusyAsync(async () =>
    {
        TableCount = _orgSettings.TableCount;
        await RefreshCoreAsync(reloadMenu: true);
    });

    private async Task RefreshSilentAsync()
    {
        if (_silentRefreshing || IsBusy) return;
        _silentRefreshing = true;
        try
        {
            await RefreshCoreAsync(reloadMenu: !_menuLoaded);
        }
        finally
        {
            _silentRefreshing = false;
        }
    }

    private async Task RefreshCoreAsync(bool reloadMenu)
    {
        await RefreshCaixaGateAsync();

        var remote = await _sync.GetTablesAsync();
        var orders = await _sync.GetActiveOrdersAsync();

        void Apply()
        {
            // Ler a seleção AQUI (após o await). Capturar antes da rede faz o refresh
            // sobrescrever um clique feito durante o GetTablesAsync (ex.: 9 → 11 → volta 9).
            var keep = _userSelectedTableNumber ?? SelectedTable?.TableNumber;

            MergeTableGrid(remote);

            Orders.Clear();
            foreach (var o in orders.OrderByDescending(o => o.CreatedAt ?? 0))
                Orders.Add(o);

            EnrichTableItemCounts();
            RebuildFilteredTables(preserveTableNumber: keep);

            UpdateSelectedSummary();
            UpdateActionFlags();
        }

        var dispatcher = Application.Current?.Dispatcher;
        if (dispatcher != null && !dispatcher.CheckAccess())
            await dispatcher.InvokeAsync(Apply);
        else
            Apply();

        if (reloadMenu)
        {
            await LoadWaitersAsync();
            var menu = await _sync.GetMenuItemsAsync();
            void ApplyMenu() => ApplyMenuItems(menu);
            if (dispatcher != null && !dispatcher.CheckAccess())
                await dispatcher.InvokeAsync(ApplyMenu);
            else
                ApplyMenu();
        }
    }

    private async Task RefreshCaixaGateAsync()
    {
        bool blocked;
        try
        {
            var caixa = await _api.GetCaixaAsync();
            blocked = caixa?.IsOpen != true;
        }
        catch (Exception ex) when (GrillFlow.Offline.NetworkErrors.IsTransient(ex))
        {
            blocked = _sync.GetCachedCaixa()?.IsOpen != true;
        }
        catch
        {
            blocked = true;
        }

        void Apply()
        {
            IsCaixaBlocked = blocked;
            UpdateActionFlags();
        }

        var dispatcher = Application.Current?.Dispatcher;
        if (dispatcher != null && !dispatcher.CheckAccess())
            await dispatcher.InvokeAsync(Apply);
        else
            Apply();
    }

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

    private void ApplyMenuItems(IEnumerable<MenuItem> menu)
    {
        Menu.Clear();
        foreach (var m in menu.Where(i => i.Ativo))
        {
            m.ImagemUrl = BrandingService.NormalizeMediaUrl(m.ImagemUrl);
            Menu.Add(m);
        }

        var cats = Menu
            .Select(m => m.Categoria?.Trim())
            .Where(c => !string.IsNullOrWhiteSpace(c))
            .Distinct(StringComparer.OrdinalIgnoreCase)
            .OrderBy(c => c, StringComparer.OrdinalIgnoreCase)
            .ToList();

        Categories.Clear();
        Categories.Add("Todos");
        foreach (var c in cats!)
            Categories.Add(c!);

        if (!Categories.Contains(SelectedCategory, StringComparer.OrdinalIgnoreCase))
            SelectedCategory = "Todos";

        _menuLoaded = true;
        ApplyMenuFilter();
        _ = UrlToImageConverter.PrefetchManyAsync(Menu.Select(m => m.ImagemUrl), 128);
    }

    partial void OnMenuSearchChanged(string value) => ApplyMenuFilter();
    partial void OnSelectedCategoryChanged(string value) => ApplyMenuFilter();
    partial void OnStatusFilterChanged(string? value) => RebuildFilteredTables();

    private void ApplyMenuFilter()
    {
        FilteredMenu.Clear();
        var q = (MenuSearch ?? "").Trim();
        IEnumerable<MenuItem> src = Menu;

        if (!string.IsNullOrWhiteSpace(SelectedCategory) &&
            !string.Equals(SelectedCategory, "Todos", StringComparison.OrdinalIgnoreCase))
        {
            src = src.Where(m =>
                string.Equals(m.Categoria, SelectedCategory, StringComparison.OrdinalIgnoreCase));
        }

        if (!string.IsNullOrWhiteSpace(q))
        {
            src = src.Where(m =>
                TextSearch.ContainsIgnoreDiacritics(m.Nome, q) ||
                TextSearch.ContainsIgnoreDiacritics(m.Categoria, q));
        }

        foreach (var m in src) FilteredMenu.Add(m);
    }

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

    private void ShowToast(string message)
    {
        ToastMessage = message;
        ToastVisible = true;
        _toastTimer?.Stop();
        _toastTimer = new DispatcherTimer { Interval = TimeSpan.FromSeconds(2.2) };
        _toastTimer.Tick += (_, _) =>
        {
            ToastVisible = false;
            _toastTimer?.Stop();
        };
        _toastTimer.Start();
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
    private void SelectCategory(string? category)
    {
        SelectedCategory = string.IsNullOrWhiteSpace(category) ? "Todos" : category;
    }

    [RelayCommand]
    private void IncrementQty() => Quantity = Math.Min(99, Math.Max(1, Quantity) + 1);

    [RelayCommand]
    private void DecrementQty() => Quantity = Math.Max(1, Quantity - 1);

    [RelayCommand]
    private void GoToCaixa() => _nav.Navigate("Caixa");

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

    // Mantido para compatibilidade de bindings antigos
    public IEnumerable<GrillOrder> OrdersForSelected => FilteredOrders;
}
