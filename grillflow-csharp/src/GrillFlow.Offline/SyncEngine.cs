using GrillFlow.Core.Logging;
using System.Globalization;
using System.Text.Json;
using GrillFlow.Core.Api;
using GrillFlow.Core.Config;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Options;

namespace GrillFlow.Offline;

public sealed class SyncEngine
{
    private readonly LocalDatabase _db;
    private readonly IGrillSyncApi _api;
    private readonly string _deviceId;
    private readonly SemaphoreSlim _gate = new(1, 1);
    private readonly object _cacheLock = new();
    // Envio da fila e operações novas passam um de cada vez, para nada passar na frente da fila.
    private readonly SemaphoreSlim _writeGate = new(1, 1);

    /// <summary>E-mail de quem está operando agora; vai junto com o que entra na fila.</summary>
    public Func<string?>? OperatorProvider { get; set; }

    public SyncEngine(LocalDatabase db, IGrillSyncApi api, IOptions<OfflineOptions> options)
    {
        _db = db;
        _api = api;
        var configured = options.Value.DeviceId;
        _deviceId = string.IsNullOrWhiteSpace(configured)
            ? (_db.GetMeta("device_id") ?? Guid.NewGuid().ToString())
            : configured;
        _db.SetMeta("device_id", _deviceId);
    }

    public string DeviceId => _deviceId;

    public event Action<IReadOnlyList<SyncConflict>>? ConflictsChanged;
    public event Action? QueueChanged;
    public event Action? SnapshotUpdated;

    public int PendingCount => _db.CountPending();
    public int FailedCount => _db.CountFailed();

    public void Enqueue(string path, object args) => Enqueue(path, args, Guid.NewGuid().ToString());

    private void Enqueue(string path, object args, string clientMutationId)
    {
        var json = JsonSerializer.Serialize(args, ConvexClient.CreateJsonOptions());
        _db.EnqueueMutation(path, json, clientMutationId, OperatorProvider?.Invoke());
        QueueChanged?.Invoke();
    }

    /// <summary>
    /// Tenta mutation online; se a rede falhar, enfileira + aplica cache otimista.
    /// Com fila pendente, tenta esvaziá-la antes; se não der, a operação entra no fim da fila.
    /// Erros de negócio (ex.: mesa já ocupada) propagam normalmente.
    /// </summary>
    public async Task<OfflineMutationResult> ExecuteOrEnqueueAsync(
        string path,
        object args,
        Func<CancellationToken, Task> onlineCall,
        CancellationToken ct = default)
    {
        await _writeGate.WaitAsync(ct).ConfigureAwait(false);
        try
        {
            if (_db.CountPending() > 0)
                await PushPendingAsync([], ct).ConfigureAwait(false);

            // O mesmo id vale para a tentativa direta e para o reenvio.
            var id = Guid.NewGuid().ToString();
            if (_db.CountPending() == 0)
            {
                try
                {
                    using (ConvexClient.UseMutationId(id))
                        await onlineCall(ct).ConfigureAwait(false);
                    ApplyOptimistic(path, args);
                    return OfflineMutationResult.OnlineOk();
                }
                catch (Exception ex) when (NetworkErrors.IsTransient(ex))
                {
                    // segue para a fila
                }
            }

            Enqueue(path, args, id);
            ApplyOptimistic(path, args);
            return OfflineMutationResult.Queued("Salvo offline — será enviado quando a rede voltar.");
        }
        finally
        {
            _writeGate.Release();
        }
    }

