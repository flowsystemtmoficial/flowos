using System.IO;
using System.Text.Json;
using GrillFlow.Core.Config;
using GrillFlow.Core.Logging;
using GrillFlow.Core.Services;
using GrillFlow.Offline;
using Microsoft.Extensions.Options;

namespace GrillFlow.App.Services;

public sealed class BackupSettings
{
    /// <summary>Pasta escolhida pelo administrador; vazio = Documentos\GrillFlow\Backups.</summary>
    public string? Folder { get; set; }

    public DateTimeOffset? LastBackupAt { get; set; }
    public DateTimeOffset? LastAutomaticAt { get; set; }

    /// <summary>Falha ou ressalva do último backup, mostrada em Configurações.</summary>
    public string? LastWarning { get; set; }
}

/// <summary>Backup deste computador: pasta de destino, automático diário e restauração.</summary>
public sealed class BackupScheduler
{
    private static readonly TimeSpan CheckInterval = TimeSpan.FromHours(1);

    private readonly BackupService _backup;
    private readonly SyncEngine _sync;
    private readonly ISessionStore _session;
    private readonly ApiOptions _api;
    private readonly AppUpdateService _update;
    private readonly PrinterSettingsService _printer;
    private readonly UiPreferencesService _ui;
    private readonly string _settingsPath;
    private readonly SemaphoreSlim _gate = new(1, 1);
    private bool _started;

    public BackupScheduler(
        BackupService backup,
        SyncEngine sync,
        ISessionStore session,
        IOptions<ApiOptions> api,
        AppUpdateService update,
        PrinterSettingsService printer,
        UiPreferencesService ui)
    {
        _backup = backup;
        _sync = sync;
        _session = session;
        _api = api.Value;
        _update = update;
        _printer = printer;
        _ui = ui;

        var slug = string.IsNullOrWhiteSpace(_api.OrgSlug) ? "default" : _api.OrgSlug;
        var dir = Path.Combine(
            Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
            "GrillFlow",
            slug);
        Directory.CreateDirectory(dir);
        _settingsPath = Path.Combine(dir, "backup.json");
        Settings = Load();
    }

    public BackupSettings Settings { get; }

    public static string DefaultFolder => Path.Combine(
        Environment.GetFolderPath(Environment.SpecialFolder.MyDocuments),
        "GrillFlow",
        "Backups");

    public string Folder => string.IsNullOrWhiteSpace(Settings.Folder) ? DefaultFolder : Settings.Folder;

    public void SetFolder(string folder)
    {
        Settings.Folder = folder;
        Settings.LastWarning = null;
        Save();
    }

    /// <summary>Começa o backup automático: um por dia, conferido na abertura e de hora em hora.</summary>
    public void Start()
    {
        if (_started) return;
        _started = true;
        _ = Task.Run(async () =>
        {
            using var timer = new PeriodicTimer(CheckInterval);
            do
            {
                await RunAutomaticAsync().ConfigureAwait(false);
            }
            while (await timer.WaitForNextTickAsync().ConfigureAwait(false));
        });
    }

    private async Task RunAutomaticAsync()
    {
        try
        {
            if (Settings.LastAutomaticAt?.LocalDateTime.Date == DateTime.Today) return;
            if (string.IsNullOrWhiteSpace(OrgSlug())) return;
            await BackupAsync(BackupKind.Automatic).ConfigureAwait(false);
        }
        catch (Exception ex)
        {
            AppLog.Error("Backup", "Backup automático falhou", ex);
            Settings.LastWarning = $"Backup automático falhou: {ex.Message}";
            Save();
        }
    }

    /// <summary>Gera o backup. Se a pasta escolhida não aceitar, grava na padrão e registra o aviso.</summary>
    public async Task<string> BackupAsync(BackupKind kind)
    {
        await _gate.WaitAsync().ConfigureAwait(false);
        try
        {
            return await Task.Run(() =>
            {
                var context = Context();
                string path;
                string? warning = null;
                try
                {
                    path = _backup.Create(Folder, kind, context);
                }
                catch (Exception ex) when (IsFolderProblem(ex) && Folder != DefaultFolder)
                {
                    AppLog.Warn("Backup", $"Pasta de backup indisponível: {Folder}", ex);
                    path = _backup.Create(DefaultFolder, kind, context);
                    warning = $"A pasta {Folder} está indisponível; o backup foi salvo em {DefaultFolder}.";
                }

                Settings.LastBackupAt = DateTimeOffset.Now;
                if (kind == BackupKind.Automatic) Settings.LastAutomaticAt = DateTimeOffset.Now;
                Settings.LastWarning = warning;
                Save();
                return path;
            }).ConfigureAwait(false);
        }
        finally
        {
            _gate.Release();
        }
    }

    public Task<BackupManifest> InspectAsync(string zipPath)
    {
        var slug = OrgSlug();
        return Task.Run(() => _backup.Inspect(zipPath, slug));
    }

    /// <summary>Restaura com a sincronização parada e recarrega as preferências.</summary>
    public async Task<RestoreResult> RestoreAsync(string zipPath)
    {
        RestoreResult result;
        await _gate.WaitAsync();
        try
        {
            var context = Context();
            result = await _sync.RunExclusiveAsync(() =>
            {
                try
                {
                    return _backup.Restore(zipPath, Folder, context);
                }
                catch (Exception ex) when (IsFolderProblem(ex) && Folder != DefaultFolder)
                {
                    // Pendrive/nuvem fora: o backup de segurança vai para a pasta padrão.
                    return _backup.Restore(zipPath, DefaultFolder, context);
                }
            });
        }
        finally
        {
            _gate.Release();
        }

        _printer.Reload();
        _ui.Reload();
        return result;
    }

    private static bool IsFolderProblem(Exception ex) =>
        ex is IOException or UnauthorizedAccessException or ArgumentException or NotSupportedException;

    /// <summary>A loja do login (é para onde a fila é enviada); sem sessão, a da instalação.</summary>
    private string OrgSlug()
    {
        var context = _session.Context;
        if (!string.IsNullOrWhiteSpace(context?.OrgSlug)) return context.OrgSlug;
        if (!string.IsNullOrWhiteSpace(context?.Organization?.Slug)) return context.Organization.Slug;
        return _api.OrgSlug;
    }

    private BackupContext Context() => new(
        OrgSlug(),
        _update.Status.CurrentVersion,
        _sync.DeviceId,
        new Dictionary<string, string>
        {
            ["printer.json"] = _printer.FilePath,
            ["ui.json"] = _ui.FilePath,
        });

    private BackupSettings Load()
    {
        try
        {
            if (!File.Exists(_settingsPath)) return new BackupSettings();
            return JsonSerializer.Deserialize<BackupSettings>(File.ReadAllText(_settingsPath)) ?? new BackupSettings();
        }
        catch (Exception ex)
        {
            AppLog.Warn("Backup", "Configuração de backup ilegível; usando a padrão", ex);
            return new BackupSettings();
        }
    }

    private void Save()
    {
        try
        {
            File.WriteAllText(_settingsPath, JsonSerializer.Serialize(Settings));
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException)
        {
            AppLog.Warn("Backup", "Não foi possível salvar a configuração de backup", ex);
        }
    }
}
