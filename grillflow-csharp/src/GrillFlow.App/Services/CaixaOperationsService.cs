using GrillFlow.App.ViewModels;
using GrillFlow.Core.Json;
using GrillFlow.Core.Services;
using GrillFlow.Offline;

namespace GrillFlow.App.Services;

/// <summary>
/// Retirada, reforço e fechamento do caixa, compartilhados entre o header e a tela Caixa.
/// Cada método devolve a mensagem de erro/aviso a exibir (null = tudo certo ou cancelado).
/// </summary>
public sealed class CaixaOperationsService
{
    private readonly AuthService _auth;
    private readonly GrillApiService _api;
    private readonly SyncEngineAdapter _sync;
    private readonly IDialogService _dialogs;
    private readonly PrintService _print;
    private readonly CaixaStateService _state;

    public CaixaOperationsService(
        AuthService auth, GrillApiService api, SyncEngineAdapter sync,
        IDialogService dialogs, PrintService print, CaixaStateService state)
    {
        _auth = auth;
        _api = api;
        _sync = sync;
        _dialogs = dialogs;
        _print = print;
        _state = state;
    }

    public bool CanOperate()
    {
        var role = _auth.Session.User?.Role ?? _auth.Session.Context?.User?.Role;
        if (GrillAccess.CanAccessModule(_auth.Session, "Caixa")) return true;
        _dialogs.Info("Seu perfil não tem permissão para mexer no caixa.");
        return false;
    }

    public Task<string?> RetiradaAsync() => MovementAsync(CaixaMovementKind.Retirada);

    public Task<string?> ReforcoAsync() => MovementAsync(CaixaMovementKind.Reforco);

    private async Task<string?> MovementAsync(CaixaMovementKind kind)
    {
        var caixa = _state.Current;
        if (caixa is not { IsOpen: true }) return "Não há caixa aberto.";

        var input = _dialogs.EditCaixaMovement(kind, GetOperatorName(), caixa.CurrentBalance);
        if (input == null) return null;

        try
        {
            var path = kind == CaixaMovementKind.Retirada ? "grill:caixa:sangria" : "grill:caixa:suprimento";
            var result = await _sync.MutateAsync(
                path,
                new { amount = input.Amount, description = input.Description },
                ct => kind == CaixaMovementKind.Retirada
                    ? _api.SangriaAsync(input.Amount, input.Description, ct)
                    : _api.SuprimentoAsync(input.Amount, input.Description, ct));

            await _state.RefreshAsync();
            return result.QueuedOffline ? result.Message : null;
        }
        catch (Exception ex)
        {
            return ApiErrorParser.ToUserMessage(ex.Message);
        }
    }

    /// <summary>Transferência para outra frente aberta. Só online: mexe em dois caixas de uma vez.</summary>
    public async Task<string?> TransferAsync()
    {
        var caixa = _state.Current;
        if (caixa is not { IsOpen: true }) return "Não há caixa aberto.";

        await _state.RefreshAsync(); // destinos atualizados antes de escolher
        var targets = _state.TransferTargets
            .Select(c => new CaixaTransferTarget(c.Id, TargetLabel(c)))
            .ToList();
        if (targets.Count == 0) return "Não há outra frente de caixa aberta para receber a transferência.";

        var input = _dialogs.EditCaixaMovement(CaixaMovementKind.Transferencia, GetOperatorName(), _state.Current?.CurrentBalance ?? 0m, targets);
        if (input?.ToCaixaId == null) return null;

        try
        {
            await _api.TransferCaixaAsync(input.ToCaixaId, input.Amount, input.Description);
            await _state.RefreshAsync();
            return null;
        }
        catch (Exception ex) when (NetworkErrors.IsTransient(ex))
        {
            return "Sem conexão: a transferência entre frentes só funciona online.";
        }
        catch (Exception ex)
        {
            return ApiErrorParser.ToUserMessage(ex.Message);
        }
    }

    private static string TargetLabel(GrillFlow.Core.Models.CaixaSession c)
    {
        var who = string.IsNullOrWhiteSpace(c.OpenedBy) ? "Frente sem operador" : c.OpenedBy!;
        var opened = c.OpenedAt is { } ms
            ? $" · aberta às {DateTimeOffset.FromUnixTimeMilliseconds(ms).ToLocalTime():HH:mm}"
            : "";
        return who + opened;
    }