    /// <summary>
    /// Leitura do servidor com cache. Com fila pendente o cache vale mais, porque o servidor ainda
    /// não sabe das operações feitas aqui; sem rede, também usa o cache.
    /// </summary>
    public async Task<T> ReadThroughAsync<T>(
        Func<CancellationToken, Task<T>> fetch,
        Func<SyncPullSnapshot, T> cached,
        Action<SyncPullSnapshot, T>? store = null,
        CancellationToken ct = default)
    {
        T FromCache() => cached(GetSnapshot() ?? new SyncPullSnapshot());
        if (_db.CountPending() > 0) return FromCache();
        try
        {
            var value = await fetch(ct).ConfigureAwait(false);
            if (store != null)
            {
                lock (_cacheLock)
                {
                    if (_db.CountPending() == 0)
                    {
                        var snap = GetSnapshotUnlocked() ?? new SyncPullSnapshot();
                        store(snap, value);
                        SaveSnapshotUnlocked(snap);
                    }
                }
            }
            return value;
        }
        catch (Exception ex) when (NetworkErrors.IsTransient(ex))
        {
            return FromCache();
        }
    }

    /// <summary>Tentativas antes de uma mutação sem confirmação do servidor ir para "failed".</summary>
    private const int MaxAttempts = 5;
    private const int MaxBatchesPerCycle = 20;

    /// <summary>
    /// Empurra a fila em lotes. Só marca "applied" o que o servidor confirmou na lista
    /// <c>applied</c>; o resto fica pendente (com contador de tentativas) em vez de ser
    /// descartado em bloco.
    /// </summary>
    private async Task<int> PushPendingAsync(List<SyncConflict> conflicts, CancellationToken ct)
    {
        var pushed = 0;
        for (var batchNo = 0; batchNo < MaxBatchesPerCycle; batchNo++)
        {
            var pending = _db.GetPendingMutations();
            if (pending.Count == 0) break;

            var mutations = pending.Select(m => new
            {
                clientMutationId = m.ClientMutationId,
                path = m.Path,
                occurredAt = DateTimeOffset.TryParse(m.CreatedOrError, CultureInfo.InvariantCulture,
                    DateTimeStyles.RoundtripKind, out var at) ? at.ToUnixTimeMilliseconds() : (long?)null,
                @operator = m.Operator,
                args = JsonSerializer.Deserialize<JsonElement>(m.ArgsJson),
            }).ToArray();

            object? pushResult;
            try
            {
                pushResult = await _api.SyncPushAsync(new
                {
                    deviceId = _deviceId,
                    mutations,
                }, ct).ConfigureAwait(false);
            }
            catch (Exception ex)
            {
                if (NetworkErrors.IsTransient(ex))
                {
                    // Sem rede: mantém tudo pendente, sem gastar tentativas.
                    conflicts.Add(new SyncConflict
                    {
                        ClientMutationId = "",
                        Path = "grill:sync:push",
                        Message = "Sem rede — sync adiado.",
                    });
                }
                else if (ex is not ConvexApiException { StatusCode: 401 or >= 500 })
                {
                    // 401 é problema de sessão e 5xx é problema do servidor: a fila fica intacta.
                    RegisterBatchFailure(pending, ex.Message);
                }
                break;
            }

            var appliedIds = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
            var failedIds = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
            var heldIds = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
            if (pushResult is JsonElement el && el.ValueKind == JsonValueKind.Object)
            {
                if (el.TryGetProperty("retry", out var retry) && retry.ValueKind == JsonValueKind.Array)
                {
                    foreach (var r in retry.EnumerateArray())
                        if (ReadString(r, "clientMutationId") is { } heldId) heldIds.Add(heldId);
                }
                CollectAppliedIds(el, appliedIds);
                CollectPushFailures(el, "rejected", failedIds, conflicts);
                CollectPushFailures(el, "conflicts", failedIds, conflicts);
                CollectPushFailures(el, "failures", failedIds, conflicts);
            }

            var progressed = false;
            var unconfirmed = new List<QueuedMutation>();
            foreach (var item in pending)
            {
                if (failedIds.Contains(item.ClientMutationId))
                {
                    var msg = conflicts.FirstOrDefault(c => c.ClientMutationId == item.ClientMutationId)?.Message
                              ?? "Falha no sync";
                    _db.MarkMutation(item.ClientMutationId, "failed", msg);
                    progressed = true;
                }
                else if (appliedIds.Contains(item.ClientMutationId))
                {
                    _db.MarkMutation(item.ClientMutationId, "applied");
                    pushed++;
                    progressed = true;
                }
                else if (!heldIds.Contains(item.ClientMutationId))
                {
                    unconfirmed.Add(item);
                }
            }

            if (unconfirmed.Count > 0)
                RegisterBatchFailure(unconfirmed, "Servidor não confirmou a mutação");

            if (!progressed) break;
        }
        return pushed;
    }

