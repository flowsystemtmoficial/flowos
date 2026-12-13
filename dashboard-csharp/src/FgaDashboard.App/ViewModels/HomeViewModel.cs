using System.Collections.ObjectModel;
using System.Diagnostics;
using System.Net.Http;
using System.Windows;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using FgaDashboard.App.Models;
using FgaDashboard.App.Services;

namespace FgaDashboard.App.ViewModels;

public sealed partial class ModuleListItemVm : ObservableObject
{
    public required string Key { get; init; }
    public required string Label { get; init; }
    public required string Icon { get; init; }
    public string Description => Key switch
    {
        "barber" => "Agendamentos e gestão de barbearias",
        "tracker" => "Rastreamento e gestão de veículos",
        "grillflow" => "Pedidos, mesas e operação do restaurante",
        "admin" => "Administração do ecossistema FlowOS",
        "fitflow" => "Academias e aplicativos white-label",
        "autoflow" => "Estoque e vendas de veículos",
        "alinhamento" => "Planejamento e organização pessoal",
        "imobgrowth" => "Apps white-label para corretores (imóveis e leads)",
        "bioflow" => "BioSites rápidos e gestão de plaquinhas NFC",
        "pagina" => "Site e páginas públicas",
        "servidor" => "Desenvolvimento da API local",
        "tools" => "Dependências, análise e limpeza",
        _ => "Publicar todos os sites e aplicativos web",
    };
    public string Accent => Key switch
    {
        "barber" => "#B8A5E8", "tracker" => "#86BEE8", "grillflow" => "#F3AD7C",
        "fitflow" => "#E3C47D", "autoflow" => "#85C5B8", "alinhamento" => "#C7AFE0",
        "imobgrowth" => "#0EA5E9", "bioflow" => "#8B5CF6",
        _ => "#9DB7D3",
    };

    [ObservableProperty] private bool _hasRunningJob;
    [ObservableProperty] private string? _lastStatusLabel;
    [ObservableProperty] private string _lastStatusDot = "muted";
}

/// <summary>Lista de produtos (home) — porta renderProductList em dashboard/public/index.html:696-720.</summary>
public sealed partial class HomeViewModel : ObservableObject, IDisposable
{
    private readonly ProcessJobRunner _jobs;
    private readonly HistoryStore _history;
    private readonly IUiDialogService _dialogs;
    private readonly Action<string> _navigateToModule;
    private readonly Action<JobRecord> _onJobStarted;
    private readonly Action<JobRecord> _onJobExited;
    private readonly Action<JobRecord> _onJobUpdated;
    private readonly Action _onHistoryChanged;

    private readonly List<ModuleListItemVm> _allModules = [];
    private readonly List<ModuleListItemVm> _allTools = [];

    public ObservableCollection<ModuleListItemVm> Modules { get; } = [];
    public ObservableCollection<ModuleListItemVm> Tools { get; } = [];
    public PublishedAppsViewModel Downloads { get; }
    [ObservableProperty] private int _runningCount;
    [ObservableProperty] private string _searchQuery = "";
    [ObservableProperty] private string _vpsStatusText = "VPS: verificando...";
    [ObservableProperty] private string _vpsStatusDot = "muted";

    /// <summary>Últimos 6 comandos (de qualquer produto) — atalho pra voltar ao que estava fazendo.</summary>
    public ObservableCollection<HistoryItemVm> Recentes { get; } = [];

    public HomeViewModel(ProcessJobRunner jobs, HistoryStore history, IUiDialogService dialogs,
        Action<string> navigateToModule, PublishedAppsService publishedApps)
    {
        _jobs = jobs;
        _history = history;
        _dialogs = dialogs;
        _navigateToModule = navigateToModule;
        Downloads = new(publishedApps, dialogs);

        foreach (var m in CatalogService.Modules)
        {
            var vm = new ModuleListItemVm { Key = m.Key, Label = m.Label, Icon = m.Icon };
            if (m.Key is "servidor" or "tools" or "all")
            {
                _allTools.Add(vm);
                Tools.Add(vm);
            }
            else
            {
                _allModules.Add(vm);
                Modules.Add(vm);
            }
        }

        // JobStarted/JobExited disparam de qualquer thread (o corpo do job roda em background) —
        // sempre volta pra UI thread antes de mexer nas ObservableCollection/propriedades ligadas ao XAML.
        _onJobStarted = _ => RunOnUiThread(RefreshRunningDots);
        _onJobExited = _ => RunOnUiThread(RefreshRunningDots);
        _jobs.JobStarted += _onJobStarted;
        _jobs.JobExited += _onJobExited;
        _onJobUpdated = _ => RunOnUiThread(RefreshHotFlags);
        _jobs.JobUpdated += _onJobUpdated;
        _onHistoryChanged = () => RunOnUiThread(ReloadRecentes);
        _history.Changed += _onHistoryChanged;
        RefreshRunningDots();
        ReloadRecentes();
        _ = Downloads.RefreshCommand.ExecuteAsync(null);
        _ = CheckVpsStatusCommand.ExecuteAsync(null);
    }

