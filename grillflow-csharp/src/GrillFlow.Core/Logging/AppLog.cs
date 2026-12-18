using System.Text;

namespace GrillFlow.Core.Logging;

/// <summary>
/// Log em arquivo (um por dia) em <c>%LocalAppData%\GrillFlow\logs</c>. Nunca lança exceção:
/// falha de log não pode derrubar o PDV. Não registre tokens, senhas nem corpo de requisições.
/// </summary>
public static class AppLog
{
    private const int RetentionDays = 14;
    private static readonly object Gate = new();
    private static string? _directory;
    private static bool _cleaned;

    public static string Directory
    {
        get
        {
            lock (Gate)
            {
                return _directory ??= System.IO.Path.Combine(
                    Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
                    "GrillFlow",
                    "logs");
            }
        }
    }

    /// <summary>Troca a pasta de logs (usado em testes).</summary>
    public static void Configure(string directory)
    {
        lock (Gate)
        {
            _directory = directory;
            _cleaned = false;
        }
    }

    /// <summary>
    /// Disparado a cada registro gravado (nível, origem, mensagem, exceção). Usado pela telemetria para
    /// enviar WARN/ERROR ao servidor. Quem assina não pode lançar: exceções do assinante são engolidas.
    /// </summary>
    public static event Action<string, string, string, Exception?>? EntryWritten;

    public static void Info(string source, string message) => Write("INFO", source, message, null);

    public static void Warn(string source, string message, Exception? ex = null) =>
        Write("WARN", source, message, ex);

    public static void Error(string source, string message, Exception? ex = null) =>
        Write("ERROR", source, message, ex);

    private static void Write(string level, string source, string message, Exception? ex)
    {
        try
        {
            var dir = Directory;
            var line = new StringBuilder()
                .Append(DateTimeOffset.Now.ToString("yyyy-MM-dd HH:mm:ss.fff"))
                .Append(' ').Append(level)
                .Append(" [").Append(source).Append("] ")
                .Append(message);
            if (ex != null)
                line.Append(" | ").Append(ex.GetType().Name).Append(": ").Append(ex.Message);
            line.AppendLine();

            lock (Gate)
            {
                System.IO.Directory.CreateDirectory(dir);
                if (!_cleaned)
                {
                    _cleaned = true;
                    DeleteOldLogs(dir);
                }
                var file = System.IO.Path.Combine(dir, $"grillflow-{DateTime.Now:yyyyMMdd}.log");
                System.IO.File.AppendAllText(file, line.ToString(), Encoding.UTF8);
            }
        }
        catch
        {
            // log é best-effort por definição
        }

        try
        {
            EntryWritten?.Invoke(level, source, message, ex);
        }
        catch
        {
            // assinante com defeito não pode quebrar o log
        }
    }

    private static void DeleteOldLogs(string dir)
    {
        var limit = DateTime.Now.AddDays(-RetentionDays);
        foreach (var file in System.IO.Directory.EnumerateFiles(dir, "grillflow-*.log"))
        {
            try
            {
                if (System.IO.File.GetLastWriteTime(file) < limit)
                    System.IO.File.Delete(file);
            }
            catch
            {
                // arquivo em uso — tenta no próximo start
            }
        }
    }
}
