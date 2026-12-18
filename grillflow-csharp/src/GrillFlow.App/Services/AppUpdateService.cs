using GrillFlow.Core.Logging;
using System.IO;
using System.Windows;
using GrillFlow.App.Views;
using GrillFlow.Core.Config;
using Microsoft.Extensions.Options;
using Velopack;
using Velopack.Locators;

namespace GrillFlow.App.Services;

public sealed class AppUpdateService
{
    private readonly AppUpdateOptions _options;

    public AppUpdateService(IOptions<AppUpdateOptions> options)
    {
        _options = options.Value;
    }

    public async Task CheckAndOfferUpdateAsync(CancellationToken ct = default)
    {
        if (!_options.Enabled)
            return;

        var feedUrl = (_options.FeedUrl ?? "").Trim().TrimEnd('/');
        if (string.IsNullOrWhiteSpace(feedUrl))
            return;

        // Garante que a MainWindow já está visível antes do popup.
        await Application.Current.Dispatcher.InvokeAsync(() => { }, System.Windows.Threading.DispatcherPriority.ApplicationIdle);

        UpdateManager mgr;
        try
        {
            mgr = new UpdateManager(feedUrl + "/");
            if (!mgr.IsInstalled)
                return;
        }
        catch (Exception ex)
        {
            AppLog.Warn("Update", "Velopack não inicializou", ex);
            return;
        }

        var currentVersion = mgr.CurrentVersion?.ToString() ?? "?";

        // Pacote já baixado na sessão anterior e ainda não aplicado.
        var pending = mgr.UpdatePendingRestart;
        if (pending is not null)
        {
            var pendingVersion = pending.Version?.ToString() ?? "nova";
            var applyNow = await AskAsync(
                currentVersion,
                pendingVersion,
                alreadyDownloaded: true).ConfigureAwait(true);
            if (!applyNow.Accepted)
                return;

            try
            {
                await Application.Current.Dispatcher.InvokeAsync(() => applyNow.window.SetApplying());
                mgr.ApplyUpdatesAndRestart(pending);
            }
            catch (Exception ex)
            {
                AppLog.Error("Update", "Falha ao aplicar atualização pendente", ex);
                await Application.Current.Dispatcher.InvokeAsync(() =>
                    applyNow.window.SetError("Falha ao aplicar atualização.\n\n" + ex.Message));
            }
            return;
        }

        UpdateInfo? update;
        string newVersion;
        try
        {
            update = await mgr.CheckForUpdatesAsync().ConfigureAwait(true);
            if (update is null)
                return;
            newVersion = update.TargetFullRelease?.Version?.ToString() ?? "?";
        }
        catch (Exception ex)
        {
            // feed fora do ar ou sem rede: tentamos de novo na próxima abertura
            AppLog.Warn("Update", "Checagem de atualização falhou", ex);
            return;
        }

        var offer = await AskAsync(currentVersion, newVersion, alreadyDownloaded: false).ConfigureAwait(true);
        if (!offer.Accepted)
            return;

        try
        {
            ClearPartialDownloads();

            await mgr.DownloadUpdatesAsync(
                update,
                progress =>
                {
                    Application.Current.Dispatcher.Invoke(() => offer.window.SetProgress(progress));
                },
                ct).ConfigureAwait(true);

            await Application.Current.Dispatcher.InvokeAsync(() => offer.window.SetApplying());
            mgr.ApplyUpdatesAndRestart(update);
        }
        catch (Exception ex)
        {
            AppLog.Error("Update", "Download/instalação da atualização falhou", ex);
            await Application.Current.Dispatcher.InvokeAsync(() =>
                offer.window.SetError(
                    "Não foi possível baixar/instalar a atualização.\n\n" +
                    ex.Message +
                    "\n\nSe preferir, reinstale pelo Setup em dist\\braga\\."));
        }
    }

    private static async Task<(UpdateProgressWindow window, bool Accepted)> AskAsync(
        string currentVersion,
        string newVersion,
        bool alreadyDownloaded)
    {
        UpdateProgressWindow? window = null;
        await Application.Current.Dispatcher.InvokeAsync(() =>
        {
            window = new UpdateProgressWindow(currentVersion, newVersion, alreadyDownloaded)
            {
                Owner = Application.Current.MainWindow,
                Topmost = true,
                ShowInTaskbar = true,
                WindowStartupLocation = WindowStartupLocation.CenterScreen,
            };
            window.Show();
            window.Activate();
            window.Focus();
        });

        if (window is null)
            return (null!, false);

        var accepted = await window.WaitForChoiceAsync().ConfigureAwait(true);
        return (window, accepted);
    }

    private static void ClearPartialDownloads()
    {
        try
        {
            var packagesDir = VelopackLocator.Current?.PackagesDir;
            if (string.IsNullOrWhiteSpace(packagesDir) || !Directory.Exists(packagesDir))
                return;

            foreach (var file in Directory.EnumerateFiles(packagesDir, "*.partial"))
            {
                try { File.Delete(file); } catch { /* ignore */ }
            }
        }
        catch
        {
            // best-effort
        }
    }
}