    private void RegisterBatchFailure(IEnumerable<QueuedMutation> items, string error)
    {
        foreach (var item in items)
        {
            var attempts = _db.RegisterFailedAttempt(item.ClientMutationId, error);
            if (attempts >= MaxAttempts)
                _db.MarkMutation(item.ClientMutationId, "failed", error);
        }
    }

    private static void CollectAppliedIds(JsonElement root, HashSet<string> appliedIds)
    {
        if (!root.TryGetProperty("applied", out var arr) || arr.ValueKind != JsonValueKind.Array)
            return;
        foreach (var a in arr.EnumerateArray())
        {
            if (a.ValueKind == JsonValueKind.Object &&
                a.TryGetProperty("clientMutationId", out var cid) &&
                cid.GetString() is { Length: > 0 } id)
            {
                appliedIds.Add(id);
            }
        }
    }

    public async Task<SyncResult> SyncAsync(CancellationToken ct = default)
    {
        await _gate.WaitAsync(ct).ConfigureAwait(false);
        try
        {
            var conflicts = new List<SyncConflict>();
            int pushed;
            await _writeGate.WaitAsync(ct).ConfigureAwait(false);
            try
            {
                pushed = await PushPendingAsync(conflicts, ct).ConfigureAwait(false);
            }
            finally
            {
                _writeGate.Release();
            }

            await PullAndCacheAsync(ct).ConfigureAwait(false);

            var failed = _db.GetFailedMutations()
                .Select(f => new SyncConflict
                {
                    ClientMutationId = f.ClientMutationId,
                    Path = f.Path,
                    Message = f.CreatedOrError,
                })
                .ToList();

            if (failed.Count > 0)
                conflicts = failed;

            ConflictsChanged?.Invoke(conflicts);
            QueueChanged?.Invoke();
            return new SyncResult(pushed, conflicts);
        }
        finally
        {
            _gate.Release();
        }
    }

    /// <summary>
    /// Executa com o envio/recebimento parados e o cache travado (restauração de backup).
    /// Os eventos disparam no contexto de quem chamou.
    /// </summary>
    public async Task<T> RunExclusiveAsync<T>(Func<T> action, CancellationToken ct = default)
    {
        T result;
        await _gate.WaitAsync(ct);
        await _writeGate.WaitAsync(ct);
        try
        {
            result = await Task.Run(() =>
            {
                lock (_cacheLock)
                    return action();
            }, ct);
        }
        finally
        {
            _writeGate.Release();
            _gate.Release();
        }

        QueueChanged?.Invoke();
        SnapshotUpdated?.Invoke();
        return result;
    }

