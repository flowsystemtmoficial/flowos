using System.Collections.ObjectModel;
using System.Windows.Threading;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.App.Controls;
using GrillFlow.App.Services;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;

namespace GrillFlow.App.ViewModels;

public sealed partial class CommandCenterViewModel : ViewModelBase
{
    private readonly AuthService _auth;
    private readonly INavigationService _nav;
    private readonly OrgSettingsService _orgSettings;
    private readonly GrillApiService _api;
    private readonly SyncEngineAdapter _sync;
    private DispatcherTimer? _clockTimer;
    private DispatcherTimer? _refreshTimer;
    private DispatcherTimer? _countTimer;
    private decimal _targetRevenue;
    private decimal _targetTicket;
    private int _targetOrders;

    public ObservableCollection<ModuleCard> PrimaryModules { get; } = new();
    public ObservableCollection<ModuleCard> SecondaryModules { get; } = new();
    public ObservableCollection<CategorySlice> CategoryLegend { get; } = new();
    public ObservableCollection<RankRowVm> ProductRanking { get; } = new();
    public ObservableCollection<RankRowVm> WaiterRanking { get; } = new();

    [ObservableProperty]
    private IList<double> hourlySales = Array.Empty<double>();

    [ObservableProperty]
    private IList<HeatmapPoint> weekHeatmap = Array.Empty<HeatmapPoint>();

    [ObservableProperty]
    private bool hasProductRanking;

    [ObservableProperty]
    private bool hasWaiterRanking;

    [ObservableProperty]
    private bool hasWeekHeatmap;

    [ObservableProperty]
    private string greeting = "Olá";

    [ObservableProperty]
    private string roleHint = "";

    [ObservableProperty]
    private bool hasSecondaryModules;

    [ObservableProperty]
    private string clockText = "";

    [ObservableProperty]
    private string dateText = "";

    [ObservableProperty]
    private string revenueText = "R$ 0,00";

    [ObservableProperty]
    private string ticketText = "R$ 0,00";

    [ObservableProperty]
    private string ordersText = "0";

    [ObservableProperty]
    private string topItemText = "—";

    [ObservableProperty]
    private string topItemHint = "Categoria líder";

    [ObservableProperty]
    private string peakHourText = "—";

    [ObservableProperty]
    private string mesasAbertasText = "0";

    [ObservableProperty]
    private string caixaStatusText = "Fechado";

    [ObservableProperty]
    private string caixaStatusColor = "#FF9AA0A6";

    [ObservableProperty]
    private string comandasText = "0";

    [ObservableProperty]
    private string deliveryText = "0";

    [ObservableProperty]
    private bool deliveryVisible;

    [ObservableProperty]
    private double categoryCarnes;

    [ObservableProperty]
    private double categoryBebidas;

    [ObservableProperty]
    private double categoryExtras;

    [ObservableProperty]
    private string lastUpdatedText = "Atualizando…";

    [ObservableProperty]
    private bool hasSalesToday;

    public CommandCenterViewModel(
        AuthService auth,
        INavigationService nav,
        OrgSettingsService orgSettings,
        GrillApiService api,
        SyncEngineAdapter sync)
    {
        _auth = auth;
        _nav = nav;
        _orgSettings = orgSettings;
        _api = api;
        _sync = sync;
        DeliveryVisible = _orgSettings.DeliveryEnabled;
        Reload();
        StartTimers();
    }

    public void Reload()
    {
        PrimaryModules.Clear();
        SecondaryModules.Clear();
        var role = _auth.Session.User?.Role ?? _auth.Session.Context?.User?.Role;
        var name = GrillAccess.FormatDisplayName(
            _auth.Session.Context?.User?.Username,
            _auth.Session.User?.Email ?? _auth.Session.Context?.User?.Email);
        Greeting = $"Olá, {name.Split(' ').FirstOrDefault() ?? name}";
        RoleHint = "Dashboard diário — pulso da operação em tempo real";
        TickClock();

        foreach (var card in AllModules().Where(m =>
                     m.IsPrimary &&
                     GrillAccess.CanAccessModule(role, m.Key) &&
                     (m.Key != "Delivery" || _orgSettings.DeliveryEnabled)))
            PrimaryModules.Add(card);
        foreach (var card in AllModules().Where(m =>
                     !m.IsPrimary &&
                     GrillAccess.CanAccessModule(role, m.Key)))
            SecondaryModules.Add(card);
        HasSecondaryModules = SecondaryModules.Count > 0;
        DeliveryVisible = _orgSettings.DeliveryEnabled;
    }

