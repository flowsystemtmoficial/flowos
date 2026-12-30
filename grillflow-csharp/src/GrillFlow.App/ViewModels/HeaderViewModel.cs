using System.Collections.ObjectModel;
using System.Globalization;
using System.Windows;
using System.Windows.Threading;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.App.Services;
using GrillFlow.Core.Services;

namespace GrillFlow.App.ViewModels;

/// <summary>Linha do painel de notificações (já formatada para a UI).</summary>
public sealed record NotificationRow(string Title, string Message, string TimeText, string Glyph, string AccentHex, bool IsUnread);

/// <summary>Estado do header: relógio, caixa, notificações e perfil.</summary>
public sealed partial class HeaderViewModel : ViewModelBase
{
    private static readonly CultureInfo Pt = CultureInfo.GetCultureInfo("pt-BR");

    private readonly AuthService _auth;
    private readonly INavigationService _nav;
    private readonly IDialogService _dialogs;
    private readonly CaixaStateService _caixa;
    private readonly NotificationCenter _center;
    private readonly SyncEngineAdapter _sync;
    private readonly OrgSettingsService _orgSettings;
    private readonly CaixaOperationsService _caixaOps;
    private readonly NewOrderDetector _orders = new();
    private readonly DispatcherTimer _clock;
    private bool _active;

    [ObservableProperty]
    private string timeText = DateTime.Now.ToString("HH:mm", Pt);

    [ObservableProperty]
    private string dateText = DateTime.Now.ToString("dddd, dd 'de' MMMM", Pt);

    [ObservableProperty]
    private bool isCaixaOpen;

    [ObservableProperty]
    private bool isCaixaKnown;

    [ObservableProperty]
    private string caixaDrawerText = "";

    [ObservableProperty]
    private bool isCaixaBalanceStale;

    [ObservableProperty]
    private bool isCaixaMenuOpen;

    [ObservableProperty]
    private string caixaOpenedSinceText = "";

    /// <summary>Transferência só faz sentido com outra frente de caixa aberta.</summary>
    [ObservableProperty]
    private bool canTransferCaixa;

    public string TransferTooltip => "Só há uma frente de caixa aberta";

    [ObservableProperty]
    private int unreadCount;

    [ObservableProperty]
    private bool isNotificationsOpen;

    [ObservableProperty]
    private bool isProfileOpen;

    public ObservableCollection<NotificationRow> Notifications { get; } = new();

    public bool HasUnread => UnreadCount > 0;
    public string UnreadText => UnreadCount > 9 ? "9+" : UnreadCount.ToString();
    public bool HasNotifications => Notifications.Count > 0;

    public HeaderViewModel(
        AuthService auth,
        INavigationService nav,
        IDialogService dialogs,
        CaixaStateService caixa,
        NotificationCenter center,
        SyncEngineAdapter sync,
        OrgSettingsService orgSettings,
        PrintAgentService printAgent,
        CaixaOperationsService caixaOps)
    {
        _caixaOps = caixaOps;
        _auth = auth;
        _nav = nav;
        _dialogs = dialogs;
        _caixa = caixa;
        _center = center;
        _sync = sync;
        _orgSettings = orgSettings;

        _clock = new DispatcherTimer(DispatcherPriority.Background) { Interval = TimeSpan.FromSeconds(1) };
        _clock.Tick += (_, _) => UpdateClock();

        _caixa.Changed += OnCaixaChanged;
        _center.Changed += () => OnUi(RebuildNotifications);
        _sync.QueueChanged += () => OnUi(UpdateSyncAlerts);
        _sync.SnapshotUpdated += () => OnUi(DetectNewOrders);
        printAgent.JobFailed += message => OnUi(() => PushPrintFailure(message));
    }

    partial void OnUnreadCountChanged(int value)
    {
        OnPropertyChanged(nameof(HasUnread));
        OnPropertyChanged(nameof(UnreadText));
    }

    partial void OnIsNotificationsOpenChanged(bool value)
    {
        if (value)
        {
            IsProfileOpen = false;
            IsCaixaMenuOpen = false;
            return;
        }

        // Ao fechar o painel, o que estava na lista já foi visto.
        _center.MarkAllRead();
    }