    public async Task PullAndCacheAsync(CancellationToken ct = default)
    {
        try
        {
            var pull = await _api.SyncPullAsync(new
            {
                deviceId = _deviceId,
                // Sempre completo: a resposta substitui o cache, e um delta apagaria as mesas sem alteração.
                since = 0,
            }, ct).ConfigureAwait(false);

            if (pull == null) return;

            string json;
            if (pull is JsonElement pel)
                json = pel.GetRawText();
            else
                json = JsonSerializer.Serialize(pull, ConvexClient.CreateJsonOptions());

            var snap = SyncPullSnapshot.FromJson(json);
            lock (_cacheLock)
            {
                if (snap != null && _db.CountPending() > 0 && GetSnapshotUnlocked() is { } local)
                {
                    // Ainda há operações não enviadas: o movimento da loja é o daqui.
                    local.Menu = snap.Menu;
                    local.Employees = snap.Employees;
                    local.Customers = snap.Customers;
                    local.Config = snap.Config;
                    json = local.ToJson();
                }
                _db.SetCache("last_pull", json);
            }

            if (!string.IsNullOrWhiteSpace(snap?.Cursor))
                _db.SetMeta("last_pull_cursor", snap!.Cursor!);
            if (snap?.Version is long v)
                _db.SetMeta("last_pull_version", v.ToString());

            SnapshotUpdated?.Invoke();
        }
        catch (Exception ex) when (NetworkErrors.IsTransient(ex))
        {
            // offline — mantém cache anterior
        }
    }

    public SyncPullSnapshot? GetSnapshot()
    {
        lock (_cacheLock)
            return SyncPullSnapshot.FromJson(_db.GetCache("last_pull"));
    }

    public List<GrillTable> GetCachedTables() => GetSnapshot()?.Tables ?? [];
    public List<GrillOrder> GetCachedOrders() => GetSnapshot()?.Orders ?? [];
    public List<MenuItem> GetCachedMenu() => GetSnapshot()?.Menu ?? [];
    public List<Comanda> GetCachedComandas() => GetSnapshot()?.Comandas ?? [];
    public List<DeliveryOrder> GetCachedDeliveries() => GetSnapshot()?.Delivery ?? [];
    public CaixaSession? GetCachedCaixa() => GetSnapshot()?.Caixa;

    private const string CaixaOpenPath = "grill:abrirCaixa";
    private const string CaixaClosePath = "grill:fecharCaixa";
    private const string CaixaWithdrawPath = "grill:caixa:sangria";
    private const string CaixaDepositPath = "grill:caixa:suprimento";

    /// <summary>
    /// Recebe o caixa lido do servidor, grava no disco (para sobreviver a um fechamento forçado sem rede)
    /// e devolve o que o PDV deve mostrar.
    /// </summary>
    public CaixaSession? ResolveCaixa(CaixaSession? server)
    {
        lock (_cacheLock)
        {
            var snap = GetSnapshotUnlocked() ?? new SyncPullSnapshot();
            if (_db.CountPending() > 0) return snap.Caixa;
            snap.Caixa = server;
            SaveSnapshotUnlocked(snap);
            return server;
        }
    }
    public List<Employee> GetCachedEmployees() => GetSnapshot()?.Employees ?? [];

    public async Task<List<GrillTable>> GetTablesAsync(CancellationToken ct = default)
    {
        if (_db.CountPending() > 0) return GetCachedTables();
        try
        {
            var list = await _api.GetTablesAsync(ct).ConfigureAwait(false);
            MergeTablesIntoCache(list);
            return list;
        }
        catch (Exception ex) when (NetworkErrors.IsTransient(ex))
        {
            return GetCachedTables();
        }
    }

    public async Task<List<GrillOrder>> GetActiveOrdersAsync(CancellationToken ct = default)
    {
        if (_db.CountPending() > 0) return GetCachedOrders();
        try
        {
            var list = await _api.GetActiveOrdersAsync(ct).ConfigureAwait(false);
            MergeOrdersIntoCache(list);
            return list;
        }
        catch (Exception ex) when (NetworkErrors.IsTransient(ex))
        {
            return GetCachedOrders();
        }
    }

    public async Task<List<MenuItem>> GetMenuItemsAsync(CancellationToken ct = default)
    {
        try
        {
            var list = await _api.GetMenuItemsAsync(ct: ct).ConfigureAwait(false);
            MergeMenuIntoCache(list);
            return list;
        }
        catch (Exception ex) when (NetworkErrors.IsTransient(ex))
        {
            return GetCachedMenu();
        }
    }

