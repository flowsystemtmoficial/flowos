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
    /// <summary>Pacote baixado, à espera do fechamento do app.</summary>
    private volatile VelopackAsset? _ready;
    private volatile AppUpdateStatus? _status;

    public AppUpdateService(IOptions<AppUpdateOptions> options)
    {
        _options = options.Value;
    }

    private const string PausedText = "Atualização pausada de sexta a domingo.";

    private static bool IsPausedToday => AppUpdateOptions.IsPausedOn(DateTime.Now.DayOfWeek);

    /// <summary>Muda a cada etapa (verificando, baixando, pronta…). Pode disparar em outra thread.</summary>
    public event Action<AppUpdateStatus>? StatusChanged;

    /// <summary>Situação atual da atualização, para a tela de Configurações.</summary>
    public AppUpdateStatus Status => _status ??= BuildInitialStatus();

    /// <summary>Endereço do feed de atualização deste cliente.</summary>
    public string FeedUrl => (_options.FeedUrl ?? "").Trim();

    /// <summary>Como a atualização funciona neste PC, em uma frase.</summary>
    public string ScheduleText
    {
        get
        {
            if (!_options.Enabled || string.IsNullOrWhiteSpace(_options.FeedUrl)) return "Desligada";
            if (!_options.AutoApply) return "Pergunta ao abrir o app (pausada de sexta a domingo)";
            var h = _options.CheckInterval.TotalHours;
            var every = h >= 1 ? $"{h:0.#} h" : $"{_options.CheckInterval.TotalMinutes:0} min";
            return $"Automática: confere a cada {every}, baixa em segundo plano e aplica ao fechar o app (pausada de sexta a domingo)";
        }
    }

    private AppUpdateStatus BuildInitialStatus()
    {
        var mgr = CreateManager();
        var version = mgr?.CurrentVersion?.ToString()
                      ?? typeof(AppUpdateService).Assembly.GetName().Version?.ToString(3)
                      ?? "?";
        if (!_options.Enabled || string.IsNullOrWhiteSpace(_options.FeedUrl))
            return new AppUpdateStatus(AppUpdateState.Unavailable, version, Detail: "Atualização automática desligada neste PC.");
        if (mgr is null)
            return new AppUpdateStatus(AppUpdateState.Unavailable, version,
                Detail: "Rodando fora do instalador (modo desenvolvimento ou portátil): sem atualização automática.");
        return new AppUpdateStatus(AppUpdateState.Idle, version, Detail: IsPausedToday ? PausedText : null);
    }

    private void SetStatus(AppUpdateState state, string? newVersion = null, bool checkedNow = false, string? detail = null)
    {
        var current = Status;
        var next = current with
        {
            State = state,
            NewVersion = newVersion ?? current.NewVersion,
            LastCheckedAt = checkedNow ? DateTimeOffset.Now : current.LastCheckedAt,
            Detail = detail,
        };
        _status = next;
        try { StatusChanged?.Invoke(next); }
        catch (Exception ex) { AppLog.Warn("Update", "Ouvinte do estado da atualização falhou", ex); }
    }

    /// <summary>
    /// Botão "Verificar agora" de Configurações: confere, baixa em segundo plano e deixa agendado para
    /// quando o app fechar (nunca reinicia no meio do atendimento). Não faz nada se já estiver pronto.
    /// </summary>
    public async Task CheckNowAsync(CancellationToken ct = default)
    {
        if (Status.State == AppUpdateState.Unavailable || _ready is not null)
            return;
        if (IsPausedToday)
        {
            SetStatus(AppUpdateState.Idle, detail: PausedText);
            return;
        }
        await Task.Run(() => StageInBackgroundAsync(ct), ct).ConfigureAwait(false);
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
        {
            _ = Status; // já nasce como "Unavailable"
            return;
        }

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

    /// <summary>
    /// Versão instalada (a do Velopack). Fora de uma instalação (dev, pasta solta) usa a versão do assembly.
    /// Vai no heartbeat de telemetria para o Triforce saber o que cada PC está rodando.
    /// </summary>
    public string? CurrentVersion()
    {
        try
        {
            var installed = CreateManager()?.CurrentVersion?.ToString();
            if (!string.IsNullOrWhiteSpace(installed)) return installed;
        }
        catch
        {
            // cai para a versão do assembly
        }
        return typeof(AppUpdateService).Assembly.GetName().Version?.ToString(3);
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
        if (mgr is null || pending is null || IsPausedToday)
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
    /// Chamado no fechamento do app: agenda a aplicação do pacote baixado. Só agenda aqui porque o
    /// Velopack não desfaz o agendamento, e o app pode fechar num dia de pausa.
    /// </summary>
    public void ApplyOnExit()
    {
        var ready = _ready;
        if (ready is null || IsPausedToday)
            return;
        try
        {
            CreateManager()?.WaitExitThenApplyUpdates(ready, silent: true, restart: false);
        }
        catch (Exception ex)
        {
            AppLog.Warn("Update", "Não agendou a atualização; tenta na próxima abertura", ex);
        }
    }

    /// <summary>
    /// Procura versão nova, baixa em segundo plano e deixa pronta para quando o app fechar.
    /// Silencioso: falha de rede só vai para o log e é tentada de novo na próxima checagem.
    /// </summary>
    private async Task StageInBackgroundAsync(CancellationToken ct)
    {
        if (_ready is not null || IsPausedToday || !await _gate.WaitAsync(0, ct).ConfigureAwait(false))
            return;
        try
        {
            if (_ready is not null)
                return;

            var mgr = CreateManager();
            if (mgr is null)
                return;

            var pending = mgr.UpdatePendingRestart;
            if (pending is not null)
            {
                _ready = pending;
                SetStatus(AppUpdateState.Ready, pending.Version?.ToString(), checkedNow: true);
                AppLog.Info("Update", $"Atualização {pending.Version} pronta para quando o app fechar");
                return;
            }

            SetStatus(AppUpdateState.Checking);
            var update = await mgr.CheckForUpdatesAsync().ConfigureAwait(false);
            if (update is null)
            {
                SetStatus(AppUpdateState.UpToDate, checkedNow: true);
                return;
            }

            var newVersion = update.TargetFullRelease?.Version?.ToString() ?? "?";
            AppLog.Info("Update", $"Versão {newVersion} encontrada; baixando em segundo plano");
            SetStatus(AppUpdateState.Downloading, newVersion, checkedNow: true);
            ClearPartialDownloads();
            await mgr.DownloadUpdatesAsync(update, null, ct).ConfigureAwait(false);

            _ready = update.TargetFullRelease;
            SetStatus(AppUpdateState.Ready, newVersion);
            AppLog.Info("Update", $"Versão {newVersion} baixada; será aplicada quando o app fechar");
        }
        catch (OperationCanceledException)
        {
            // encerrando
        }
        catch (Exception ex)
        {
            SetStatus(AppUpdateState.Error, checkedNow: true, detail: ex.Message);
            AppLog.Warn("Update", "Checagem/baixa de atualização em segundo plano falhou; tenta de novo depois", ex);
        }
        finally
        {
            _gate.Release();
        }
    }

    public async Task CheckAndOfferUpdateAsync(CancellationToken ct = default)
    {
        if (!_options.Enabled || IsPausedToday)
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
