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
    private readonly SemaphoreSlim _gate = new(1, 1);
    private volatile bool _staged;

    public AppUpdateService(IOptions<AppUpdateOptions> options)
    {
        _options = options.Value;
    }

    /// <summary>
    /// Ponto de entrada. Com <see cref="AppUpdateOptions.AutoApply"/> (padrão): aplica na hora uma
    /// atualização que ficou baixada de uma sessão anterior, baixa novas em segundo plano e repete a
    /// checagem a cada <see cref="AppUpdateOptions.CheckInterval"/>; a versão nova passa a valer quando
    /// o app fecha (nunca reinicia no meio do atendimento). Sem AutoApply: pergunta na abertura.
    /// </summary>
    public async Task StartAsync(CancellationToken ct = default)
    {
        if (!_options.Enabled || string.IsNullOrWhiteSpace(_options.FeedUrl))
            return;

        if (!_options.AutoApply)
        {
            await CheckAndOfferUpdateAsync(ct).ConfigureAwait(true);
            return;
        }

        // Garante que a MainWindow já está visível antes de qualquer janela.
        await Application.Current.Dispatcher.InvokeAsync(() => { }, System.Windows.Threading.DispatcherPriority.ApplicationIdle);

        if (await ApplyDownloadedUpdateAtStartupAsync().ConfigureAwait(true))
            return; // o app está reiniciando

        await StageInBackgroundAsync(ct).ConfigureAwait(false);
        _ = Task.Run(() => PeriodicLoopAsync(ct), ct);
    }

    private UpdateManager? CreateManager()
    {
        try
        {
            var feedUrl = (_options.FeedUrl ?? "").Trim().TrimEnd('/');
            var mgr = new UpdateManager(feedUrl + "/");
            return mgr.IsInstalled ? mgr : null;
        }
        catch (Exception ex)
        {
            AppLog.Warn("Update", "Velopack não inicializou", ex);
            return null;
        }
    }

    /// <summary>Pacote já baixado (ex.: o app fechou antes de aplicar): aplica agora, na abertura.</summary>
    private async Task<bool> ApplyDownloadedUpdateAtStartupAsync()
    {
        var mgr = CreateManager();
        var pending = mgr?.UpdatePendingRestart;
        if (mgr is null || pending is null)
            return false;

        var current = mgr.CurrentVersion?.ToString() ?? "?";
        var next = pending.Version?.ToString() ?? "nova";
        UpdateProgressWindow? window = null;
        try
        {
            await Application.Current.Dispatcher.InvokeAsync(() =>
            {
                window = new UpdateProgressWindow(current, next, alreadyDownloaded: true)
                {
                    Owner = Application.Current.MainWindow,
                    Topmost = true,
                    WindowStartupLocation = WindowStartupLocation.CenterScreen,
                };
                window.BeginAutomatic(current, next);
                window.Show();
            });

            AppLog.Info("Update", $"Aplicando atualização já baixada: {current} -> {next}");
            mgr.ApplyUpdatesAndRestart(pending);
            return true;
        }
        catch (Exception ex)
        {
            AppLog.Error("Update", "Falha ao aplicar a atualização baixada; o app segue na versão atual", ex);
            if (window is not null)
                await Application.Current.Dispatcher.InvokeAsync(() => window.Close());
            return false;
        }
    }

    private async Task PeriodicLoopAsync(CancellationToken ct)
    {
        try
        {
            using var timer = new PeriodicTimer(_options.CheckInterval);
            while (await timer.WaitForNextTickAsync(ct).ConfigureAwait(false))
                await StageInBackgroundAsync(ct).ConfigureAwait(false);
        }
        catch (OperationCanceledException)
        {
            // encerrando
        }
        catch (Exception ex)
        {
            AppLog.Warn("Update", "Checagem periódica parou", ex);
        }
    }

    /// <summary>
    /// Procura versão nova, baixa em segundo plano e agenda a aplicação para quando o app fechar.
    /// Silencioso: falha de rede só vai para o log e é tentada de novo na próxima checagem.
    /// </summary>
    private async Task StageInBackgroundAsync(CancellationToken ct)
    {
        if (_staged || !await _gate.WaitAsync(0, ct).ConfigureAwait(false))
            return;
        try
        {
            if (_staged)
                return;

            var mgr = CreateManager();
            if (mgr is null)
                return;

            var pending = mgr.UpdatePendingRestart;
            if (pending is not null)
            {
                mgr.WaitExitThenApplyUpdates(pending, silent: true, restart: false);
                _staged = true;
                AppLog.Info("Update", $"Atualização {pending.Version} agendada para quando o app fechar");
                return;
            }

            var update = await mgr.CheckForUpdatesAsync().ConfigureAwait(false);
            if (update is null)
                return;

            var newVersion = update.TargetFullRelease?.Version?.ToString() ?? "?";
            AppLog.Info("Update", $"Versão {newVersion} encontrada; baixando em segundo plano");
            ClearPartialDownloads();
            await mgr.DownloadUpdatesAsync(update, null, ct).ConfigureAwait(false);

            mgr.WaitExitThenApplyUpdates(update.TargetFullRelease, silent: true, restart: false);
            _staged = true;
            AppLog.Info("Update", $"Versão {newVersion} baixada; será aplicada quando o app fechar");
        }
        catch (OperationCanceledException)
        {
            // encerrando
        }
        catch (Exception ex)
        {
            AppLog.Warn("Update", "Checagem/baixa de atualização em segundo plano falhou; tenta de novo depois", ex);
        }
        finally
        {
            _gate.Release();
        }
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