    public void MergeTablesIntoCache(IEnumerable<GrillTable> tables)
    {
        lock (_cacheLock)
        {
            var snap = GetSnapshotUnlocked() ?? new SyncPullSnapshot();
            snap.Tables = tables.ToList();
            SaveSnapshotUnlocked(snap);
        }
        SnapshotUpdated?.Invoke();
    }

    public void MergeOrdersIntoCache(IEnumerable<GrillOrder> orders)
    {
        lock (_cacheLock)
        {
            var snap = GetSnapshotUnlocked() ?? new SyncPullSnapshot();
            snap.Orders = orders.ToList();
            SaveSnapshotUnlocked(snap);
        }
        SnapshotUpdated?.Invoke();
    }

    public void MergeMenuIntoCache(IEnumerable<MenuItem> menu)
    {
        lock (_cacheLock)
        {
            var snap = GetSnapshotUnlocked() ?? new SyncPullSnapshot();
            snap.Menu = menu.ToList();
            SaveSnapshotUnlocked(snap);
        }
        SnapshotUpdated?.Invoke();
    }

    public void ApplyOptimistic(string path, object args)
    {
        try
        {
            var json = JsonSerializer.Serialize(args, ConvexClient.CreateJsonOptions());
            using var doc = JsonDocument.Parse(json);
            var root = doc.RootElement;
            lock (_cacheLock)
            {
                var snap = GetSnapshotUnlocked() ?? new SyncPullSnapshot();
                switch (path)
                {
                    case CaixaOpenPath:
                        OptimisticOpenCaixa(snap, root);
                        break;
                    case CaixaClosePath:
                        snap.Caixa = null;
                        break;
                    case CaixaWithdrawPath:
                        OptimisticCaixaMovement(snap, root, -1);
                        break;
                    case CaixaDepositPath:
                        OptimisticCaixaMovement(snap, root, 1);
                        break;
                    case "grill:openTable":
                        OptimisticOpenTable(snap, root);
                        break;
                    case "grill:setTableWaiter":
                        OptimisticSetTableWaiter(snap, root);
                        break;
                    case "grill:closeTable":
                        OptimisticCloseTable(snap, root);
                        break;
                    case "grill:cancelTable":
                        OptimisticCloseTable(snap, root);
                        break;
                    case "grill:requestBill":
                        OptimisticRequestBill(snap, root);
                        break;
                    case "grill:placeOrder":
                        OptimisticPlaceOrder(snap, root);
                        break;
                    case "grill:removeOrderItem":
                        OptimisticRemoveOrderItem(snap, root);
                        break;
                    case "grill:mergeTables":
                        OptimisticMerge(snap, root);
                        break;
                    default:
                        OptimisticSales.Apply(snap, path, root);
                        break;
                }
                SaveSnapshotUnlocked(snap);
            }
            SnapshotUpdated?.Invoke();
        }
        catch (Exception ex)
        {
            // cache otimista best-effort
            AppLog.Warn("Sync", $"Cache otimista falhou para {path}", ex);
        }
    }

    private static void OptimisticOpenCaixa(SyncPullSnapshot snap, JsonElement root)
    {
        var balance = root.TryGetProperty("openingBalance", out var b) ? b.GetDecimal() : 0m;
        snap.Caixa = new CaixaSession
        {
            Id = ReadString(root, "id") ?? "",
            Status = "aberto",
            OpeningBalance = balance,
            CurrentBalance = balance,
            OpenedBy = ReadString(root, "openedBy"),
            OpeningNotes = ReadString(root, "notes"),
            OpenedAt = root.TryGetProperty("openedAt", out var at) && at.ValueKind == JsonValueKind.Number
                ? at.GetInt64()
                : null,
        };
    }