    partial void OnIsProfileOpenChanged(bool value)
    {
        if (value)
        {
            IsNotificationsOpen = false;
            IsCaixaMenuOpen = false;
        }
    }

    partial void OnIsCaixaMenuOpenChanged(bool value)
    {
        if (!value) return;
        IsNotificationsOpen = false;
        IsProfileOpen = false;
        UpdateCaixaOpenedSince();
        _ = _caixa.RefreshAsync(); // outra frente pode ter aberto/fechado: atualiza o item Transferência
    }

    /// <summary>Chamado pela shell quando o operador entra ou sai.</summary>
    public void SetSession(bool loggedIn)
    {
        if (loggedIn == _active) return;
        _active = loggedIn;

        if (loggedIn)
        {
            UpdateClock();
            _clock.Start();
            _orders.Reset();
            DetectNewOrders(); // só memoriza o que já existe
            UpdateSyncAlerts();
            _ = _caixa.RefreshAsync();
            return;
        }

        _clock.Stop();
        _orders.Reset();
        _center.Clear();
        _caixa.Reset();
        IsNotificationsOpen = false;
        IsProfileOpen = false;
    }

    [RelayCommand]
    private async Task OpenCaixaAsync()
    {
        var role = _auth.Session.User?.Role ?? _auth.Session.Context?.User?.Role;
        if (!GrillAccess.CanAccessModule(_auth.Session, "Caixa"))
        {
            _dialogs.Info("Seu perfil não tem permissão para abrir o caixa.");
            return;
        }

        var lastBalance = await _caixa.GetLastClosingBalanceAsync();
        var opening = _dialogs.EditCaixaOpening(GetOperatorName(), lastBalance);
        if (opening == null) return;

        await RunBusyAsync(async () =>
        {
            var message = await _caixa.OpenAsync(opening.Balance, opening.Notes);
            if (!string.IsNullOrWhiteSpace(message))
                _center.Push("caixa-offline", NotificationKind.Info, "Caixa aberto offline", message);

            // A tela Caixa é recriada ao navegar: recarrega para refletir a abertura feita aqui.
            if (string.Equals(_nav.CurrentKey, "Caixa", StringComparison.OrdinalIgnoreCase))
                _nav.Navigate("Caixa");
        });

        if (!string.IsNullOrWhiteSpace(ErrorMessage))
            _dialogs.Info(ErrorMessage!, "Não foi possível abrir o caixa");
    }

    private string? GetOperatorName() =>
        GrillAccess.FormatDisplayName(
            _auth.Session.Context?.User?.Username ?? _auth.Session.User?.Email,
            _auth.Session.User?.Email ?? _auth.Session.Context?.User?.Email);

    [RelayCommand]
    private void ToggleCaixaMenu() => IsCaixaMenuOpen = !IsCaixaMenuOpen;

    [RelayCommand]
    private void GoToCaixa()
    {
        IsCaixaMenuOpen = false;
        _nav.Navigate("Caixa");
    }

    [RelayCommand]
    private Task RetiradaAsync() => RunCaixaActionAsync(_caixaOps.RetiradaAsync);

    [RelayCommand]
    private Task ReforcoAsync() => RunCaixaActionAsync(_caixaOps.ReforcoAsync);

    [RelayCommand]
    private Task TransferenciaAsync() => RunCaixaActionAsync(_caixaOps.TransferAsync);

    [RelayCommand]
    private Task FecharCaixaAsync() => RunCaixaActionAsync(_caixaOps.CloseAsync);

    private async Task RunCaixaActionAsync(Func<Task<string?>> action)
    {
        IsCaixaMenuOpen = false;
        if (!_caixaOps.CanOperate()) return;

        string? message = null;
        await RunBusyAsync(async () => message = await action());

        // A tela Caixa é recriada ao navegar: recarrega para refletir a mudança feita aqui.
        if (string.Equals(_nav.CurrentKey, "Caixa", StringComparison.OrdinalIgnoreCase))
            _nav.Navigate("Caixa");

        if (!string.IsNullOrWhiteSpace(message ?? ErrorMessage))
            _dialogs.Info(message ?? ErrorMessage!, "Caixa");
    }

