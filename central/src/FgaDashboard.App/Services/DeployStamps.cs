using System.IO;
using System.Security.Cryptography;
using System.Text;

namespace FgaDashboard.App.Services;

/// <summary>
/// Marca o último deploy bem-sucedido de cada produto com uma impressão digital do código-fonte
/// (<c>lib/</c>, <c>assets/</c>, pubspec). O "Deploy tudo" usa isso para pular produtos que não mudaram,
/// por exemplo ao repetir a execução depois de uma falha no meio.
/// </summary>
public static class DeployStamps
{
    // Metadados (caminho + tamanho + data) em vez de conteúdo: percorre 94 MB de assets sem lê-los.
    // `web/` fica de fora porque o build o altera e restaura (mudaria a data a cada deploy).
    private static readonly string[] SourceDirs = ["lib", "assets"];
    private static readonly string[] ContentFiles = ["pubspec.yaml", "pubspec.lock", "pubspec_overrides.yaml", ".flutter-version"];

    public static string DefaultDirectory { get; } =
        Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "FgaDashboard", "deploy-stamps");

    public static string Fingerprint(string frontendDir, ModuleConfig cfg, params string[] extra)
    {
        var sb = new StringBuilder();
        sb.Append(cfg.Key).Append('|').Append(cfg.Entrypoint).Append('|').Append(cfg.Flavor)
          .Append('|').Append(cfg.VercelProjectId).Append('|').AppendJoin(',', extra).Append('\n');

        foreach (var dirName in SourceDirs)
        {
            var dir = Path.Combine(frontendDir, dirName);
            if (!Directory.Exists(dir)) continue;
            foreach (var file in Directory.EnumerateFiles(dir, "*", SearchOption.AllDirectories)
                         .OrderBy(f => f, StringComparer.OrdinalIgnoreCase))
            {
                var info = new FileInfo(file);
                sb.Append(Path.GetRelativePath(frontendDir, file)).Append('|')
                  .Append(info.Length).Append('|').Append(info.LastWriteTimeUtc.Ticks).Append('\n');
            }
        }
        foreach (var name in ContentFiles)
        {
            var path = Path.Combine(frontendDir, name);
            sb.Append(name).Append('|').Append(File.Exists(path) ? File.ReadAllText(path) : "missing").Append('\n');
        }
        return Convert.ToHexString(SHA256.HashData(Encoding.UTF8.GetBytes(sb.ToString())));
    }

    public static bool IsUpToDate(string key, string fingerprint, string? directory = null)
    {
        var stamp = StampPath(key, directory);
        try { return File.Exists(stamp) && File.ReadAllText(stamp) == fingerprint; }
        catch (IOException) { return false; }
    }

    public static void Save(string key, string fingerprint, string? directory = null)
    {
        var stamp = StampPath(key, directory);
        Directory.CreateDirectory(Path.GetDirectoryName(stamp)!);
        File.WriteAllText(stamp, fingerprint);
    }

    /// <summary>Esquece todos os deploys (usado em "Limpar cache", para forçar rebuild completo).</summary>
    public static void Clear(string? directory = null)
    {
        try
        {
            var dir = directory ?? DefaultDirectory;
            if (Directory.Exists(dir)) Directory.Delete(dir, recursive: true);
        }
        catch (IOException) { }
    }

    private static string StampPath(string key, string? directory) =>
        Path.Combine(directory ?? DefaultDirectory, $"{key}.stamp");
}
