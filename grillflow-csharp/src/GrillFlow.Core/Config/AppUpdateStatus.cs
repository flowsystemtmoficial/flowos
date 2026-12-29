namespace GrillFlow.Core.Config;

public enum AppUpdateState
{
    /// <summary>Sem atualização automática neste PC (desligada, ou rodando fora do instalador).</summary>
    Unavailable,
    /// <summary>Instalado e ainda sem nenhuma verificação nesta sessão.</summary>
    Idle,
    Checking,
    Downloading,
    /// <summary>Versão nova já baixada; vale quando o app fechar.</summary>
    Ready,
    UpToDate,
    Error,
}

/// <summary>Situação da atualização do PDV, mostrada em Configurações.</summary>
public sealed record AppUpdateStatus(
    AppUpdateState State,
    string CurrentVersion,
    string? NewVersion = null,
    DateTimeOffset? LastCheckedAt = null,
    string? Detail = null)
{
    public bool IsBusy => State is AppUpdateState.Checking or AppUpdateState.Downloading;

    /// <summary>Frase curta para o operador.</summary>
    public string Headline => State switch
    {
        AppUpdateState.Unavailable => Detail ?? "Atualização automática indisponível neste PC.",
        AppUpdateState.Idle => Detail ?? "Aguardando a primeira verificação.",
        AppUpdateState.Checking => "Verificando atualizações…",
        AppUpdateState.Downloading => $"Baixando a versão {NewVersion ?? "nova"}…",
        AppUpdateState.Ready => $"Versão {NewVersion ?? "nova"} baixada. Passa a valer quando você fechar o PDV.",
        AppUpdateState.UpToDate => "Você está na versão mais recente.",
        _ => "Não foi possível verificar agora. Tentamos de novo automaticamente.",
    };

    public string LastCheckText => LastCheckedAt is { } t
        ? t.ToLocalTime().ToString("dd/MM/yyyy HH:mm")
        : "ainda não verificado";
}