    [RelayCommand]
    private void ToggleNotifications() => IsNotificationsOpen = !IsNotificationsOpen;

    [RelayCommand]
    private void ToggleProfile() => IsProfileOpen = !IsProfileOpen;

    [RelayCommand]
    private void MarkAllRead() => _center.MarkAllRead();

    [RelayCommand]
    private void ClearNotifications() => _center.Clear();

    private void UpdateClock()
    {
        var now = DateTime.Now;
        TimeText = now.ToString("HH:mm", Pt);
        DateText = now.ToString("dddd, dd 'de' MMMM", Pt);
        if (IsCaixaMenuOpen) UpdateCaixaOpenedSince();
    }

    private void UpdateCaixaOpenedSince() =>
        CaixaOpenedSinceText = CaixaOpenedSinceFormatter.Format(_caixa.Current?.OpenedAt, DateTimeOffset.UtcNow);

    private void OnCaixaChanged()
    {
        IsCaixaKnown = _caixa.IsLoaded;
        IsCaixaOpen = _caixa.IsOpen;
        CaixaDrawerText = $"Dinheiro na gaveta: {_caixa.BalanceText}";
        IsCaixaBalanceStale = _sync.PendingCount > 0;
        CanTransferCaixa = _caixa.CanTransfer;
        if (!_caixa.IsOpen) IsCaixaMenuOpen = false;
        UpdateCaixaOpenedSince();

        if (!_active || !_caixa.IsLoaded)
        {
            _center.Resolve("caixa-closed");
            return;
        }

        if (_caixa.IsOpen)
            _center.Resolve("caixa-closed");
        else
            _center.Push("caixa-closed", NotificationKind.Warning, "Caixa fechado", "Abra o caixa para registrar vendas.");
    }

    private void UpdateSyncAlerts()
    {
        if (!_active) return;

        var failed = _sync.FailedCount;
        var pending = _sync.PendingCount;
        IsCaixaBalanceStale = pending > 0;

        if (failed > 0)
            _center.Push("sync-failed", NotificationKind.Error, "Falha na sincronização",
                failed == 1 ? "1 operação não foi enviada. Veja em Configurações." : $"{failed} operações não foram enviadas. Veja em Configurações.");
        else
            _center.Resolve("sync-failed");

        if (pending > 0)
            _center.Push("sync-pending", NotificationKind.Info, "Aguardando sincronizar",
                pending == 1 ? "1 operação na fila." : $"{pending} operações na fila.");
        else
            _center.Resolve("sync-pending");
    }

    private void DetectNewOrders()
    {
        if (!_active) return;

        try
        {
            var deliveries = _orgSettings.DeliveryEnabled ? _sync.GetCachedDeliveries() : [];
            foreach (var alert in _orders.Detect(deliveries, _sync.GetCachedComandas()))
                _center.Push(alert.Key, NotificationKind.Order, alert.Title, alert.Message);
        }
        catch (Exception ex)
        {
            GrillFlow.Core.Logging.AppLog.Warn("Header", "Não foi possível checar pedidos novos", ex);
        }
    }

    private void PushPrintFailure(string message)
    {
        if (!_active) return;
        _center.Push("print-failed", NotificationKind.Error, "Falha ao imprimir", message);
    }

    private void RebuildNotifications()
    {
        Notifications.Clear();
        foreach (var n in _center.Snapshot())
        {
            var (glyph, accent) = n.Kind switch
            {
                NotificationKind.Error => ("⚠", "#FFE53935"),
                NotificationKind.Warning => ("●", "#FFFFB300"),
                NotificationKind.Order => ("🛎", "#FF4CAF50"),
                _ => ("ℹ", "#FF64B5F6"),
            };
            Notifications.Add(new NotificationRow(n.Title, n.Message, n.At.ToString("HH:mm", Pt), glyph, accent, !n.Read));
        }

        UnreadCount = _center.UnreadCount;
        OnPropertyChanged(nameof(HasNotifications));
    }

    private static void OnUi(Action action)
    {
        var dispatcher = Application.Current?.Dispatcher;
        if (dispatcher == null || dispatcher.CheckAccess())
            action();
        else
            dispatcher.BeginInvoke(action);
    }
}
