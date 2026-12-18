using GrillFlow.Core.Models;

namespace GrillFlow.Core.Services;

public enum NotificationKind
{
    Info,
    Warning,
    Error,
    Order,
}

public sealed record AppNotification(
    string Key,
    NotificationKind Kind,
    string Title,
    string Message,
    DateTimeOffset At,
    bool Read);

/// <summary>
/// Caixa de notificações do PDV, sem dependência de UI. Cada alerta tem uma chave estável:
/// publicar a mesma chave de novo atualiza o alerta em vez de duplicar.
/// Seguro para chamar de qualquer thread.
/// </summary>
public sealed class NotificationCenter
{
    public const int MaxItems = 50;

    private readonly object _gate = new();
    private readonly List<AppNotification> _items = [];
    private readonly Func<DateTimeOffset> _now;

    public NotificationCenter(Func<DateTimeOffset>? now = null) => _now = now ?? (() => DateTimeOffset.Now);

    public event Action? Changed;

    public int UnreadCount
    {
        get
        {
            lock (_gate) return _items.Count(i => !i.Read);
        }
    }

    /// <summary>Mais recentes primeiro.</summary>
    public IReadOnlyList<AppNotification> Snapshot()
    {
        lock (_gate) return _items.ToList();
    }

    public void Push(string key, NotificationKind kind, string title, string message)
    {
        lock (_gate)
        {
            var index = _items.FindIndex(i => i.Key == key);
            if (index >= 0)
            {
                var old = _items[index];
                // Mesmo conteúdo: não "re-notifica" a cada ciclo de sync.
                if (old.Kind == kind && old.Title == title && old.Message == message) return;
                _items.RemoveAt(index);
            }

            _items.Insert(0, new AppNotification(key, kind, title, message, _now(), Read: false));
            if (_items.Count > MaxItems)
                _items.RemoveRange(MaxItems, _items.Count - MaxItems);
        }

        Changed?.Invoke();
    }

    /// <summary>Remove um alerta cuja causa deixou de existir (ex.: fila de sync zerou).</summary>
    public void Resolve(string key)
    {
        lock (_gate)
        {
            if (_items.RemoveAll(i => i.Key == key) == 0) return;
        }

        Changed?.Invoke();
    }

    public void MarkAllRead()
    {
        lock (_gate)
        {
            if (_items.All(i => i.Read)) return;
            for (var i = 0; i < _items.Count; i++)
                _items[i] = _items[i] with { Read = true };
        }

        Changed?.Invoke();
    }

    public void Clear()
    {
        lock (_gate)
        {
            if (_items.Count == 0) return;
            _items.Clear();
        }

        Changed?.Invoke();
    }
}

public sealed record NewOrderAlert(string Key, string Title, string Message);

/// <summary>
/// Descobre pedidos novos comparando snapshots do sync. A primeira chamada só memoriza o que já existe,
/// para não avisar de tudo que estava aberto antes do login.
/// </summary>
public sealed class NewOrderDetector
{
    public static readonly TimeSpan MaxAge = TimeSpan.FromMinutes(15);
    public const int MaxIndividualAlerts = 5;

    private readonly HashSet<string> _knownDeliveries = [];
    private readonly HashSet<string> _knownComandas = [];
    private readonly Func<DateTimeOffset> _now;
    private bool _seeded;

    public NewOrderDetector(Func<DateTimeOffset>? now = null) => _now = now ?? (() => DateTimeOffset.Now);

    public void Reset()
    {
        _knownDeliveries.Clear();
        _knownComandas.Clear();
        _seeded = false;
    }

    public IReadOnlyList<NewOrderAlert> Detect(IEnumerable<DeliveryOrder> deliveries, IEnumerable<Comanda> comandas)
    {
        var alerts = new List<NewOrderAlert>();
        var firstRun = !_seeded;
        _seeded = true;

        foreach (var d in deliveries)
        {
            if (string.IsNullOrWhiteSpace(d.Id) || !_knownDeliveries.Add(d.Id)) continue;
            if (firstRun) continue;
            // O servidor cria pedidos como "preparando" (valores legados como "pendente" também contam).
            if (d.StatusKey != DeliveryStatus.Preparando) continue;
            if (IsStale(d.CreatedAt)) continue;

            var who = string.IsNullOrWhiteSpace(d.CustomerName) ? "cliente" : d.CustomerName;
            alerts.Add(new NewOrderAlert($"order:delivery:{d.Id}", "Novo pedido de delivery", $"{who} — {d.Total:C}"));
        }

        foreach (var c in comandas)
        {
            if (string.IsNullOrWhiteSpace(c.Id) || !_knownComandas.Add(c.Id)) continue;
            if (firstRun || !c.IsOpen) continue;

            alerts.Add(new NewOrderAlert($"order:comanda:{c.Id}", "Nova comanda aberta", $"Comanda {c.ComandaNumber} — {c.DisplayName}"));
        }

        if (alerts.Count <= MaxIndividualAlerts) return alerts;

        // Rajada (ex.: voltou do offline): um único aviso em vez de dezenas.
        return [new NewOrderAlert($"order:batch:{_now().ToUnixTimeMilliseconds()}", "Novos pedidos", $"{alerts.Count} novos pedidos chegaram")];
    }

    private bool IsStale(long? createdAtMs)
    {
        if (createdAtMs is not long ms || ms <= 0) return false;
        return _now() - DateTimeOffset.FromUnixTimeMilliseconds(ms) > MaxAge;
    }
}
