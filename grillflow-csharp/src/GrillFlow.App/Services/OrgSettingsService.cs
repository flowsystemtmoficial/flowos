using System.IO;
using System.Text.Json;
using System.Windows;
using GrillFlow.Core.Services;

namespace GrillFlow.App.Services;

/// <summary>Cache local das configs de PDV (mesas, delivery) usadas pela shell e pelo mapa.</summary>
public sealed class OrgSettingsService
{
    private readonly GrillApiService _api;
    private List<int> _tableNumbers = [];

    private static string CachePath => Path.Combine(
        Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
        "GrillFlow", "org-settings.json");

    public OrgSettingsService(GrillApiService api)
    {
        _api = api;
        LoadCache();
    }

    public int TableCount { get; private set; } = 12;
    public IReadOnlyList<int> TableNumbers => _tableNumbers;
    private bool _deliveryEnabled = true;

    /// <summary>Falso também quando o módulo está escondido do desktop; o valor no servidor não muda.</summary>
    public bool DeliveryEnabled => _deliveryEnabled && !GrillAccess.IsHidden("Delivery");
    public decimal ServiceFeePercent { get; private set; } = 10;
    public bool ServiceFeeEnabled { get; private set; } = true;

    /// <summary>Esta loja é a franqueadora de outras unidades (libera o grupo Dashboard Franquia).</summary>
    public bool IsFranchisor { get; private set; }

    public event Action? Changed;

    public async Task RefreshAsync(CancellationToken ct = default)
    {
        await RefreshFranchiseAsync(ct).ConfigureAwait(false);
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

    /// <summary>Quem não é administrador (ou não tem unidades) recebe erro/false: o grupo fica oculto.</summary>
    private async Task RefreshFranchiseAsync(CancellationToken ct)
    {
        var franchisor = false;
        try
        {
            franchisor = (await _api.GetFranchiseAsync(ct).ConfigureAwait(false)).IsFranchisor;
        }
        catch
        {
            // sem permissão ou offline: não é franqueadora para o menu
        }
        IsFranchisor = franchisor;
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
        _deliveryEnabled = deliveryEnabled;
        if (feePercent is decimal p) ServiceFeePercent = p;
        if (feeEnabled is bool e) ServiceFeeEnabled = e;
        SaveCache();
        RaiseChanged();
    }

    private void LoadCache()
    {
        try
        {
            if (!File.Exists(CachePath)) return;
            var saved = JsonSerializer.Deserialize<Cached>(File.ReadAllText(CachePath));
            if (saved == null) return;
            _tableNumbers = NormalizeNumbers(saved.TableNumbers, 12);
            TableCount = _tableNumbers.Count;
            _deliveryEnabled = saved.DeliveryEnabled;
            ServiceFeePercent = saved.ServiceFeePercent;
            ServiceFeeEnabled = saved.ServiceFeeEnabled;
        }
        catch (Exception)
        {
            // cache ilegível: fica com o padrão até o servidor responder
        }
    }

    private void SaveCache()
    {
        try
        {
            Directory.CreateDirectory(Path.GetDirectoryName(CachePath)!);
            File.WriteAllText(CachePath, JsonSerializer.Serialize(
                new Cached(_tableNumbers, _deliveryEnabled, ServiceFeePercent, ServiceFeeEnabled)));
        }
        catch (Exception)
        {
            // sem cache a próxima abertura usa o padrão
        }
    }

    private sealed record Cached(
        List<int> TableNumbers, bool DeliveryEnabled, decimal ServiceFeePercent, bool ServiceFeeEnabled);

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
