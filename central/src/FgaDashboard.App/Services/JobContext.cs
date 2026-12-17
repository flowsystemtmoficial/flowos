using System.Diagnostics;
using System.Text;

namespace FgaDashboard.App.Services;

/// <summary>
/// Contexto passado pro corpo de uma ação (Actions/*.cs) enquanto ela roda. Uma ação pode
/// disparar vários processos em sequência (ex.: "deploy" = flutter build web, depois vercel
/// deploy) — equivalente a uma função bash chamando vários comandos, só que aqui cada
/// sub-processo tem seu stdout/stderr encanado pro mesmo console do job.
/// </summary>
public sealed class JobContext
{
    private readonly Action<string> _onOutput;
    private Process? _activeProcess;
    public event Action<bool>? StdinReadyChanged;

    public void SetStdinReady(bool ready) => StdinReadyChanged?.Invoke(ready);

    public string RootDir { get; }
    public CancellationToken Token { get; }
    public bool CanSendStdin => _activeProcess is { HasExited: false };

    public JobContext(string rootDir, CancellationToken token, Action<string> onOutput)
    {
        RootDir = rootDir;
        Token = token;
        _onOutput = onOutput;
    }

    public void WriteLine(string text, bool isError = false)
    {
        _onOutput((isError ? "[erro] " : "") + text + "\n");
    }

    public void Write(string text) => _onOutput(text);

    /// <summary>
    /// Roda um comando externo (flutter/vercel/npm/node/git/...) via cmd.exe /c, pra herdar a
    /// mesma resolução de PATH/PATHEXT (.exe/.cmd/.bat) que um terminal normal usaria — CLIs
    /// como flutter/vercel são shims .cmd/.bat no Windows, e Process.Start puro não resolve isso.
    /// </summary>
    public async Task<int> RunProcessAsync(
        string command,
        string arguments,
        string workingDirectory,
        IDictionary<string, string?>? env = null,
        bool markActive = false,
        bool echoCommand = true,
        Action<string>? onOutputLine = null)
    {
        Token.ThrowIfCancellationRequested();

        if (echoCommand)
        {
            WriteLine($"$ {command} {arguments}".TrimEnd());
        }

        var psi = new ProcessStartInfo
        {
            FileName = "cmd.exe",
            WorkingDirectory = workingDirectory,
            UseShellExecute = false,
            CreateNoWindow = true,
            RedirectStandardOutput = true,
            RedirectStandardError = true,
            RedirectStandardInput = true,
            StandardOutputEncoding = Encoding.UTF8,
            StandardErrorEncoding = Encoding.UTF8,
            // Precisa ser Arguments (string crua), não ArgumentList: o comando já vem com suas
            // próprias aspas embutidas (ex.: -t "lib/main_x.dart"). ArgumentList trataria a
            // string inteira como UM argumento e escaparia as aspas internas (\"), que o cmd.exe
            // não desfaz — o flutter recebia o caminho com aspas literais no valor
            // (`Target file ""lib/main_x.dart"" not found`). Arguments passa o texto verbatim,
            // igual alguém digitando no terminal.
            Arguments = $"/d /c {command} {arguments}".Trim(),
        };

        if (env is not null)
        {
            foreach (var (key, value) in env)
            {
                if (value is null) psi.EnvironmentVariables.Remove(key);
                else psi.EnvironmentVariables[key] = value;
            }
        }

        using var process = new Process { StartInfo = psi, EnableRaisingEvents = true };
        process.OutputDataReceived += (_, e) =>
        {
            if (e.Data is not null)
            {
                _onOutput(e.Data + "\n");
                onOutputLine?.Invoke(e.Data);
            }
        };
        process.ErrorDataReceived += (_, e) =>
        {
            if (e.Data is not null)
            {
                _onOutput(e.Data + "\n");
                onOutputLine?.Invoke(e.Data);
            }
        };

        var elapsed = Stopwatch.StartNew();
        try
        {
            process.Start();
        }
        catch (Exception ex)
        {
            WriteLine($"Não foi possível iniciar '{command}': {ex.Message}", isError: true);
            return -1;
        }

        if (markActive) _activeProcess = process;

        process.BeginOutputReadLine();
        process.BeginErrorReadLine();

        using var reg = Token.Register(() => TryKillTree(process));

        try
        {
            await process.WaitForExitAsync(Token).ConfigureAwait(false);
        }
        catch (OperationCanceledException)
        {
            TryKillTree(process);
            throw;
        }
        finally
        {
            WriteLine($"[tempo] {command} {arguments.Split(' ')[0]}: {elapsed.Elapsed.TotalSeconds:F1}s");
            if (ReferenceEquals(_activeProcess, process)) _activeProcess = null;
            if (markActive) SetStdinReady(false);
        }

        return process.ExitCode;
    }

    public async Task<bool> SendStdinAsync(string text)
    {
        var proc = _activeProcess;
        try
        {
            if (proc is null || proc.HasExited) return false;
            await proc.StandardInput.WriteAsync(text);
            await proc.StandardInput.FlushAsync();
            return true;
        }
        catch (Exception ex) when (ex is System.IO.IOException or InvalidOperationException)
        {
            return false;
        }
    }

    private static void TryKillTree(Process process)
    {
        try
        {
            if (process.HasExited) return;
            // flutter/dart/vercel geram processos filhos — matar só o cmd.exe não é suficiente.
            using var killer = Process.Start(new ProcessStartInfo
            {
                FileName = "taskkill",
                ArgumentList = { "/T", "/F", "/PID", process.Id.ToString() },
                UseShellExecute = false,
                CreateNoWindow = true,
                RedirectStandardOutput = true,
                RedirectStandardError = true,
            });
            killer?.WaitForExit(4000);
        }
        catch
        {
            // melhor esforço
        }
    }
}