    public void OnActivated()
    {
        Reload();
        _ = LoadDashboardAsync();
        StartTimers();
    }

    public void OnDeactivated()
    {
        _clockTimer?.Stop();
        _refreshTimer?.Stop();
        _countTimer?.Stop();
    }

    private void StartTimers()
    {
        _clockTimer ??= new DispatcherTimer { Interval = TimeSpan.FromSeconds(1) };
        _clockTimer.Tick -= OnClockTick;
        _clockTimer.Tick += OnClockTick;
        _clockTimer.Start();

        _refreshTimer ??= new DispatcherTimer { Interval = TimeSpan.FromSeconds(45) };
        _refreshTimer.Tick -= OnRefreshTick;
        _refreshTimer.Tick += OnRefreshTick;
        _refreshTimer.Start();
    }

    private void OnClockTick(object? sender, EventArgs e) => TickClock();

    private void OnRefreshTick(object? sender, EventArgs e) => _ = LoadDashboardAsync();

    private void TickClock()
    {
        var now = DateTime.Now;
        ClockText = now.ToString("HH:mm:ss");
        DateText = now.ToString("dddd, dd MMMM", new System.Globalization.CultureInfo("pt-BR"));
    }

    [RelayCommand]
    private async Task LoadDashboardAsync() => await RunBusyAsync(async () =>
    {
        StrategicData? strategic = null;
        List<ProductRankRow> products = [];
        List<EmployeeFeeRow> waiters = [];
        List<SalesMapCell> map = [];
        var partialErrors = new List<string>();

        try { strategic = await _api.GetStrategicDataAsync(); }
        catch (Exception ex) { partialErrors.Add($"estratégicos ({ShortErr(ex)})"); }
        try { products = await _api.GetTopProductsAsync(1); }
        catch (Exception ex) { partialErrors.Add($"produtos ({ShortErr(ex)})"); }
        try { waiters = await _api.GetEmployeeFeesAsync(1); }
        catch (Exception ex) { partialErrors.Add($"garçons ({ShortErr(ex)})"); }
        try { map = await _api.GetSalesMapAsync(7); }
        catch (Exception ex) { partialErrors.Add($"mapa ({ShortErr(ex)})"); }

        ApplyStrategic(strategic ?? new StrategicData());
        ApplyProductRanking(products);
        ApplyWaiterRanking(waiters);
        ApplyWeekHeatmap(map);
        await ApplyOpsSnapshotAsync();
        LastUpdatedText = $"Atualizado às {DateTime.Now:HH:mm:ss}";
        if (partialErrors.Count > 0)
            ErrorMessage = "Métricas parciais: " + string.Join(", ", partialErrors);
    });

    private static string ShortErr(Exception ex) =>
        GrillFlow.Core.Json.ApiErrorParser.ToUserMessage(ex.Message) is { Length: > 0 } m
            ? (m.Length > 48 ? m[..45] + "…" : m)
            : "falha";

    private void ApplyProductRanking(List<ProductRankRow> rows)
    {
        ProductRanking.Clear();
        var top = rows.OrderByDescending(r => r.Revenue).Take(8).ToList();
        var max = top.FirstOrDefault()?.Revenue ?? 0m;
        var culture = System.Globalization.CultureInfo.GetCultureInfo("pt-BR");
        for (var i = 0; i < top.Count; i++)
        {
            var r = top[i];
            ProductRanking.Add(new RankRowVm
            {
                Rank = i + 1,
                Title = string.IsNullOrWhiteSpace(r.ProductName) ? "Produto" : r.ProductName,
                Subtitle = $"{r.Qty} un.",
                ValueText = r.Revenue.ToString("C", culture),
                BarRatio = max > 0 ? (double)(r.Revenue / max) : 0,
                AccentHex = i == 0 ? "#FFFFB300" : "#FFFF4500",
            });
        }
        HasProductRanking = ProductRanking.Count > 0;
    }

