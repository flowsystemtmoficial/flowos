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

    /// <summary>Recursos que essa ação disputa (normalmente "frontend" — só um build Flutter por vez).</summary>
    public required string[] Resources { get; init; }

    public required ActionDef[] Actions { get; init; }
}
