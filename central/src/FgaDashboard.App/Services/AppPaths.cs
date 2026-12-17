using System.IO;
using Microsoft.Extensions.Configuration;

namespace FgaDashboard.App.Services;

/// <summary>
/// Localiza a raiz do monorepo FGA OS (pasta que tem CLAUDE.md + frontend/ + servidor/) e
/// resolve os caminhos usados pelas ações (frontend/, pagina/, servidor/, Desktop do usuário).
/// </summary>
public sealed class AppPaths
{
    public string RootDir { get; }
    public string Frontend => Path.Combine(RootDir, "frontend");
    public string Pagina => Path.Combine(RootDir, "pagina");
    public string Servidor => Path.Combine(RootDir, "servidor");
    public string GrillflowPdv => Path.Combine(RootDir, "grillflow-csharp");
    public string DesktopDir { get; }

    /// <summary>Caminho absoluto do logo de um módulo (relativo a frontend/), ou null se não houver arquivo.</summary>
    public string? ResolveLogo(string? relative)
    {
        if (string.IsNullOrWhiteSpace(relative)) return null;
        var full = Path.Combine(Frontend, relative.Replace('/', Path.DirectorySeparatorChar));
        return File.Exists(full) ? full : null;
    }

    public AppPaths(IConfiguration config)
    {
        var overridePath = config["Repo:RootOverride"];
        if (!string.IsNullOrWhiteSpace(overridePath) && Directory.Exists(overridePath))
        {
            RootDir = overridePath;
        }
        else
        {
            RootDir = LocateRepoRoot() ?? AppContext.BaseDirectory;
        }

        DesktopDir = Environment.GetFolderPath(Environment.SpecialFolder.DesktopDirectory);
    }

    private static string? LocateRepoRoot()
    {
        // O app roda de dashboard-csharp/src/FgaDashboard.App/bin/... — sobe até achar
        // os marcadores da raiz do monorepo. CLAUDE.md sozinho já é um nome raro o
        // bastante, mas exigimos também frontend/ e servidor/ pra não confundir com
        // um CLAUDE.md de outro projeto qualquer subindo a árvore de diretórios.
        var dir = new DirectoryInfo(AppContext.BaseDirectory);
        while (dir is not null)
        {
            if (File.Exists(Path.Combine(dir.FullName, "CLAUDE.md")) &&
                Directory.Exists(Path.Combine(dir.FullName, "frontend")) &&
                Directory.Exists(Path.Combine(dir.FullName, "servidor")))
            {
                return dir.FullName;
            }
            dir = dir.Parent;
        }
        return null;
    }
}
