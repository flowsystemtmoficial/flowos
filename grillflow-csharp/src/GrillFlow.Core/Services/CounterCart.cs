using GrillFlow.Core.Models;

namespace GrillFlow.Core.Services;

/// <summary>Uma linha do carrinho da venda balcão.</summary>
public sealed record CounterCartLine(string MenuItemId, string Nome, decimal Preco, int Quantity)
{
    public decimal Total => Preco * Quantity;
}

/// <summary>Regras do carrinho e do recebimento no balcão (sem UI).</summary>
public static class CounterCart
{
    public const int MaxQuantity = 99;

    /// <summary>Linhas depois de somar (ou tirar) unidades de um produto; chegando a zero, a linha sai.</summary>
    public static List<CounterCartLine> Change(IEnumerable<CounterCartLine> lines, string menuItemId, int delta)
    {
        var result = new List<CounterCartLine>();
        foreach (var line in lines)
        {
            if (line.MenuItemId != menuItemId)
            {
                result.Add(line);
                continue;
            }
            var quantity = Math.Min(MaxQuantity, line.Quantity + delta);
            if (quantity > 0) result.Add(line with { Quantity = quantity });
        }
        return result;
    }

    public static List<CounterCartLine> Add(IReadOnlyCollection<CounterCartLine> lines, MenuItem item) =>
        lines.Any(l => l.MenuItemId == item.Id)
            ? Change(lines, item.Id, 1)
            : [.. lines, new CounterCartLine(item.Id, item.Nome, item.Preco, 1)];

    /// <summary>
    /// Troco para o valor digitado. Campo vazio = valor exato.
    /// Devolve a mensagem que impede receber; null se pode.
    /// </summary>
    public static string? Tender(decimal total, string? rawReceived, out decimal change)
    {
        change = 0;
        if (string.IsNullOrWhiteSpace(rawReceived)) return null;
        if (!CaixaOpeningDraft.TryParseBalance(rawReceived, out var received))
            return "Valor recebido inválido. Use, por exemplo, 50,00.";
        if (received < total) return $"Faltam {CaixaClosingDraft.Money(total - received)}";
        change = received - total;
        return null;
    }
}