    private static void OptimisticCaixaMovement(SyncPullSnapshot snap, JsonElement root, int sign)
    {
        if (snap.Caixa == null || !root.TryGetProperty("amount", out var amount)) return;
        snap.Caixa.CurrentBalance += sign * amount.GetDecimal();
    }

    private static string? ReadString(JsonElement root, string name) =>
        root.TryGetProperty(name, out var el) && el.ValueKind == JsonValueKind.String ? el.GetString() : null;

    private static void OptimisticOpenTable(SyncPullSnapshot snap, JsonElement root)
    {
        if (!root.TryGetProperty("tableNumber", out var tnEl)) return;
        var n = tnEl.GetInt32();
        var waiter = root.TryGetProperty("waiterName", out var wEl) ? wEl.GetString() : null;
        var t = snap.Tables.FirstOrDefault(x => x.TableNumber == n);
        if (t == null)
        {
            t = new GrillTable { TableNumber = n };
            snap.Tables.Add(t);
        }
        t.Status = "ocupada";
        if (!string.IsNullOrWhiteSpace(waiter))
            t.WaiterName = waiter;
        t.UpdatedAt = DateTimeOffset.UtcNow.ToUnixTimeMilliseconds();
    }

    private static void OptimisticSetTableWaiter(SyncPullSnapshot snap, JsonElement root)
    {
        if (!root.TryGetProperty("tableNumber", out var tnEl)) return;
        var n = tnEl.GetInt32();
        var t = snap.Tables.FirstOrDefault(x => x.TableNumber == n);
        if (t == null) return;
        t.WaiterName = root.TryGetProperty("waiterName", out var wEl) ? wEl.GetString() : null;
        if (string.IsNullOrWhiteSpace(t.WaiterName))
            t.WaiterName = null;
        t.UpdatedAt = DateTimeOffset.UtcNow.ToUnixTimeMilliseconds();
    }

    private static void OptimisticCloseTable(SyncPullSnapshot snap, JsonElement root)
    {
        if (!root.TryGetProperty("tableNumber", out var tnEl)) return;
        var n = tnEl.GetInt32();
        var t = snap.Tables.FirstOrDefault(x => x.TableNumber == n);
        if (t == null) return;
        t.Status = "livre";
        t.CurrentTotal = 0;
        t.TotalAlias = 0;
        t.WaiterName = null;
        t.ItemCount = 0;
        t.Ident = null;
        t.GuestCount = 0;
        snap.TablePayments.Remove(n.ToString(CultureInfo.InvariantCulture));
        t.UpdatedAt = DateTimeOffset.UtcNow.ToUnixTimeMilliseconds();
        snap.Orders.RemoveAll(o => o.TableNumber == n);
    }

    private static void OptimisticRequestBill(SyncPullSnapshot snap, JsonElement root)
    {
        if (!root.TryGetProperty("tableNumber", out var tnEl)) return;
        var n = tnEl.GetInt32();
        var t = snap.Tables.FirstOrDefault(x => x.TableNumber == n);
        if (t == null) return;
        t.Status = "fechando";
        t.UpdatedAt = DateTimeOffset.UtcNow.ToUnixTimeMilliseconds();
    }

