using System.IO;

namespace FgaDashboard.App.Services;

public static class StartupLog
{
    public static void Write(string message)
    {
        try
        {
            File.AppendAllText(Path.Combine(AppContext.BaseDirectory, "startup.log"),
                $"[{DateTimeOffset.UtcNow:O}] {message}{Environment.NewLine}");
        }
        catch { }
    }
}
