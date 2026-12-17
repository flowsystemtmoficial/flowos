using System.Collections.ObjectModel;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using FgaDashboard.App.Models;
using FgaDashboard.App.Services;

namespace FgaDashboard.App.ViewModels;

/// <summary>Página de uma infra (ex.: Growth Restaurante): lista os produtos dela, cada um leva à página do produto.</summary>
public sealed partial class InfraViewModel : ObservableObject
{
    private readonly Action<string> _openModule;
    private readonly Action _goHome;

    public string Name { get; }
    public string Description { get; }
    public string Accent { get; }
    public ObservableCollection<ModuleListItemVm> Modules { get; } = [];

    public InfraViewModel(string infra, ProcessJobRunner jobs, HistoryStore history, AppPaths paths,
        Action<string> openModule, Action goHome)
    {
        Name = infra;
        Description = InfraGroups.Description(infra);
        Accent = InfraGroups.Accent(infra);
        _openModule = openModule;
        _goHome = goHome;

        var running = jobs.RunningJobs.Select(j => j.ModuleKey).ToHashSet();
        var index = 0;
        foreach (var m in CatalogService.Modules.Where(m => m.Infra == infra))
        {
            var vm = ModuleListItemVm.From(m, paths, index++);
            vm.HasRunningJob = running.Contains(m.Key);
            vm.ApplyLastStatus(history);
            Modules.Add(vm);
        }
    }

    [RelayCommand]
    private void Open(string moduleKey) => _openModule(moduleKey);

    [RelayCommand]
    private void GoBack() => _goHome();
}