    private static void OptimisticPlaceOrder(SyncPullSnapshot snap, JsonElement root)
    {
        if (!root.TryGetProperty("tableNumber", out var tnEl)) return;
        var n = tnEl.GetInt32();
        if (!root.TryGetProperty("items", out var itemsEl) || itemsEl.ValueKind != JsonValueKind.Array)
            return;

        decimal add = 0;
        var lines = new List<JsonElement>();
        foreach (var item in itemsEl.EnumerateArray())
        {
            var qty = 1;
            if (item.TryGetProperty("quantidade", out var q1) && q1.TryGetInt32(out var qi1)) qty = qi1;
            else if (item.TryGetProperty("qtd", out var q2) && q2.TryGetInt32(out var qi2)) qty = qi2;
            var preco = item.TryGetProperty("preco", out var pEl) && pEl.TryGetDecimal(out var pr) ? pr : 0m;
            add += preco * qty;
            lines.Add(item.Clone()); // mantém observação e opções
        }

        var t = snap.Tables.FirstOrDefault(x => x.TableNumber == n);
        if (t != null)
        {
            t.CurrentTotal += add;
            t.Status = string.Equals(t.Status, "livre", StringComparison.OrdinalIgnoreCase) ? "ocupada" : t.Status;
            t.UpdatedAt = DateTimeOffset.UtcNow.ToUnixTimeMilliseconds();
        }

        var order = new GrillOrder
        {
            Id = Guid.NewGuid().ToString(),
            TableNumber = n,
            Status = "preparando",
            Total = add,
            CreatedAt = DateTimeOffset.UtcNow.ToUnixTimeMilliseconds(),
            Items = JsonSerializer.SerializeToElement(lines, ConvexClient.CreateJsonOptions()),
        };
        snap.Orders.Insert(0, order);
    }

    private static void OptimisticRemoveOrderItem(SyncPullSnapshot snap, JsonElement root)
    {
        if (!root.TryGetProperty("tableNumber", out var tnEl)) return;
        var n = tnEl.GetInt32();
        var lineId = root.TryGetProperty("lineId", out var lidEl) ? lidEl.GetString() : null;
        var itemName = root.TryGetProperty("itemName", out var nameEl) ? nameEl.GetString() : null;
        var itemPrice = root.TryGetProperty("itemPrice", out var priceEl) && priceEl.TryGetDecimal(out var pr)
            ? pr
            : 0m;

        foreach (var order in snap.Orders.Where(o => o.TableNumber == n).ToList())
        {
            var items = order.ParsedItems().ToList();
            var idx = -1;
            if (!string.IsNullOrWhiteSpace(lineId))
                idx = items.FindIndex(i => string.Equals(i.LineId, lineId, StringComparison.Ordinal));
            if (idx < 0 && !string.IsNullOrWhiteSpace(itemName))
                idx = items.FindIndex(i => string.Equals(i.Nome, itemName, StringComparison.OrdinalIgnoreCase));
            if (idx < 0) continue;

            var target = items[idx];
            if (target.EffectiveQty > 1)
            {
                var next = target.EffectiveQty - 1;
                target.Quantidade = next;
                target.Qtd = next;
            }
            else
            {
                items.RemoveAt(idx);
            }

            order.Items = JsonSerializer.SerializeToElement(items, ConvexClient.CreateJsonOptions());
            order.Total = items.Sum(i => i.LineTotal);

            var t = snap.Tables.FirstOrDefault(x => x.TableNumber == n);
            if (t != null)
            {
                t.CurrentTotal = Math.Max(0, t.CurrentTotal - itemPrice);
                t.UpdatedAt = DateTimeOffset.UtcNow.ToUnixTimeMilliseconds();
            }

            if (items.Count == 0)
                snap.Orders.Remove(order);
            break;
        }
    }

