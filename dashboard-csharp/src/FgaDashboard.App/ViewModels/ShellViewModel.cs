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

    [ObservableProperty] private object _current = null!;

    public ShellViewModel(ProcessJobRunner jobs, HistoryStore history, ActionDispatcher dispatcher, IUiDialogService dialogs,
        PublishedAppsService publishedApps, IConfiguration config)
    {
        _vpsApiUrl = (config["Api:VpsApiUrl"] ?? "https://api.fgaos.com.br").TrimEnd('/');
        _jobs = jobs;
        _history = history;
        _dispatcher = dispatcher;
        _dialogs = dialogs;
        _publishedApps = publishedApps;
        GoHome();
    }

    public void GoHome() => SetCurrent(new HomeViewModel(_jobs, _history, _dialogs, NavigateToModule, _publishedApps, _vpsApiUrl));

    private void NavigateToModule(string moduleKey)
    {
        var module = CatalogService.Find(moduleKey);
        if (module is null) return;
        SetCurrent(new ProductViewModel(module, _jobs, _history, _dispatcher, _dialogs, GoHome));
    }

    private void SetCurrent(object next)
    {
        (Current as IDisposable)?.Dispose();
        Current = next;
    }
}
