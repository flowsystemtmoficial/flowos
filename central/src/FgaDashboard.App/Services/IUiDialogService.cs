using FgaDashboard.App.Models;

namespace FgaDashboard.App.Services;

/// <summary>Diálogos nativos que substituem os modais HTML de dashboard/public/index.html.</summary>
public interface IUiDialogService
{
    /// <summary>Escolhe o cliente white-label. null = cancelado; "" = app padrão (só ImobGrowth).</summary>
    string? AskFitflowClient(string product = "fitflow");
    /// <summary>Modal de opções antes de rodar uma ação (escolher device) — index.html:442-495. Retorna null se cancelado.</summary>
    string? AskDevice(string moduleLabel, ActionDef action, string? presetSlug = null, string? moduleKey = null);

    /// <summary>Último dispositivo escolhido para a ação (null se nunca escolheu).</summary>
    string? GetPreferredDevice(string moduleKey, string actionKey);

    /// <summary>Cliente padrão ao rodar o produto (configurações); null = perguntar.</summary>
    string? GetDefaultClient(string moduleKey);

    /// <summary>Se a janela de console abre sozinha ao iniciar uma ação.</summary>
    bool AutoOpenConsole { get; }

    /// <summary>Confirmação simples (ações "danger") — equivalente ao confirm() do JS.</summary>
    bool Confirm(string message);

    /// <summary>Pede um texto curto (ex.: versão). null = cancelado.</summary>
    string? AskText(string title, string prompt, string defaultValue = "");

    void Alert(string message);

    /// <summary>Abre (ou foca, se já aberto) a janela de console ao vivo de um job — index.html:345-408.</summary>
    void ShowConsole(string jobId);
}
