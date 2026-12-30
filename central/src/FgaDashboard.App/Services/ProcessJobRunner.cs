using System.Collections.Concurrent;
using FgaDashboard.App.Models;

namespace FgaDashboard.App.Services;

public sealed class JobBusyException(JobRecord blocking) : Exception(
    $"\"{blocking.Label}\" já está usando esse mesmo projeto — espera terminar.")
{
    public JobRecord Blocking { get; } = blocking;
}

/// <summary>
/// Motor de execução de jobs — equivalente ao trecho de jobs/resources/SSE de dashboard/server.js,
/// só que em processo (o app WPF É a UI, não precisa de servidor HTTP/SSE). Um "job" é uma ação
/// disparada pelo usuário; seu corpo (<see cref="JobContext"/>) pode rodar vários processos externos
/// em sequência. Só um job por recurso ("frontend", "pagina") ao mesmo tempo — dois builds Flutter
/// concorrentes corrompem o cache .dart_tool.
/// </summary>
public sealed class ProcessJobRunner
{
    private sealed class JobState
    {
        public required JobRecord Record { get; init; }
        public required CancellationTokenSource Cts { get; init; }
        public required JobContext Context { get; init; }
        /// <summary>Guardados para <see cref="RestartProcessAsync"/> repetir a mesma execução.</summary>
        public required Func<JobContext, Task<int>> Body { get; init; }
        public required bool CanSendStdin { get; init; }
        public bool Restarting;
        /// <summary>Completa quando o processo saiu e os recursos já estão livres.</summary>
        public TaskCompletionSource Done { get; } = new(TaskCreationOptions.RunContinuationsAsynchronously);
        public System.Text.StringBuilder Buffer { get; } = new();
        public readonly object Lock = new();
        public bool LogWriteFailed;
        public bool BufferReleased;
        public int RestartCount;
    }

    // Cada hot restart no Chrome prende um contexto WebGL (limite ~16 por aba).
    private const int RestartWarnThreshold = 8;

    private readonly AppPaths _paths;
    private readonly HistoryStore _history;
    private readonly ConcurrentDictionary<string, string> _busyResources = new();
    private readonly ConcurrentDictionary<string, JobState> _jobs = new();

    public event Action<JobRecord>? JobStarted;
    public event Action<string, string>? JobOutput; // jobId, chunk
    public event Action<JobRecord>? JobExited;
    public event Action<JobRecord>? JobUpdated;

    public ProcessJobRunner(AppPaths paths, HistoryStore history)
    {
        _paths = paths;
        _history = history;
    }

    public IEnumerable<JobRecord> RunningJobs => _jobs.Values.Select(j => j.Record).Where(r => r.Status == JobStatus.Running);

    public JobRecord? FindBlocking(IEnumerable<string> resources)
    {
        foreach (var r in resources)
        {
            if (_busyResources.TryGetValue(r, out var jobId) && _jobs.TryGetValue(jobId, out var state))
                return state.Record;
        }
        return null;
    }

    public JobRecord Start(
        string moduleKey,
        string actionKey,
        string label,
        string[] resources,
        string? slug,
        bool canSendStdin,
        Func<JobContext, Task<int>> body,
        string? device = null)
    {
        var blocking = FindBlocking(resources);
        if (blocking is not null) throw new JobBusyException(blocking);

        var id = $"{DateTimeOffset.UtcNow.Ticks:x}-{Guid.NewGuid():N}"[..24];
        var record = new JobRecord
        {
            Id = id,
            ModuleKey = moduleKey,
            ActionKey = actionKey,
            Label = label,
            Slug = slug,
            Device = device,
            Resources = resources,
            CanSendStdin = false,
        };

        var cts = new CancellationTokenSource();
        var ctx = new JobContext(_paths.RootDir, cts.Token, chunk => Emit(id, chunk));
        var state = new JobState
        {
            Record = record,
            Cts = cts,
            Context = ctx,
            Body = body,
            CanSendStdin = canSendStdin,
        };
        _jobs[id] = state;
        ctx.StdinReadyChanged += ready =>
        {
            lock (state.Lock) record.CanSendStdin = canSendStdin && ready && record.Status == JobStatus.Running;
            JobUpdated?.Invoke(record);
        };

        foreach (var r in resources) _busyResources[r] = id;

        _history.Push(new HistoryEntry
        {
            Id = id,
            ModuleKey = moduleKey,
            ActionKey = actionKey,
            Slug = slug,
            Device = device,
            Label = label,
            StartedAt = record.StartedAt,
        });

        JobStarted?.Invoke(record);

        Emit(id, $"[dashboard] {label}\n[dashboard] Início: {record.StartedAt:dd/MM/yyyy HH:mm:ss}\n\n");

        _ = RunBodyAsync(state, body);

        return record;
    }

