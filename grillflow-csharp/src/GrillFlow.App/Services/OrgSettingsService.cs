using System.Windows;
using GrillFlow.Core.Services;

namespace GrillFlow.App.Services;

/// <summary>Cache local das configs de PDV (mesas, delivery) usadas pela shell e pelo mapa.</summary>
public sealed class OrgSettingsService
{
    private readonly GrillApiService _api;
    private List<int> _tableNumbers = [];

    public OrgSettingsService(GrillApiService api) => _api = api;

    public int TableCount { get; private set; } = 12;
    public IReadOnlyList<int> TableNumbers => _tableNumbers;
    public bool DeliveryEnabled { get; private set; } = true;
    public decimal ServiceFeePercent { get; private set; } = 10;
    public bool ServiceFeeEnabled { get; private set; } = true;

    public event Action? Changed;

    public async Task RefreshAsync(CancellationToken ct = default)
    {
        try
        {
            var cfg = await _api.GetConfigAsync(ct).ConfigureAwait(false);
            if (cfg == null) return;
            Apply(
                cfg.TableCount > 0 ? cfg.TableCount : 12,
                cfg.DeliveryEnabled,
                cfg.ServiceFeePercent,
                cfg.ServiceFeeEnabled,
                cfg.TableNumbers);
        }
        catch
        {
            // mantém últimos valores conhecidos
        }
    }

    public void Apply(
        int tableCount,
        bool deliveryEnabled,
        decimal? feePercent = null,
        bool? feeEnabled = null,
        IEnumerable<int>? tableNumbers = null)
    {
        var numbers = NormalizeNumbers(tableNumbers, tableCount);
        _tableNumbers = numbers;
        TableCount = numbers.Count;
        DeliveryEnabled = deliveryEnabled;
        if (feePercent is decimal p) ServiceFeePercent = p;
        if (feeEnabled is bool e) ServiceFeeEnabled = e;
        RaiseChanged();
    }

    public static List<int> NormalizeNumbers(IEnumerable<int>? raw, int fallbackCount)
    {
        var list = new List<int>();
        var seen = new HashSet<int>();
        if (raw != null)
        {
            foreach (var n in raw)
            {
                if (n < 1 || n > 999) continue;
                if (!seen.Add(n)) continue;
                list.Add(n);
                if (list.Count >= 100) break;
            }
        }

        if (list.Count == 0)
        {
            var count = Math.Clamp(fallbackCount <= 0 ? 12 : fallbackCount, 1, 100);
            for (var i = 1; i <= count; i++) list.Add(i);
        }

        return list;
    }

    private void RaiseChanged()
    {
        var dispatcher = Application.Current?.Dispatcher;
        if (dispatcher != null && !dispatcher.CheckAccess())
        {
            dispatcher.Invoke(() => Changed?.Invoke());
            return;
        }
        Changed?.Invoke();
    }
}
