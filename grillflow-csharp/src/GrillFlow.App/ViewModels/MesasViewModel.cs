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

public sealed partial class MesasViewModel : OrderPadViewModel
{
    private readonly INavigationService _nav;
    private readonly OrgSettingsService _orgSettings;
    private readonly BrandingService _branding;
    private DispatcherTimer? _liveTimer;
    private DispatcherTimer? _toastTimer;
    private bool _silentRefreshing;
    private readonly ISessionStore _session;
    /// <summary>Login do garçom que está operando; null para os demais cargos.</summary>
    private string? _myWaiterName;
    /// <summary>Garçom escolhido numa mesa que ainda não foi aberta.</summary>
    private string? _pendingWaiter;
    private bool _suppressWaiterSync;
    private bool _restoringSelection;
    /// <summary>Última mesa escolhida pelo usuário — sobrevive a Clear() do ListBox no refresh.</summary>
    private int? _userSelectedTableNumber;
    private const string SemGarcom = "Sem garçom";

    public ObservableCollection<GrillTable> Tables { get; } = new();
    public ObservableCollection<GrillTable> FilteredTables { get; } = new();
    public ObservableCollection<GrillOrder> Orders { get; } = new();
    public ObservableCollection<GrillOrder> FilteredOrders { get; } = new();
    public ObservableCollection<string> WaiterOptions { get; } = new();

    [ObservableProperty]
    private GrillTable? selectedTable;

    [ObservableProperty]
    private string selectedWaiter = SemGarcom;

    [ObservableProperty]
    private int tableCount = 12;

    [ObservableProperty]
    private string selectedSummary = "Selecione uma mesa";

    [ObservableProperty]
    private string selectedTotalText = "";

    [ObservableProperty]
    private bool showSelectedTotal;

    [ObservableProperty]
    private string? statusFilter;

    [ObservableProperty]
    private bool canCloseTable;

    [ObservableProperty]
    private bool canCancelTable;

    [ObservableProperty]
    private bool canRequestBill;

    [ObservableProperty]
    private bool canMergeTables;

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

    /// <summary>true = tela da mesa (itens + cardápio) no lugar do mapa.</summary>
    [ObservableProperty]
    private bool isTableScreenOpen;

    private bool _tableScreenSawActive;

    // Cabeçalho da tela da mesa
    [ObservableProperty]
    private string tableIdent = "";

    [ObservableProperty]
    private int guestCount;

    [ObservableProperty]
    private string elapsedText = "";

    [ObservableProperty]
    private string subtotalText = "";

    [ObservableProperty]
    private string serviceText = "";

    [ObservableProperty]
    private string serviceLabel = "";

    [ObservableProperty]
    private bool hasServiceFee;

    /// <summary>Mesa cujo ident/pessoas estão carregados (o refresh não sobrescreve o que está sendo digitado).</summary>
    private int? _infoTableNumber;
    private bool _loadingInfo;

    public MesasViewModel(
        GrillApiService api,
        SyncEngineAdapter sync,
        IDialogService dialogs,
        INavigationService nav,
        PrintService print,
        OrgSettingsService orgSettings,
        PrinterSettingsService printSettings,
        BrandingService branding,
        ISessionStore session)
        : base(api, sync, dialogs, print, printSettings, session)
    {
        _session = session;
        _nav = nav;
        _orgSettings = orgSettings;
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
        _nav.LeaveGuard = ConfirmLeaveAsync;
    }

    public void StopLiveRefresh()
    {
        _orgSettings.Changed -= OnOrgSettingsChanged;
        // Só solta a própria guarda: outra tela de mesas pode já ter registrado a dela.
        if (_nav.LeaveGuard == (Func<Task<bool>>)ConfirmLeaveAsync) _nav.LeaveGuard = null;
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
            await RefreshCoreAsync(reloadMenu: !MenuLoaded);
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
            await LoadMenuCategoriesAsync();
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
            var caixa = _sync.ResolveCaixa(await _api.GetCaixaAsync());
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

    // Mantido para compatibilidade de bindings antigos
    public IEnumerable<GrillOrder> OrdersForSelected => FilteredOrders;
}
