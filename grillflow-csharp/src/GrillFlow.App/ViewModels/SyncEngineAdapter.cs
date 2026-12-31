namespace GrillFlow.App.ViewModels;

public sealed class SyncEngineAdapter
{
    private readonly GrillFlow.Offline.SyncEngine _engine;
    private System.Windows.Threading.DispatcherTimer? _timer;
    private bool _syncing;
    private bool _networkHooked;

    public SyncEngineAdapter(GrillFlow.Offline.SyncEngine engine)
    {
        _engine = engine;
        _engine.QueueChanged += () => QueueChanged?.Invoke();
        _engine.SnapshotUpdated += () => SnapshotUpdated?.Invoke();
        _engine.ConflictsChanged += _ => QueueChanged?.Invoke();
    }

    public event Action? QueueChanged;
    public event Action? SnapshotUpdated;

    public int PendingCount => _engine.PendingCount;
    public int FailedCount => _engine.FailedCount;

    public Task<GrillFlow.Offline.SyncResult> SyncAsync(CancellationToken ct = default) =>
        _engine.SyncAsync(ct);

    public IReadOnlyList<GrillFlow.Core.Models.SyncConflict> GetConflicts() => _engine.GetConflicts();
    public void Retry(string id) => _engine.RetryConflict(id);
    public void Discard(string id) => _engine.DiscardConflict(id);
    public void Enqueue(string path, object args) => _engine.Enqueue(path, args);

    public Task<GrillFlow.Offline.OfflineMutationResult> MutateAsync(
        string path,
        object args,
        Func<CancellationToken, Task> onlineCall,
        CancellationToken ct = default) =>
        _engine.ExecuteOrEnqueueAsync(path, args, onlineCall, ct);

    public Task<List<GrillFlow.Core.Models.GrillTable>> GetTablesAsync(CancellationToken ct = default) =>
        _engine.GetTablesAsync(ct);

    public Task<List<GrillFlow.Core.Models.GrillOrder>> GetActiveOrdersAsync(CancellationToken ct = default) =>
        _engine.GetActiveOrdersAsync(ct);

    public Task<List<GrillFlow.Core.Models.MenuItem>> GetMenuItemsAsync(CancellationToken ct = default) =>
        _engine.GetMenuItemsAsync(ct);

    public List<GrillFlow.Core.Models.MenuItem> GetCachedMenu() => _engine.GetCachedMenu();
    public List<GrillFlow.Core.Models.Comanda> GetCachedComandas() => _engine.GetCachedComandas();
    public List<GrillFlow.Core.Models.DeliveryOrder> GetCachedDeliveries() => _engine.GetCachedDeliveries();
    public GrillFlow.Core.Models.CaixaSession? GetCachedCaixa() => _engine.GetCachedCaixa();
    public GrillFlow.Core.Models.CaixaSession? ResolveCaixa(GrillFlow.Core.Models.CaixaSession? server) => _engine.ResolveCaixa(server);
    public List<GrillFlow.Core.Models.Employee> GetCachedEmployees() => _engine.GetCachedEmployees();

    public Task<T> ReadThroughAsync<T>(
        Func<CancellationToken, Task<T>> fetch,
        Func<GrillFlow.Offline.SyncPullSnapshot, T> cached,
        Action<GrillFlow.Offline.SyncPullSnapshot, T>? store = null,
        CancellationToken ct = default) =>
        _engine.ReadThroughAsync(fetch, cached, store, ct);

    /// <summary>Formas de pagamento do último sync, para escolher sem internet.</summary>
    public List<GrillFlow.Core.Models.PaymentMethod> GetCachedPaymentMethods() =>
        _engine.GetSnapshot()?.Config?.PaymentMethods ?? [];

    public List<GrillFlow.Core.Models.Customer> GetCachedCustomers() => _engine.GetSnapshot()?.Customers ?? [];

    public void StartBackgroundSync()
    {
        if (!_networkHooked)
        {
            _networkHooked = true;
            System.Net.NetworkInformation.NetworkChange.NetworkAvailabilityChanged += (_, e) =>
            {
                if (e.IsAvailable && _timer != null) _ = SafeSyncAsync();
            };
        }

        if (_timer != null) return;
        _timer = new System.Windows.Threading.DispatcherTimer
        {
            Interval = TimeSpan.FromSeconds(30),
        };
        _timer.Tick += async (_, _) => await SafeSyncAsync();
        _timer.Start();
        _ = SafeSyncAsync();
    }

    public void StopBackgroundSync()
    {
        if (_timer == null) return;
        _timer.Stop();
        _timer = null;
    }

    private async Task SafeSyncAsync()
    {
        if (_syncing) return;
        _syncing = true;
        try
        {
            await _engine.SyncAsync().ConfigureAwait(true);
        }
        catch (Exception ex)
        {
            // próximo ciclo tenta de novo; rede fora é esperado e não vai para o log
            // 401: o ConvexClient já registrou e encerrou a sessão
            if (!GrillFlow.Offline.NetworkErrors.IsTransient(ex) &&
                ex is not GrillFlow.Core.Api.ConvexApiException { StatusCode: 401 })
                GrillFlow.Core.Logging.AppLog.Error("Sync", "Ciclo de sincronização falhou", ex);
        }
        finally
        {
            _syncing = false;
            QueueChanged?.Invoke();
        }
    }
}