    /// <summary>Confere por forma de pagamento e fecha o caixa. Devolve erro/aviso ou null.</summary>
    public async Task<string?> CloseAsync()
    {
        // Envia a fila e atualiza mesas, comandas e o próprio caixa antes de conferir.
        try
        {
            await _sync.SyncAsync();
            await _state.RefreshAsync();
        }
        catch (Exception ex)
        {
            return ApiErrorParser.ToUserMessage(ex.Message);
        }

        var caixa = _state.Current;
        if (caixa is not { IsOpen: true }) return "Não há caixa aberto para fechar.";
        if (string.IsNullOrWhiteSpace(caixa.Id))
            return "Caixa sem identificador. Atualize a tela e tente de novo.";

        var blocker = await FindOpenWorkBlockerAsync();
        if (blocker != null)
        {
            _dialogs.Info(blocker, "Caixa");
            return null;
        }

        var preview = await LoadPreviewAsync(caixa);
        var closing = _dialogs.EditCaixaClosing(GetOperatorName(), preview);
        if (closing == null) return null;

        var caixaId = caixa.Id;
        var opening = caixa.OpeningBalance;
        var balance = caixa.CurrentBalance;

        try
        {
            var result = await _sync.MutateAsync(
                "grill:fecharCaixa",
                new { id = caixaId, counted = closing.Counted, notes = closing.Notes },
                ct => _api.FecharCaixaAsync(caixaId, closing.Counted, closing.Notes, ct));

            var receipt = BuildReceipt(opening, caixa.OpeningDifference, balance, closing, result.QueuedOffline);
            try
            {
                // Atualiza a tela antes: a prévia fica aberta até o operador decidir.
                await _state.RefreshAsync();
            }
            finally
            {
                _print.PrintReceipt("Fechamento de Caixa", receipt, preview: true);
            }
            return result.QueuedOffline ? result.Message : null;
        }
        catch (Exception ex)
        {
            return ApiErrorParser.ToUserMessage(ex.Message);
        }
    }

    private async Task<CaixaClosingPreview> LoadPreviewAsync(GrillFlow.Core.Models.CaixaSession caixa)
    {
        try
        {
            var preview = await _api.GetCaixaClosingPreviewAsync();
            if (preview != null) return preview;
        }
        catch (Exception ex) when (NetworkErrors.IsTransient(ex))
        {
            // offline: só a conferência em dinheiro, com o saldo do último sync
        }

        return CaixaClosingDraft.OfflinePreview(caixa.Id, caixa.CurrentBalance, caixa.OpeningBalance, caixa.OpenedAt, caixa.OpenedBy);
    }

    /// <summary>Mesa em consumo ou comanda aberta bloqueia o fechamento, também sem internet.</summary>
    private async Task<string?> FindOpenWorkBlockerAsync()
    {
        try
        {
            var tables = await _sync.GetTablesAsync();
            // Com fila pendente a lista de comandas em cache pode estar velha: o servidor confere no sync.
            var comandas = _sync.PendingCount == 0 ? _sync.GetCachedComandas() : [];
            return CaixaRules.CloseBlocker(tables, comandas);
        }
        catch
        {
            // sem lista de mesas: deixa o servidor validar
            return null;
        }
    }

    private static string[] BuildReceipt(
        decimal opening, decimal? openingDifference, decimal balance, CaixaClosingResult closing, bool offline)
    {
        var lines = new List<string>
        {
            $"Saldo abertura: {CaixaClosingDraft.Money(opening)}",
            $"Saldo atual: {CaixaClosingDraft.Money(balance)}",
        };
        if (openingDifference is { } difference && difference != 0)
            lines.Insert(1, $"Diferença na abertura: {CaixaClosingDraft.Money(difference)}");
        foreach (var c in closing.Counted)
            lines.Add($"Contado {c.Method}: {CaixaClosingDraft.Money(c.Amount)}");
        if (closing.CashDifference != 0)
            lines.Add($"Diferença em dinheiro: {CaixaClosingDraft.Money(closing.CashDifference)}");
        if (!string.IsNullOrWhiteSpace(closing.Notes)) lines.Add($"Obs.: {closing.Notes}");
        lines.Add($"Em {DateTime.Now:g}");
        if (offline) lines.Add("(offline — sync pendente)");
        return lines.ToArray();
    }

    private string? GetOperatorName() =>
        GrillAccess.FormatDisplayName(
            _auth.Session.Context?.User?.Username ?? _auth.Session.User?.Email,
            _auth.Session.User?.Email ?? _auth.Session.Context?.User?.Email);
}
