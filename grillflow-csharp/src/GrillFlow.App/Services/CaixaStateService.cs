using System.Windows;
using GrillFlow.App.ViewModels;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;
using GrillFlow.Offline;

namespace GrillFlow.App.Services;

/// <summary>
/// Estado do caixa compartilhado entre o header e a tela Caixa (que é recriada a cada navegação).
/// </summary>
public sealed class CaixaStateService
{
    private static readonly System.Globalization.CultureInfo Pt = System.Globalization.CultureInfo.GetCultureInfo("pt-BR");

    private readonly GrillApiService _api;
    private readonly SyncEngineAdapter _sync;
    private readonly AuthService _auth;

    public CaixaStateService(GrillApiService api, SyncEngineAdapter sync, AuthService auth)
    {
        _auth = auth;
        _api = api;
        _sync = sync;
    }

    public CaixaSession? Current { get; private set; }

    /// <summary>False até o primeiro carregamento: evita avisar "caixa fechado" antes de saber.</summary>
    public bool IsLoaded { get; private set; }

    public bool IsOpen => Current?.IsOpen == true;

    public string BalanceText => (Current?.CurrentBalance ?? 0m).ToString("C", Pt);

    /// <summary>Frentes de caixa abertas da loja (só com rede); vazio offline.</summary>
    public IReadOnlyList<CaixaSession> OpenCaixas { get; private set; } = [];

    /// <summary>Destinos possíveis para transferência: outras frentes abertas.</summary>
    public IReadOnlyList<CaixaSession> TransferTargets =>
        OpenCaixas.Where(c => c.IsOpen && !c.IsMine && c.Id != Current?.Id).ToList();

    public bool CanTransfer => IsOpen && TransferTargets.Count > 0;

    public event Action? Changed;

    public void Publish(CaixaSession? session)
    {
        Current = session;
        IsLoaded = true;
        RaiseChanged();
    }

    public void Reset()
    {
        Current = null;
        OpenCaixas = [];
        IsLoaded = false;
        RaiseChanged();
    }

    public async Task RefreshAsync(CancellationToken ct = default)
    {
        try
        {
            var current = _sync.ResolveCaixa(await _api.GetCaixaAsync(ct));
            await LoadOpenCaixasAsync(ct);
            Publish(current);
        }
        catch (Exception ex) when (NetworkErrors.IsTransient(ex))
        {
            Publish(_sync.GetCachedCaixa());
        }
    }

    private async Task LoadOpenCaixasAsync(CancellationToken ct)
    {
        try
        {
            OpenCaixas = await _api.GetOpenCaixasAsync(ct);
        }
        catch (Exception ex) when (ex is not OperationCanceledException)
        {
            // servidor antigo (sem listOpen) ou offline: sem transferência, o resto segue
            OpenCaixas = [];
        }
    }

    /// <summary>Saldo final do último caixa fechado; null offline ou sem histórico.</summary>
    public async Task<decimal?> GetLastClosingBalanceAsync(CancellationToken ct = default)
    {
        try
        {
            return await _api.GetLastClosingBalanceAsync(ct);
        }
        catch (Exception ex) when (NetworkErrors.IsTransient(ex))
        {
            return null;
        }
    }

    /// <summary>Abre o caixa (ou enfileira offline) e devolve a mensagem a exibir, se houver.</summary>
    public async Task<string?> OpenAsync(decimal openingBalance, string? notes = null, CancellationToken ct = default)
    {
        notes = string.IsNullOrWhiteSpace(notes) ? null : notes.Trim();

        await RefreshAsync(ct);
        if (CaixaRules.OpenBlocker(Current) is { } blocker)
            throw new InvalidOperationException(blocker);

        var id = Guid.NewGuid().ToString("D");
        var openedAt = DateTimeOffset.UtcNow.ToUnixTimeMilliseconds();
        var openedBy = _auth.Session.User?.Email ?? _auth.Session.Context?.User?.Email;
        var result = await _sync.MutateAsync(
            "grill:abrirCaixa",
            new { id, openingBalance, initialBalance = openingBalance, openedAt, openedBy, notes },
            c => _api.AbrirCaixaAsync(openingBalance, id, openedAt, notes, c),
            ct);

        if (result.QueuedOffline)
        {
            Publish(_sync.GetCachedCaixa());
            return result.Message;
        }

        await RefreshAsync(ct);
        return null;
    }

    private void RaiseChanged()
    {
        var dispatcher = Application.Current?.Dispatcher;
        if (dispatcher != null && !dispatcher.CheckAccess())
        {
            dispatcher.Invoke(() => Changed?.Invoke());
            return;
        }

        Changed?.Invoke();
    }
}