    private async Task RunBodyAsync(JobState state, Func<JobContext, Task<int>> body)
    {
        var record = state.Record;
        int exitCode;
        JobStatus status;
        try
        {
            exitCode = await body(state.Context).ConfigureAwait(false);
            status = exitCode == 0 ? JobStatus.Ok : JobStatus.Fail;
        }
        catch (OperationCanceledException)
        {
            exitCode = -1;
            status = record.KilledByUser ? JobStatus.Killed : JobStatus.Fail;
        }
        catch (Exception ex)
        {
            Emit(record.Id, $"\n[dashboard] erro inesperado: {ex.Message}\n");
            exitCode = -1;
            status = JobStatus.Fail;
        }

        record.ExitCode = exitCode;
        record.Status = status;
        Emit(record.Id, $"\n[dashboard] Execução encerrada: {status}. Código de saída: {exitCode}.\n");

        foreach (var r in record.Resources)
        {
            if (_busyResources.TryGetValue(r, out var owner) && owner == record.Id)
                _busyResources.TryRemove(r, out _);
        }

        _history.Update(record.Id, h =>
        {
            h.FinishedAt = DateTimeOffset.Now;
            h.ExitCode = exitCode;
            h.Status = status;
        });

        _history.CloseLog(record.Id);
        // O registro do job fica em _jobs até o app fechar (reabrir o console a partir do histórico),
        // mas o buffer em memória é liberado: o log completo está em disco e GetBuffer lê de lá.
        lock (state.Lock)
        {
            if (!state.LogWriteFailed)
            {
                state.Buffer.Clear();
                state.Buffer.Capacity = 0;
                state.BufferReleased = true;
            }
        }

        state.Done.TrySetResult();
        JobExited?.Invoke(record);
    }

    private void Emit(string jobId, string chunk)
    {
        if (_jobs.TryGetValue(jobId, out var state))
        {
            lock (state.Lock)
            {
                state.Buffer.Append(chunk);
                if (!_history.AppendLog(jobId, chunk) && !state.LogWriteFailed)
                {
                    state.LogWriteFailed = true;
                    const string warning = "\n[dashboard] Não foi possível salvar o log em disco. Ele permanece disponível nesta sessão.\n";
                    state.Buffer.Append(warning);
                    chunk += warning;
                }
            }
        }
        JobOutput?.Invoke(jobId, chunk);
    }

    public string GetBuffer(string jobId)
    {
        if (_jobs.TryGetValue(jobId, out var state))
        {
            lock (state.Lock)
            {
                if (!state.BufferReleased) return state.Buffer.ToString();
            }
        }
        var log = _history.ReadLog(jobId);
        return log.Length > 0 ? log : "[dashboard] Esta execução não possui log salvo. Os logs de versões anteriores eram mantidos apenas durante a sessão. Use 'Executar novamente' para iniciar uma nova execução com log persistente.\n";
    }

    public JobRecord? TryGet(string jobId)
    {
        if (_jobs.TryGetValue(jobId, out var state)) return state.Record;
        var entry = _history.Entries.FirstOrDefault(entry => entry.Id == jobId);
        return entry is null ? null : new JobRecord
        {
            Id = entry.Id, ModuleKey = entry.ModuleKey, ActionKey = entry.ActionKey,
            Label = entry.Label, Slug = entry.Slug, Device = entry.Device,
            StartedAt = entry.StartedAt, Status = entry.Status, ExitCode = entry.ExitCode,
            Resources = [], CanSendStdin = false,
        };
    }

    public void Kill(string jobId)
    {
        if (!_jobs.TryGetValue(jobId, out var state)) return;
        state.Record.KilledByUser = true;
        state.Cts.Cancel();
    }

    /// <summary>Jobs sem stdin que "reiniciam" matando o processo e rodando de novo (o PDV é recompilado).</summary>
    public static bool CanRestartProcess(JobRecord record) =>
        record is { Status: JobStatus.Running, ModuleKey: "grillflow-pdv", ActionKey: "run" };

    /// <summary>
    /// Para o job, espera o processo sair e sobe a mesma execução de novo.
    /// Devolve o novo job, ou null se não há o que reiniciar (ou já está reiniciando).
    /// </summary>
    public async Task<JobRecord?> RestartProcessAsync(string jobId)
    {
        if (!_jobs.TryGetValue(jobId, out var state)) return null;
        var record = state.Record;
        lock (state.Lock)
        {
            if (state.Restarting || !CanRestartProcess(record)) return null;
            state.Restarting = true;
        }

        Emit(jobId, "\n[dashboard] Reiniciando: fechando para compilar e abrir de novo...\n");
        Kill(jobId);
        await state.Done.Task;

        return Start(record.ModuleKey, record.ActionKey, record.Label, record.Resources,
            record.Slug, state.CanSendStdin, state.Body, record.Device);
    }

    public async Task SendStdinAsync(string jobId, string text)
    {
        if (!_jobs.TryGetValue(jobId, out var state)) return;
        lock (state.Lock)
        {
            if (!state.Record.CanSendStdin || state.Record.Status != JobStatus.Running) return;
            state.Record.CanSendStdin = false;
        }
        JobUpdated?.Invoke(state.Record);
        if (await state.Context.SendStdinAsync(text).ConfigureAwait(false))
        {
            Emit(jobId, $"[dashboard] {(text == "R" ? "Restart" : "Reload")} solicitado. Aguarde o Flutter concluir.\n");
            if (text == "R")
            {
                var count = Interlocked.Increment(ref state.RestartCount);
                if (count >= RestartWarnThreshold && count % 4 == 0)
                    Emit(jobId, $"[dashboard] ⚠ {count} restarts nesta aba. O Chrome limita contextos WebGL e a tela pode começar a piscar/ficar preta. Use Reload (r) ou clique em \"Reabrir aba\" (fechando a anterior).\n");
            }
            return;
        }
        Emit(jobId, "[dashboard] Não foi possível enviar o comando ao Flutter. Pare a execução e rode novamente.\n");
    }

    /// <summary>Cancela tudo — chamado no fechamento do app pra não deixar flutter/vercel órfãos.</summary>
    public void KillAll()
    {
        foreach (var state in _jobs.Values)
        {
            state.Record.KilledByUser = true;
            state.Cts.Cancel();
        }
    }
}
