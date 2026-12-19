namespace GrillFlow.Core.Services;

/// <summary>Texto "Aberto há 22min" do menu do caixa.</summary>
public static class CaixaOpenedSinceFormatter
{
    public static string Format(long? openedAtMs, DateTimeOffset now)
    {
        if (openedAtMs is null) return "";
        var elapsed = now - DateTimeOffset.FromUnixTimeMilliseconds(openedAtMs.Value);
        if (elapsed < TimeSpan.Zero) elapsed = TimeSpan.Zero;

        if (elapsed.TotalMinutes < 60) return $"Aberto há {(int)elapsed.TotalMinutes}min";
        if (elapsed.TotalHours < 24)
            return $"Aberto há {(int)elapsed.TotalHours}h{elapsed.Minutes:00}";
        return $"Aberto há {(int)elapsed.TotalDays}d {elapsed.Hours}h";
    }
}
