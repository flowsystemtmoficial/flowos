using CommunityToolkit.Mvvm.ComponentModel;
using FgaDashboard.App.Services;
using Microsoft.Extensions.Configuration;

namespace FgaDashboard.App.ViewModels;

/// <summary>Host de navegação (troca HomeViewModel &lt;-&gt; ProductViewModel) — substitui o hash router do JS.</summary>
public sealed partial class ShellViewModel : ObservableObject
{
    private readonly ProcessJobRunner _jobs;
    private readonly HistoryStore _history;
    private readonly ActionDispatcher _dispatcher;
    private readonly IUiDialogService _dialogs;
    private readonly PublishedAppsService _publishedApps;
    private readonly string _vpsApiUrl;
    private readonly AppPaths _paths;
    private readonly FitflowBackend _fitflowBackend;

    [ObservableProperty] private object _current = null!;

    /// <summary>Barra lateral fixa com os jobs em execução.</summary>
    public RunningSidebarViewModel Sidebar { get; }

    public ShellViewModel(ProcessJobRunner jobs, HistoryStore history, ActionDispatcher dispatcher, IUiDialogService dialogs,
        PublishedAppsService publishedApps, IConfiguration config, AppPaths paths, FitflowBackend fitflowBackend)
    {
        _fitflowBackend = fitflowBackend;
        _paths = paths;
        _vpsApiUrl = (config["Api:VpsApiUrl"] ?? "https://api.fgaos.com.br").TrimEnd('/');
        _jobs = jobs;
        _history = history;
        _dispatcher = dispatcher;
        _dialogs = dialogs;
        _publishedApps = publishedApps;
        Sidebar = new RunningSidebarViewModel(jobs, dialogs, key => NavigateToModule(key));
        GoHome();
    }

    public void GoHome() => SetCurrent(new HomeViewModel(_jobs, _history, _dialogs, key => NavigateToModule(key), _publishedApps, _vpsApiUrl, _paths, NavigateToInfra));

    private void NavigateToInfra(string infra) =>
        SetCurrent(new InfraViewModel(infra, _jobs, _history, _paths, key => NavigateToModule(key, infra), GoHome));

    /// <summary>Abre o produto; "voltar" retorna à página da infra de onde veio (ou à home, se veio da busca).</summary>
    public void NavigateToModule(string moduleKey, string? fromInfra = null)
    {
        var module = CatalogService.Find(moduleKey);
        if (module is null) return;
        Action back = fromInfra is null ? GoHome : () => NavigateToInfra(fromInfra);
        SetCurrent(new ProductViewModel(module, _jobs, _history, _dispatcher, _dialogs, back, _paths, _fitflowBackend));
    }

    private void SetCurrent(object next)
    {
        (Current as IDisposable)?.Dispose();
        Current = next;
    }
}