    partial void OnSearchQueryChanged(string value)
    {
        var q = value?.Trim() ?? "";
        Modules.Clear();
        foreach (var m in _allModules)
            if (q.Length == 0 || m.Label.Contains(q, StringComparison.OrdinalIgnoreCase) || m.Description.Contains(q, StringComparison.OrdinalIgnoreCase) || m.Key.Contains(q, StringComparison.OrdinalIgnoreCase))
                Modules.Add(m);

        Tools.Clear();
        foreach (var t in _allTools)
            if (q.Length == 0 || t.Label.Contains(q, StringComparison.OrdinalIgnoreCase) || t.Description.Contains(q, StringComparison.OrdinalIgnoreCase) || t.Key.Contains(q, StringComparison.OrdinalIgnoreCase))
                Tools.Add(t);
    }

    private void ReloadRecentes()
    {
        Recentes.Clear();
        foreach (var entry in _history.Entries.Where(entry => CatalogService.Find(entry.ModuleKey) is not null).Take(6))
        {
            var module = CatalogService.Find(entry.ModuleKey);
            var action = module?.Actions.FirstOrDefault(a => a.Key == entry.ActionKey);
            Recentes.Add(new HistoryItemVm
            {
                Entry = entry,
                Icon = $"{module?.Icon} {module?.Label ?? entry.ModuleKey}",
                ActionLabel = action?.Label ?? entry.ActionKey,
                CanHot = CanHotOps(entry.Id),
            });
        }

        foreach (var vm in _allModules.Concat(_allTools))
        {
            var last = _history.Entries.FirstOrDefault(e => e.ModuleKey == vm.Key);
            if (last is null)
            {
                vm.LastStatusLabel = null;
                vm.LastStatusDot = "muted";
            }
            else
            {
                var ok = last.Status == JobStatus.Ok;
                var icon = ok ? "✓" : last.Status == JobStatus.Running ? "●" : "✕";
                var timeAgo = new HistoryItemVm { Entry = last, Icon = "", ActionLabel = "" }.TimeAgo;
                vm.LastStatusLabel = $"{icon} {last.ActionKey} · {timeAgo}";
                vm.LastStatusDot = ok ? "ok" : last.Status == JobStatus.Running ? "muted" : "fail";
            }
        }
    }

    /// <summary>Rodando → abre o console; senão abre a página do produto (pra repetir com segurança).</summary>
    [RelayCommand]
    private void OpenRecente(HistoryItemVm item)
    {
        _dialogs.ShowConsole(item.Entry.Id);
    }

    private bool CanHotOps(string jobId) =>
        _jobs.TryGet(jobId) is { Status: JobStatus.Running, CanSendStdin: true };

    private void RefreshHotFlags()
    {
        foreach (var item in Recentes) item.CanHot = CanHotOps(item.Entry.Id);
    }

    /// <summary>Hot reload ("r") direto da lista de atividade recente.</summary>
    [RelayCommand]
    private async Task HotReloadRecente(HistoryItemVm item) => await _jobs.SendStdinAsync(item.Entry.Id, "r");

    /// <summary>Hot restart ("R") direto da lista de atividade recente.</summary>
    [RelayCommand]
    private async Task HotRestartRecente(HistoryItemVm item) => await _jobs.SendStdinAsync(item.Entry.Id, "R");

    private static void RunOnUiThread(Action action)
    {
        var dispatcher = Application.Current?.Dispatcher;
        if (dispatcher is null || dispatcher.CheckAccess()) action();
        else dispatcher.Invoke(action);
    }

    private void RefreshRunningDots()
    {
        var running = _jobs.RunningJobs.Select(j => j.ModuleKey).ToHashSet();
        RunningCount = _jobs.RunningJobs.Count();
        foreach (var m in _allModules.Concat(_allTools)) m.HasRunningJob = running.Contains(m.Key);
    }

    [RelayCommand]
    private async Task CheckVpsStatusAsync()
    {
        VpsStatusText = "VPS: verificando...";
        VpsStatusDot = "muted";
        try
        {
            using var http = new HttpClient { Timeout = TimeSpan.FromSeconds(5) };
            var sw = Stopwatch.StartNew();
            using var res = await http.GetAsync("https://api.fgaos.com.br/health");
            sw.Stop();
            if (res.IsSuccessStatusCode)
            {
                VpsStatusText = $"VPS: Online ({sw.ElapsedMilliseconds}ms)";
                VpsStatusDot = "ok";
            }
            else
            {
                VpsStatusText = $"VPS: HTTP {(int)res.StatusCode}";
                VpsStatusDot = "fail";
            }
        }
        catch
        {
            VpsStatusText = "VPS: Offline";
            VpsStatusDot = "fail";
        }
    }

    [RelayCommand]
    private void Open(string moduleKey) => _navigateToModule(moduleKey);

    public void Dispose()
    {
        _jobs.JobStarted -= _onJobStarted;
        _jobs.JobExited -= _onJobExited;
        _jobs.JobUpdated -= _onJobUpdated;
        _history.Changed -= _onHistoryChanged;
        Downloads.Dispose();
    }
}
