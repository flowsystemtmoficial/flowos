namespace FgaDashboard.App.Models;

public enum JobStatus
{
    Running,
    Ok,
    Fail,
    Killed,
    /// <summary>Job "running" que não sobreviveu a um fechamento do app (sem resume, ao contrário do server.js original).</summary>
    Interrupted,
}

/// <summary>Um job em execução (uma ação disparada pelo usuário). Espelha o `job` de dashboard/server.js.</summary>
public sealed class JobRecord
{
    public required string Id { get; init; }
    public required string ModuleKey { get; init; }
    public required string ActionKey { get; init; }
    public required string Label { get; init; }
    public string? Slug { get; init; }

    /// <summary>Dispositivo escolhido (web/wifi/mobile/windows) — usado pra repetir pelo histórico.</summary>
    public string? Device { get; init; }
    public required string[] Resources { get; init; }
    public DateTimeOffset StartedAt { get; init; } = DateTimeOffset.Now;

    public JobStatus Status { get; set; } = JobStatus.Running;
    public int? ExitCode { get; set; }
    public bool KilledByUser { get; set; }
    public bool CanSendStdin { get; set; }
}

/// <summary>Entrada persistida de histórico (%AppData%\FgaDashboard\history.json).</summary>
public sealed class HistoryEntry
{
    public required string Id { get; init; }
    public required string ModuleKey { get; init; }
    public required string ActionKey { get; init; }
    public string? Slug { get; init; }
    public string? Device { get; init; }
    public required string Label { get; init; }
    public DateTimeOffset StartedAt { get; init; }
    public DateTimeOffset? FinishedAt { get; set; }
    public int? ExitCode { get; set; }
    public JobStatus Status { get; set; } = JobStatus.Running;
}
