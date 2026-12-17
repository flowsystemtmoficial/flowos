namespace FgaDashboard.App.Models;

/// <summary>
/// Uma ação disponível dentro de um módulo (build, deploy, run, etc).
/// Espelha o objeto `action` de dashboard/server.js (função act()).
/// </summary>
public sealed class ActionDef
{
    public required string Key { get; init; }
    public required string Label { get; init; }

    /// <summary>Dispositivos aceitos por essa ação (ex.: web/mobile/windows), ou null se não pergunta.</summary>
    public string[]? DeviceOptions { get; init; }

    /// <summary>Pede confirmação extra antes de rodar (mexe em infra/produção real).</summary>
    public bool Danger { get; init; }

    /// <summary>1 = disponível agora; 2 = catálogo mostra mas fica desabilitado (white-label, fase 2).</summary>
    public int Phase { get; init; } = 1;

    public string PhaseNote => Phase == 2 ? "Fase 2 — ainda não portado (branding white-label)" : "";
}

public sealed class ModuleDef
{
    public required string Key { get; init; }
    public required string Label { get; init; }
    public required string Icon { get; init; }

    /// <summary>Texto curto exibido no cartão da home.</summary>
    public string Description { get; init; } = "";

    /// <summary>Logo do produto, relativa a <c>frontend/</c> (mesmos assets dos apps). null = usa só o emoji.</summary>
    public string? Logo { get; init; }

    /// <summary>Infra (divisão da home) à qual o produto pertence. Ex.: "Growth Restaurante" agrupa o app GrillFlow e o PDV.</summary>
    public string Infra { get; init; } = InfraGroups.Outros;

    /// <summary>Cor de destaque (hex) do cartão do produto.</summary>
    public string Accent { get; init; } = "#9DB7D3";

    /// <summary>Recursos que essa ação disputa (normalmente "frontend" — só um build Flutter por vez).</summary>
    public required string[] Resources { get; init; }

    public required ActionDef[] Actions { get; init; }
}

/// <summary>Divisões por infra da home (mesmas infras do Triforce › Infraestruturas de IA). A ordem define a ordem na tela.</summary>
public static class InfraGroups
{
    public const string GrowthRestaurante = "Growth Restaurante";
    public const string ImobGrowth = "ImobGrowth";
    public const string Outros = "Outros produtos";

    public static readonly string[] Order = [GrowthRestaurante, ImobGrowth, Outros];

    public static string Description(string infra) => infra switch
    {
        GrowthRestaurante => "App GrillFlow e PDV desktop para restaurantes",
        ImobGrowth => "Apps white-label para corretores e imobiliárias",
        _ => "Barbearias, GPS, academias, veículos e demais produtos",
    };

    public static string Accent(string infra) => infra switch
    {
        GrowthRestaurante => "#FF6B00",
        ImobGrowth => "#0EA5E9",
        _ => "#9DB7D3",
    };

    public static int IndexOf(string infra)
    {
        var i = Array.IndexOf(Order, infra);
        return i < 0 ? Order.Length : i;
    }
}
