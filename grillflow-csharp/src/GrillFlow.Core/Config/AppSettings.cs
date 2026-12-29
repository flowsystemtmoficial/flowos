namespace GrillFlow.Core.Config;

public sealed class ApiOptions
{
    public const string SectionName = "Api";
    public string BaseUrl { get; set; } = "https://api.fgaos.com.br";
    public string Flavor { get; set; } = "grillflow";
    public string OrgSlug { get; set; } = "";
}

public sealed class OfflineOptions
{
    public const string SectionName = "Offline";
    public string DatabasePath { get; set; } = "grillflow-local.db";
    public string DeviceId { get; set; } = "";
}

public sealed class AppUpdateOptions
{
    public const string SectionName = "Update";
    public bool Enabled { get; set; } = true;
    public string FeedUrl { get; set; } = "";

    /// <summary>
    /// true (padrão): checa o feed em segundo plano, baixa sozinho e aplica quando o app fecha,
    /// sem perguntar e sem reiniciar no meio do atendimento. false: só pergunta na abertura.
    /// </summary>
    public bool AutoApply { get; set; } = true;

    /// <summary>De sexta a domingo (pico do restaurante) o PDV não verifica, não baixa e não aplica versão nova.</summary>
    public static bool IsPausedOn(DayOfWeek day) =>
        day is DayOfWeek.Friday or DayOfWeek.Saturday or DayOfWeek.Sunday;

    /// <summary>Intervalo entre checagens enquanto o app está aberto (minutos).</summary>
    public int CheckIntervalMinutes { get; set; } = DefaultCheckIntervalMinutes;

    public const int DefaultCheckIntervalMinutes = 240;
    public const int MinCheckIntervalMinutes = 15;
    public const int MaxCheckIntervalMinutes = 1440;

    /// <summary>Intervalo efetivo: valor ausente/inválido vira o padrão; limitado a 15 min–24 h.</summary>
    public TimeSpan CheckInterval =>
        TimeSpan.FromMinutes(Math.Clamp(
            CheckIntervalMinutes <= 0 ? DefaultCheckIntervalMinutes : CheckIntervalMinutes,
            MinCheckIntervalMinutes,
            MaxCheckIntervalMinutes));
}