    private static void OptimisticMerge(SyncPullSnapshot snap, JsonElement root)
    {
        var src = ReadInt(root, "sourceTableNumber")
            ?? ReadInt(root, "sourceTable")
            ?? ReadInt(root, "source");
        var dst = ReadInt(root, "targetTableNumber")
            ?? ReadInt(root, "targetTable")
            ?? ReadInt(root, "target");
        if (src is null || dst is null) return;
        var source = snap.Tables.FirstOrDefault(x => x.TableNumber == src);
        var target = snap.Tables.FirstOrDefault(x => x.TableNumber == dst);
        if (source == null) return;
        var move = root.TryGetProperty("moveIfFree", out var m) && m.ValueKind == JsonValueKind.True
                   && (target == null || target.StatusKey == "livre");
        if (move)
        {
            if (target == null)
            {
                target = new GrillTable { TableNumber = dst.Value };
                snap.Tables.Add(target);
            }
            target.Status = source.Status;
            target.CurrentTotal = source.Total;
            target.WaiterName = source.WaiterName;
            target.Ident = source.Ident;
            target.GuestCount = source.GuestCount;
            source.Status = "livre";
            source.CurrentTotal = 0;
            source.WaiterName = null;
            source.Ident = null;
            source.GuestCount = 0;
            foreach (var o in snap.Orders.Where(o => o.TableNumber == src))
                o.TableNumber = dst.Value;
            return;
        }
        if (target == null) return;
        target.CurrentTotal += source.Total;
        target.Status = "ocupada";
        if (string.IsNullOrWhiteSpace(target.WaiterName) && !string.IsNullOrWhiteSpace(source.WaiterName))
            target.WaiterName = source.WaiterName;
        source.Status = $"agrupada_{dst}";
        source.CurrentTotal = 0;
        source.WaiterName = null;
        foreach (var o in snap.Orders.Where(o => o.TableNumber == src))
            o.TableNumber = dst.Value;
    }

    private static int? ReadInt(JsonElement root, string name)
    {
        if (!root.TryGetProperty(name, out var el)) return null;
        return el.ValueKind switch
        {
            JsonValueKind.Number when el.TryGetInt32(out var i) => i,
            JsonValueKind.String when int.TryParse(el.GetString(), out var s) => s,
            _ => null,
        };
    }

    private SyncPullSnapshot? GetSnapshotUnlocked() =>
        SyncPullSnapshot.FromJson(_db.GetCache("last_pull"));

    private void SaveSnapshotUnlocked(SyncPullSnapshot snap) =>
        _db.SetCache("last_pull", snap.ToJson());

    private static void CollectPushFailures(
        JsonElement root,
        string property,
        HashSet<string> failedIds,
        List<SyncConflict> conflicts)
    {
        if (!root.TryGetProperty(property, out var arr) || arr.ValueKind != JsonValueKind.Array)
            return;
        foreach (var f in arr.EnumerateArray())
        {
            var id = f.TryGetProperty("clientMutationId", out var cid) ? cid.GetString() : null;
            var msg = f.TryGetProperty("error", out var err) ? err.GetString() : "Falha no sync";
            var path = f.TryGetProperty("path", out var p) ? p.GetString() : "";
            if (string.IsNullOrWhiteSpace(id)) continue;
            failedIds.Add(id);
            conflicts.Add(new SyncConflict
            {
                ClientMutationId = id,
                Path = path ?? "",
                Message = msg ?? "Falha no sync",
            });
        }
    }

    public IReadOnlyList<SyncConflict> GetConflicts() =>
        _db.GetFailedMutations()
            .Select(f => new SyncConflict
            {
                ClientMutationId = f.ClientMutationId,
                Path = f.Path,
                Message = f.CreatedOrError,
            })
            .ToList();

    public void DiscardConflict(string clientMutationId)
    {
        _db.DiscardMutation(clientMutationId);
        QueueChanged?.Invoke();
    }

    public void RetryConflict(string clientMutationId)
    {
        _db.RequeueMutation(clientMutationId);
        QueueChanged?.Invoke();
    }
}

public sealed record SyncResult(int Pushed, IReadOnlyList<SyncConflict> Conflicts);

public sealed record OfflineMutationResult(bool QueuedOffline, string? Message)
{
    public static OfflineMutationResult OnlineOk() => new(false, null);
    public static OfflineMutationResult Queued(string message) => new(true, message);
}

public static class OfflineServiceCollectionExtensions
{
    public static IServiceCollection AddGrillFlowOffline(
        this IServiceCollection services,
        string databasePath)
    {
        services.AddSingleton(_ => new LocalDatabase(databasePath));
        services.AddSingleton<SyncEngine>();
        services.AddSingleton<BackupService>();
        return services;
    }
}
