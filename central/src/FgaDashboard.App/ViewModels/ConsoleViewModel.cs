using System.Windows;
using System.Windows.Documents;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using FgaDashboard.App.Models;
using FgaDashboard.App.Services;

namespace FgaDashboard.App.ViewModels;

/// <summary>Console ao vivo de um job — porta openConsoleModal em dashboard/public/index.html:345-408.</summary>
public sealed partial class ConsoleViewModel : ObservableObject, IDisposable
{
    private readonly ProcessJobRunner _jobs;
    private readonly string _jobId;
    private readonly AnsiRunState _ansiState = new();
    private readonly Paragraph _paragraph = new();

    public FlowDocument Document { get; } = new() { PageWidth = 5000 };

    [ObservableProperty] private string _title = "Carregando...";
    [ObservableProperty] private string _statusDot = "muted";
    [ObservableProperty] private bool _isRunning = true;
    [ObservableProperty] private bool _canSendStdin;
    [ObservableProperty] private bool _canRestart;

    [ObservableProperty] private bool _canReopenBrowser;
    private string? _browserUrl;

    public event Action? RequestClose;
    /// <summary>O processo foi reiniciado: id do novo job, para o console ser trocado.</summary>
    public event Action<string>? Restarted;

    /// <summary>Reabre a aba do app no navegador (modo "PC no seu navegador"), sem reiniciar o Flutter.</summary>
    [RelayCommand]
    private void OpenBrowser()
    {
        if (_browserUrl is null) return;
        try
        {
            System.Diagnostics.Process.Start(new System.Diagnostics.ProcessStartInfo(_browserUrl) { UseShellExecute = true });
        }
        catch (Exception ex)
        {
            AnsiTextConverter.AppendChunk(_paragraph, $"[dashboard] Não foi possível abrir {_browserUrl}: {ex.Message}\n", _ansiState);
        }
    }

    public ConsoleViewModel(ProcessJobRunner jobs, string jobId)
    {
        _jobs = jobs;
        _jobId = jobId;
        Document.Blocks.Add(_paragraph);

        _jobs.JobOutput += OnJobOutput;
        _jobs.JobExited += OnJobExited;
        _jobs.JobUpdated += OnJobExited;

        var record = _jobs.TryGet(jobId);
        AnsiTextConverter.AppendChunk(_paragraph, _jobs.GetBuffer(jobId), _ansiState);
        if (record is not null) RefreshHeader(record);
        else
        {
            Title = "Console indisponível (job não encontrado)";
            IsRunning = false;
        }
    }

    private void OnJobOutput(string jobId, string chunk)
    {
        if (jobId != _jobId) return;
        Application.Current?.Dispatcher.Invoke(() => AnsiTextConverter.AppendChunk(_paragraph, chunk, _ansiState));
    }

    private void OnJobExited(JobRecord record)
    {
        if (record.Id != _jobId) return;
        Application.Current?.Dispatcher.Invoke(() => RefreshHeader(record));
    }

    private void RefreshHeader(JobRecord record)
    {
        IsRunning = record.Status == JobStatus.Running;
        CanSendStdin = record.CanSendStdin && IsRunning;
        CanRestart = CanSendStdin || ProcessJobRunner.CanRestartProcess(record);
        if (record is { Device: "webserver", ActionKey: "run" })
        {
            _browserUrl = $"http://localhost:{FlutterRunWorkspace.WebPort(record.ModuleKey)}";
            CanReopenBrowser = IsRunning;
        }
        Title = (IsRunning ? "Rodando: " : "Terminou: ") + record.Label;
        if (!IsRunning && record.ExitCode is { } code) Title += $" — código {code}";
        StatusDot = record.Status switch
        {
            JobStatus.Running => "running",
            JobStatus.Ok => "ok",
            JobStatus.Fail => "fail",
            JobStatus.Killed => "killed",
            _ => "muted",
        };
    }

    [RelayCommand]
    private void Kill() => _jobs.Kill(_jobId);

    /// <summary>Hot reload ("r"): aplica a mudança sem recriar o app. Prefira ao restart no Chrome.</summary>
    [RelayCommand]
    private async Task ReloadAsync() => await _jobs.SendStdinAsync(_jobId, "r");

    /// <summary>No PDV fecha, recompila e abre de novo. No Flutter é o hot restart ("R"): recria o app. No Chrome, cada restart prende um contexto WebGL —
    /// depois de muitos a tela começa a piscar ("Too many active WebGL contexts"); aí feche a aba e rode de novo.</summary>
    [RelayCommand]
    private async Task RestartAsync()
    {
        if (_jobs.TryGet(_jobId) is not { } record || !ProcessJobRunner.CanRestartProcess(record))
        {
            await _jobs.SendStdinAsync(_jobId, "R");
            return;
        }

        try
        {
            if (await _jobs.RestartProcessAsync(_jobId) is { } job) Restarted?.Invoke(job.Id);
        }
        catch (Exception ex)
        {
            MessageBox.Show($"Erro ao reiniciar: {ex.Message}", "FGA OS Dashboard", MessageBoxButton.OK, MessageBoxImage.Warning);
        }
    }

    /// <summary>Copia o log inteiro (sem códigos de cor ANSI) — pra colar num chat/issue.</summary>
    [RelayCommand]
    private void Copy()
    {
        var texto = System.Text.RegularExpressions.Regex.Replace(_jobs.GetBuffer(_jobId), @"\x1B\[[0-9;?]*[ -/]*[@-~]", "");
        try
        {
            Clipboard.SetText(texto);
            CopiedHint = "Copiado ✓";
        }
        catch
        {
            CopiedHint = "Falhou ao copiar";
        }
    }

    [ObservableProperty] private string _copiedHint = "Copiar log";

    [RelayCommand]
    private void Clear()
    {
        _paragraph.Inlines.Clear();
    }

    [RelayCommand]
    private void Close() => RequestClose?.Invoke();

    public void Dispose()
    {
        _jobs.JobOutput -= OnJobOutput;
        _jobs.JobExited -= OnJobExited;
        _jobs.JobUpdated -= OnJobExited;
    }
}