    private void ApplyWaiterRanking(List<EmployeeFeeRow> rows)
    {
        WaiterRanking.Clear();
        var top = rows.OrderByDescending(r => r.Total).Take(8).ToList();
        var max = top.FirstOrDefault()?.Total ?? 0m;
        var culture = System.Globalization.CultureInfo.GetCultureInfo("pt-BR");
        for (var i = 0; i < top.Count; i++)
        {
            var r = top[i];
            var name = FormatPersonName(r.ClosedBy);
            WaiterRanking.Add(new RankRowVm
            {
                Rank = i + 1,
                Title = name,
                Subtitle = r.SalesCount == 1 ? "1 fechamento" : $"{r.SalesCount} fechamentos",
                ValueText = r.Total.ToString("C", culture),
                BarRatio = max > 0 ? (double)(r.Total / max) : 0,
                AccentHex = i == 0 ? "#FFFFB300" : "#FFFF6A00",
            });
        }
        HasWaiterRanking = WaiterRanking.Count > 0;
    }

    private void ApplyWeekHeatmap(List<SalesMapCell> cells)
    {
        var max = cells.Count == 0 ? 0m : cells.Max(c => c.Total);
        var points = cells
            .Where(c => c.Hour is >= 11 and <= 22)
            .Select(c => new HeatmapPoint
            {
                Dow = c.Dow,
                Hour = c.Hour,
                RawTotal = (double)c.Total,
                Intensity = max > 0 ? (double)(c.Total / max) : 0,
            })
            .ToList();
        WeekHeatmap = points;
        HasWeekHeatmap = points.Any(p => p.Intensity > 0);
    }

    private static string FormatPersonName(string? raw)
    {
        if (string.IsNullOrWhiteSpace(raw)) return "Sem nome";
        var value = raw.Trim();
        if (value.Contains('@'))
            value = value.Split('@')[0];
        value = value.Replace('.', ' ').Replace('_', ' ');
        var parts = value.Split(' ', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries);
        if (parts.Length == 0) return "Sem nome";
        return string.Join(' ', parts.Select(p =>
            char.ToUpperInvariant(p[0]) + (p.Length > 1 ? p[1..].ToLowerInvariant() : "")));
    }

    private void ApplyStrategic(StrategicData data)
    {
        _targetRevenue = data.TotalRevenue;
        _targetTicket = data.TicketMedio;
        _targetOrders = data.CustomersServed;
        HasSalesToday = data.TotalRevenue > 0 || data.CustomersServed > 0;

        var hours = data.SalesByHour ?? [];
        var series = new double[24];
        for (var i = 0; i < 24; i++)
            series[i] = i < hours.Count ? hours[i] : 0;
        HourlySales = series;

        var cats = data.Categories ?? new StrategicCategories();
        CategoryCarnes = (double)cats.Carnes;
        CategoryBebidas = (double)cats.Bebidas;
        CategoryExtras = (double)cats.Extras;

        var catTotal = cats.Carnes + cats.Bebidas + cats.Extras;
        CategoryLegend.Clear();
        AddLegend("Carnes", cats.Carnes, catTotal, "#FF4500");
        AddLegend("Bebidas", cats.Bebidas, catTotal, "#FFB300");
        AddLegend("Extras", cats.Extras, catTotal, "#88AAAAAA");

        var leader = new[]
        {
            ("Carnes & espetos", cats.Carnes),
            ("Bebidas", cats.Bebidas),
            ("Extras", cats.Extras),
        }.OrderByDescending(x => x.Item2).First();
        TopItemText = leader.Item2 > 0 ? leader.Item1 : "Aguardando vendas";
        TopItemHint = catTotal > 0
            ? $"{leader.Item2 / catTotal:P0} do faturamento"
            : "Categoria líder do dia";

        var peakHour = 0;
        var peakVal = 0.0;
        for (var i = 0; i < HourlySales.Count; i++)
        {
            if (HourlySales[i] > peakVal)
            {
                peakVal = HourlySales[i];
                peakHour = i;
            }
        }
        PeakHourText = peakVal > 0 ? $"{peakHour:00}h" : "—";

        AnimateCounters();
    }

