using System.Collections.ObjectModel;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.App.Services;
using GrillFlow.Core.Models;

namespace GrillFlow.App.ViewModels;

public sealed partial class SyncConflictsViewModel : ViewModelBase
{
    private readonly SyncEngineAdapter _sync;
    private readonly IDialogService _dialogs;

    public ObservableCollection<SyncConflict> Conflicts { get; } = new();

    public SyncConflictsViewModel(SyncEngineAdapter sync, IDialogService dialogs)
    {
        _sync = sync;
        _dialogs = dialogs;
    }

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

    [RelayCommand]
    private void Discard(string id)
    {
        if (!_dialogs.Confirm(
                "Descartar esta operação? Ela não será enviada ao servidor.",
                "Descartar"))
            return;
        _sync.Discard(id);
        Load();
    }
}
