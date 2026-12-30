using GrillFlow.Core.Models;

namespace GrillFlow.Core.Services;

/// <summary>Travas de abertura e fechamento do caixa (sem UI nem rede).</summary>
public static class CaixaRules
{
    /// <summary>Mensagem que impede abrir outro caixa; null se pode abrir.</summary>
    public static string? OpenBlocker(CaixaSession? current) =>
        current is { IsOpen: true }
            ? "Já existe um caixa aberto. Feche o caixa atual antes de abrir outro."
            : null;

    /// <summary>Mensagem que impede o fechamento por mesa em consumo/pagamento ou comanda aberta; null se pode fechar.</summary>
    public static string? CloseBlocker(IEnumerable<GrillTable> tables, IEnumerable<Comanda> comandas)
    {
        var mesas = tables
            .Where(t => t.StatusKey is not "livre" and not "agrupada")
            .Select(t => t.TableNumber)
            .Order()
            .ToList();
        if (mesas.Count > 0)
        {
            var label = mesas.Count == 1 ? "a mesa" : "as mesas";
            return $"Não dá para fechar o caixa: {label} {string.Join(", ", mesas)} ainda em aberto. Finalize ou cancele antes.";
        }

        var abertas = comandas
            .Where(c => string.Equals(c.Status, "aberta", StringComparison.OrdinalIgnoreCase))
            .Select(c => c.ComandaNumber)
            .Order()
            .ToList();
        if (abertas.Count > 0)
            return $"Não dá para fechar o caixa: comanda(s) {string.Join(", ", abertas)} em aberto. Finalize antes.";

        return null;
    }
}
