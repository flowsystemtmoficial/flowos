using System.Collections.ObjectModel;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.Core.Models;

namespace GrillFlow.App.ViewModels;

public sealed partial class SyncConflictsViewModel : ViewModelBase
{
    private readonly SyncEngineAdapter _sync;

    public ObservableCollection<SyncConflict> Conflicts { get; } = new();

    public SyncConflictsViewModel(SyncEngineAdapter sync) => _sync = sync;

    [RelayCommand]
    private void Load()
    {
        Conflicts.Clear();
        foreach (var c in _sync.GetConflicts()) Conflicts.Add(c);
    }

    [RelayCommand]
    private async Task SyncAsync() => await RunBusyAsync(async () =>
    {
        await _sync.SyncAsync();
        Load();
    });

    [RelayCommand]
    private void Retry(string id)
    {
        _sync.Retry(id);
        Load();
    }
}
