using System.Collections.ObjectModel;
using System.Diagnostics;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using FgaDashboard.App.Models;
using FgaDashboard.App.Services;

namespace FgaDashboard.App.ViewModels;

public sealed partial class PublishedAppsViewModel(PublishedAppsService service, IUiDialogService dialogs) : ObservableObject, IDisposable
{
    private readonly CancellationTokenSource _lifetime = new();
    public ObservableCollection<PublishedApp> Apps { get; } = [];
    [ObservableProperty] private string _status = "Consultando versões publicadas...";
    [ObservableProperty] private string _lastChecked = "";
    [ObservableProperty] private bool _isLoading;
    [ObservableProperty] private bool _isEmpty = true;

    [RelayCommand]
    private async Task RefreshAsync()
    {
        if (IsLoading || _lifetime.IsCancellationRequested) return;
        IsLoading = true;
        IsEmpty = false;
        Status = "Consultando versões publicadas...";
        try
        {
            var result = await service.LoadAsync(_lifetime.Token);
            if (_lifetime.IsCancellationRequested) return;
            Apps.Clear();
            foreach (var app in result.Apps) Apps.Add(app);
            IsEmpty = Apps.Count == 0;
            var available = Apps.Count(app => app.FileAvailable == true);
            Status = $"{available} downloads disponíveis." +
                (string.IsNullOrWhiteSpace(result.Warning) ? "" : $" {result.Warning}");
            LastChecked = "Consulta em " + TimeZoneInfo.ConvertTime(DateTimeOffset.UtcNow,
                TimeZoneInfo.FindSystemTimeZoneById("E. South America Standard Time")).ToString("dd/MM · HH:mm");
        }
        catch (OperationCanceledException) when (_lifetime.IsCancellationRequested) { }
        finally { IsLoading = false; }
    }

    [RelayCommand]
    private void Download(PublishedApp app)
    {
        if (app.DownloadUrl is null) return;
        try { Process.Start(new ProcessStartInfo(app.DownloadUrl.AbsoluteUri) { UseShellExecute = true }); }
        catch (Exception ex) { dialogs.Alert($"Não foi possível abrir o download: {ex.Message}"); }
    }

    public void Dispose() => _lifetime.Cancel();
}