    private void AddLegend(string name, decimal amount, decimal total, string color)
    {
        CategoryLegend.Add(new CategorySlice
        {
            Name = name,
            Amount = amount,
            AmountText = amount.ToString("C", System.Globalization.CultureInfo.GetCultureInfo("pt-BR")),
            PercentText = total > 0 ? (amount / total).ToString("P0") : "0%",
            ColorHex = color,
        });
    }

    private async Task ApplyOpsSnapshotAsync()
    {
        try
        {
            var tables = await _sync.GetTablesAsync();
            MesasAbertasText = tables.Count(t => t.IsOccupied).ToString();
        }
        catch
        {
            MesasAbertasText = "—";
        }

        var caixa = _sync.GetCachedCaixa();
        if (caixa?.IsOpen == true)
        {
            CaixaStatusText = "Aberto";
            CaixaStatusColor = "#FF4CAF50";
        }
        else
        {
            CaixaStatusText = "Fechado";
            CaixaStatusColor = "#FF9AA0A6";
        }

        ComandasText = _sync.GetCachedComandas()
            .Count(c => !string.Equals(c.Status, "fechada", StringComparison.OrdinalIgnoreCase)
                        && !string.Equals(c.Status, "closed", StringComparison.OrdinalIgnoreCase))
            .ToString();

        DeliveryText = _sync.GetCachedDeliveries()
            .Count(d => !string.Equals(d.Status, "entregue", StringComparison.OrdinalIgnoreCase)
                        && !string.Equals(d.Status, "cancelado", StringComparison.OrdinalIgnoreCase))
            .ToString();
    }

    private void AnimateCounters()
    {
        _countTimer?.Stop();
        var startRev = 0m;
        var startTicket = 0m;
        var startOrders = 0;
        var start = DateTime.UtcNow;
        const double ms = 900;
        var culture = System.Globalization.CultureInfo.GetCultureInfo("pt-BR");

        _countTimer = new DispatcherTimer { Interval = TimeSpan.FromMilliseconds(16) };
        _countTimer.Tick += (_, _) =>
        {
            var t = Math.Clamp((DateTime.UtcNow - start).TotalMilliseconds / ms, 0, 1);
            var eased = 1 - Math.Pow(1 - t, 3);
            RevenueText = (startRev + (_targetRevenue - startRev) * (decimal)eased).ToString("C", culture);
            TicketText = (startTicket + (_targetTicket - startTicket) * (decimal)eased).ToString("C", culture);
            OrdersText = ((int)(startOrders + (_targetOrders - startOrders) * eased)).ToString();
            if (t >= 1) _countTimer.Stop();
        };
        _countTimer.Start();
    }

    private static IEnumerable<ModuleCard> AllModules() =>
    [
        new() { Key = "Caixa", Title = "Caixa & Balcão", Subtitle = "Turno e vendas rápidas", Accent = "#FFB300", Icon = "▣", IsPrimary = true },
        new() { Key = "Mesas", Title = "Mesas", Subtitle = "Mapa do salão", Accent = "#FF4500", Icon = "▦", IsPrimary = true },
        new() { Key = "Comandas", Title = "Comandas", Subtitle = "Pedidos avulsos", Accent = "#FF6A00", Icon = "☰", IsPrimary = true },
        new() { Key = "Delivery", Title = "Delivery", Subtitle = "Entregas ativas", Accent = "#FF8C00", Icon = "➤", IsPrimary = true },
        new() { Key = "Settings", Title = "Configurações", Subtitle = "Conta e preferências", Accent = "#FF4500", Icon = "…" },
    ];

    [RelayCommand]
    private void Open(string key) => _nav.Navigate(key);

    [RelayCommand]
    private Task RefreshAsync() => LoadDashboardAsync();
}
