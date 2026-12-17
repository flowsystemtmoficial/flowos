namespace FgaDashboard.App.Services;

/// <summary>Metadados fixos por app Flutter. Porta as associative arrays de scripts/lib/config.sh.</summary>
public sealed class ModuleConfig
{
    public required string Key { get; init; }
    public string ProjectSubdir { get; init; } = "frontend";
    public required string Entrypoint { get; init; }
    public string? Flavor { get; init; }
    public string RunFlavorArgument(string device) =>
        Flavor is not null && device is "mobile" or "windows" ? $"--flavor {Flavor}" : "";

    /// <summary>
    /// Nome aceito por <c>frontend/scripts/filter_assets.js</c> para podar assets de outros produtos
    /// (os mesmos filtros que o CI usa nos builds web). null = flavor sem filtro, empacota tudo.
    /// </summary>
    public string? AssetFilterName => Flavor switch
    {
        "barberflow" or "tracker" or "grillflow" or "admin" or "fitflow" or "autoflow" or "imobgrowth"
            or "bioflow" or "cerebro" or "financeiro" => Flavor,
        "alinhamento" => "triforce",
        _ => null,
    };

    public required string AppName { get; init; }
    public required string VercelProject { get; init; }
    public required string VercelProjectId { get; init; }
    public string? VercelUrl { get; init; }
    public required string WebTitle { get; init; }
    public required string WebIconRelativePath { get; init; }

    public static readonly IReadOnlyDictionary<string, ModuleConfig> All = new Dictionary<string, ModuleConfig>
    {
        ["barber"] = new()
        {
            Key = "barber",
            Entrypoint = "lib/main_barber.dart",
            Flavor = "barberflow",
            AppName = "Agenda OS",
            VercelProject = "barberflow",
            VercelProjectId = "prj_bZVWudIfyAUSvKiUcZa6sjMjS39e",
            VercelUrl = "https://barberflow.vercel.app",
            WebTitle = "Agenda OS",
            WebIconRelativePath = "assets/logos/agendaos/logo-agendaos.png",
        },
        ["tracker"] = new()
        {
            Key = "tracker",
            Entrypoint = "lib/main_tracker.dart",
            Flavor = "tracker",
            AppName = "SentinelaGPS",
            VercelProject = "sentinelagps",
            VercelProjectId = "prj_lLl9AWWBlIgw6Jvtt0wQHS22Mlcw",
            VercelUrl = "https://sentinelagps.vercel.app",
            WebTitle = "Sentinela GPS",
            WebIconRelativePath = "assets/logos/sentinelagps/icon_tracker_final.png",
        },
        ["grillflow"] = new()
        {
            Key = "grillflow",
            Entrypoint = "lib/main_grillflow.dart",
            Flavor = "grillflow",
            AppName = "GrillFlow",
            VercelProject = "grillflow",
            VercelProjectId = "prj_7sPCDLZIhAgWcssIyrE5hWLRGGJY",
            VercelUrl = "https://grillflow.vercel.app",
            WebTitle = "GrillFlow",
            WebIconRelativePath = "assets/logos/grillflow/grillflow.png",
        },
        ["admin"] = new()
        {
            Key = "admin",
            Entrypoint = "lib/main_admin.dart",
            Flavor = "admin",
            AppName = "FGA_Group",
            VercelProject = "fgaos",
            VercelProjectId = "prj_oT8kX32jRoTnNtsApAvMa1M0SFmi",
            VercelUrl = "https://fgaos.vercel.app",
            WebTitle = "FGA OS Admin",
            WebIconRelativePath = "assets/logos/FGA OS/Logo_slogan(branco).png",
        },
        ["fitflow"] = new()
        {
            Key = "fitflow",
            Entrypoint = "lib/main_fitflow.dart",
            Flavor = "fitflow",
            AppName = "FitFlow",
            VercelProject = "fitflow",
            VercelProjectId = "prj_2x82NYXQ31mrbPjfkvp1PIrABLBM",
            VercelUrl = "https://fitflow-mu-ten.vercel.app",
            WebTitle = "FitFlow",
            WebIconRelativePath = "assets/images/logo-atualizada.png",
        },
        ["autoflow"] = new()
        {
            Key = "autoflow",
            Entrypoint = "lib/main_autoflow.dart",
            Flavor = "autoflow",
            AppName = "AutoFlow",
            // Sem projeto Vercel criado ainda — "deploy"/"deploy-only" não estão
            // no catálogo pra este módulo, então estes campos não são usados hoje.
            VercelProject = "autoflow",
            VercelProjectId = "",
            VercelUrl = null,
            WebTitle = "AutoFlow",
            WebIconRelativePath = "assets/logos/icon_admin.png",
        },
        ["alinhamento"] = new()
        {
            Key = "alinhamento",
            Entrypoint = "lib/main_alinhamento.dart",
            Flavor = "alinhamento",
            AppName = "Triforce",
            VercelProject = "triforce",
            VercelProjectId = "prj_mi2KJgfiAcuhmnWMVcqQAM9lb8vg",
            VercelUrl = "https://triforce.vercel.app",
            WebTitle = "Triforce",
            WebIconRelativePath = "assets/logos/icon_admin.png",
        },
        ["conectaplay"] = new()
        {
            Key = "conectaplay",
            ProjectSubdir = "conectaplay",
            Entrypoint = "lib/main.dart",
            Flavor = null,
            AppName = "ConectaPlay",
            VercelProject = "conectaplay",
            VercelProjectId = "",
            VercelUrl = null,
            WebTitle = "ConectaPlay",
            WebIconRelativePath = "web/icons/Icon-192.png",
        },
        ["imobgrowth"] = new()
        {
            Key = "imobgrowth",
            Entrypoint = "lib/main_imobgrowth.dart",
            Flavor = "imobgrowth",
            AppName = "ImobGrowth",
            // App publicado em imobgrowth.fgaos.com.br; o projeto Vercel ainda não está mapeado aqui
            // (deploy/deploy-only não estão no catálogo deste módulo).
            VercelProject = "imobgrowth",
            VercelProjectId = "",
            VercelUrl = null,
            WebTitle = "ImobGrowth",
            WebIconRelativePath = "assets/logos/icon_admin.png",
        },
        ["bioflow"] = new()
        {
            Key = "bioflow",
            Entrypoint = "lib/main_bioflow.dart",
            Flavor = "bioflow",
            AppName = "BioFlow",
            VercelProject = "bioflow",
            VercelProjectId = "",
            VercelUrl = null,
            WebTitle = "BioFlow · BioSites & NFC",
            WebIconRelativePath = "assets/logos/icon_admin.png",
        },
    };

    /// <summary>Ordem do "deploy tudo" — igual DEPLOY_ALL_FLUTTER_MODULES em config.sh:99.</summary>
    public static readonly string[] DeployAllOrder = ["admin", "fitflow", "barber", "tracker", "grillflow", "alinhamento"];
}
