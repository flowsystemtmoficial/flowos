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
    public string Description { get; init; } = "";
    public string Accent { get; init; } = "#9DB7D3";
    public string? LogoPath { get; init; }
    public string Infra { get; init; } = InfraGroups.Outros;
    public int InfraOrder => InfraGroups.IndexOf(Infra);
    public int CatalogIndex { get; init; }

    [ObservableProperty] private bool _hasRunningJob;
    [ObservableProperty] private string? _lastStatusLabel;
    [ObservableProperty] private string _lastStatusDot = "muted";

    public static ModuleListItemVm From(ModuleDef m, AppPaths paths, int index) => new()
    {
        Key = m.Key, Label = m.Label, Icon = m.Icon, Description = m.Description, Accent = m.Accent,
        LogoPath = paths.ResolveLogo(m.Logo), Infra = m.Infra, CatalogIndex = index,
    };

    /// <summary>Preenche "✓ run · há 2d" com a última execução do módulo.</summary>
    public void ApplyLastStatus(HistoryStore history)
    {
        var last = history.Entries.FirstOrDefault(e => e.ModuleKey == Key);
        if (last is null)
        {
            LastStatusLabel = null;
            LastStatusDot = "muted";
            return;
        }
        var ok = last.Status == JobStatus.Ok;
        var icon = ok ? "✓" : last.Status == JobStatus.Running ? "●" : "✕";
        var timeAgo = new HistoryItemVm { Entry = last, Icon = "", ActionLabel = "" }.TimeAgo;
        LastStatusLabel = $"{icon} {last.ActionKey} · {timeAgo}";
        LastStatusDot = ok ? "ok" : last.Status == JobStatus.Running ? "muted" : "fail";
    }
}

/// <summary>Card do painel da home que abre uma seção (publicações, atividade, ferramentas).</summary>
public sealed class SectionCardVm
{
    public required string Key { get; init; }
    public required string Icon { get; init; }
    public required string Title { get; init; }
    public required string Description { get; init; }
    public string Accent { get; init; } = "#9DB7D3";
}

/// <summary>Card de uma infra na home: leva à página com os produtos dela.</summary>
public sealed partial class InfraCardVm : ObservableObject
{
    public required string Name { get; init; }
    public required string Description { get; init; }
    public required string Accent { get; init; }
    public required IReadOnlyList<ModuleListItemVm> Members { get; init; }
    /// <summary>Até 4 logos no card; o resto vira "+N" (evita cortar a fileira).</summary>
    public IReadOnlyList<ModuleListItemVm> PreviewMembers => Members.Take(4).ToList();
    public string MoreLabel => Members.Count > 4 ? $"+{Members.Count - 4}" : "";
    public string CountLabel => Members.Count == 1 ? "1 produto" : $"{Members.Count} produtos";

    [ObservableProperty] private bool _hasRunningJob;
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
    private readonly string _vpsApiUrl;

    private readonly List<ModuleListItemVm> _allModules = [];
    private readonly List<ModuleListItemVm> _allTools = [];

    private readonly Action<string> _navigateToInfra;

    public ObservableCollection<ModuleListItemVm> Modules { get; } = [];
    public ObservableCollection<InfraCardVm> Infras { get; } = [];
    /// <summary>Com busca ativa a home mostra os produtos soltos; sem busca, os cards de infra.</summary>
    public bool IsSearching => !string.IsNullOrWhiteSpace(SearchQuery);

    /// <summary>Seção aberta na home: "" = início; "publicacoes" | "atividade" | "ferramentas".</summary>
    [ObservableProperty] private string _section = "";
    public bool IsMain => Section == "";
    public bool IsPublicacoes => Section == "publicacoes";
    public bool IsAtividade => Section == "atividade";
    public bool IsFerramentas => Section == "ferramentas";
    public bool ShowInfraCards => !IsSearching;
    public bool ShowSearchResults => IsSearching;

    public SectionCardVm[] SectionCards { get; } =
    [
        new() { Key = "publicacoes", Icon = "📦", Title = "Publicações", Description = "Versões publicadas para download pelos usuários", Accent = "#86BEE8" },
        new() { Key = "atividade", Icon = "🕘", Title = "Atividade recente", Description = "Últimas execuções, com hot reload e console", Accent = "#B8A5E8" },
        new() { Key = "ferramentas", Icon = "🧰", Title = "Ambiente e ferramentas", Description = "Backend local, Flutter, Git e deploy geral", Accent = "#85C5B8" },
    ];

    partial void OnSectionChanged(string value)
    {
        OnPropertyChanged(nameof(IsMain));
        OnPropertyChanged(nameof(IsPublicacoes));
        OnPropertyChanged(nameof(IsAtividade));
        OnPropertyChanged(nameof(IsFerramentas));
    }

    [RelayCommand]
    private void OpenSection(string key) => Section = key;

    [RelayCommand]
    private void GoMain() => Section = "";
    public ObservableCollection<ModuleListItemVm> Tools { get; } = [];
    public PublishedAppsViewModel Downloads { get; }
    [ObservableProperty] private int _runningCount;
    [ObservableProperty] private string _searchQuery = "";
    [ObservableProperty] private string _vpsStatusText = "VPS: verificando...";
    [ObservableProperty] private string _vpsStatusDot = "muted";

    /// <summary>Últimos 6 comandos (de qualquer produto) — atalho pra voltar ao que estava fazendo.</summary>
    public ObservableCollection<HistoryItemVm> Recentes { get; } = [];

    public HomeViewModel(ProcessJobRunner jobs, HistoryStore history, IUiDialogService dialogs,
        Action<string> navigateToModule, PublishedAppsService publishedApps, string vpsApiUrl, AppPaths paths, Action<string> navigateToInfra)
    {
        _vpsApiUrl = vpsApiUrl;
        _jobs = jobs;
        _history = history;
        _dialogs = dialogs;
        _navigateToModule = navigateToModule;
        Downloads = new(publishedApps, dialogs);

        foreach (var m in CatalogService.Modules)
        {
            var vm = ModuleListItemVm.From(m, paths, _allModules.Count + _allTools.Count);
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
        _navigateToInfra = navigateToInfra;
        foreach (var infra in InfraGroups.Order)
        {
            var members = _allModules.Where(x => x.Infra == infra).ToList();
            if (members.Count == 0) continue;
            Infras.Add(new InfraCardVm { Name = infra, Description = InfraGroups.Description(infra), Accent = InfraGroups.Accent(infra), Members = members });
        }
        RefreshRunningDots();
        ReloadRecentes();
        _ = Downloads.RefreshCommand.ExecuteAsync(null);
        _ = CheckVpsStatusCommand.ExecuteAsync(null);
    }

    partial void OnSearchQueryChanged(string value)
    {
        var q = value?.Trim() ?? "";
        OnPropertyChanged(nameof(IsSearching));
        OnPropertyChanged(nameof(ShowInfraCards));
        OnPropertyChanged(nameof(ShowSearchResults));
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

        foreach (var vm in _allModules.Concat(_allTools)) vm.ApplyLastStatus(_history);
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
        foreach (var infra in Infras) infra.HasRunningJob = infra.Members.Any(m => m.HasRunningJob);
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
            using var res = await http.GetAsync($"{_vpsApiUrl}/health");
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

    [RelayCommand]
    private void OpenInfra(string infra) => _navigateToInfra(infra);

    public void Dispose()
    {
        _jobs.JobStarted -= _onJobStarted;
        _jobs.JobExited -= _onJobExited;
        _jobs.JobUpdated -= _onJobUpdated;
        _history.Changed -= _onHistoryChanged;
        Downloads.Dispose();
    }
}
