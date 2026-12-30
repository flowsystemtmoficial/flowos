using System.Globalization;
using GrillFlow.Core.Models;

namespace GrillFlow.Core.Services;

/// <summary>Comanda de entrega para impressora térmica: 42 colunas, monoespaçado.</summary>
public static class DeliveryTicketFormatter
{
    private const int Width = 42;
    private static readonly CultureInfo Pt = CultureInfo.GetCultureInfo("pt-BR");

    public static IReadOnlyList<string> BuildLines(DeliveryOrder order, string? driverName, DateTime now)
    {
        var lines = new List<string>
        {
            Center("COMANDA DE ENTREGA"),
            Center($"Pedido {order.DisplayNumber}"),
            new('=', Width),
            KeyValue("Data", now.ToString("dd/MM/yyyy HH:mm", Pt)),
        };

        if (!string.IsNullOrWhiteSpace(driverName))
            lines.Add(KeyValue("Entregador", driverName.Trim()));
        if (!string.IsNullOrWhiteSpace(order.SalesChannelName))
            lines.Add(KeyValue("Canal", order.SalesChannelName!.Trim()));

        lines.Add(new string('-', Width));
        lines.Add(KeyValue("Cliente", string.IsNullOrWhiteSpace(order.CustomerName) ? "Sem nome" : order.CustomerName));
        if (!string.IsNullOrWhiteSpace(order.CustomerPhone))
            lines.Add(KeyValue("Telefone", order.CustomerPhone!.Trim()));
        if (order.Kind == DeliveryKind.Delivery && !string.IsNullOrWhiteSpace(order.Address))
        {
            lines.Add("Endereco:");
            lines.AddRange(Wrap(order.Address!.Trim(), Width - 2).Select(l => "  " + l));
        }
        if (!string.IsNullOrWhiteSpace(order.DeliveryNotes))
        {
            lines.Add("Obs. entrega:");
            lines.AddRange(Wrap(order.DeliveryNotes!.Trim(), Width - 2).Select(l => "  " + l));
        }

        lines.Add(new string('-', Width));
        var items = order.ParsedItems();
        if (items.Count == 0)
        {
            lines.Add(Center("(sem itens)"));
        }
        else
        {
            foreach (var item in items)
            {
                lines.Add(Pad($"{item.EffectiveQty}x {item.Nome}", Money(item.LineTotal)));
                // Opções escolhidas (tamanho, ponto da carne) e observação digitada.
                if (MenuOptionRules.KitchenNote(item.Opcoes, item.Observacao) is { } note)
                    lines.AddRange(Wrap(note, Width - 8).Select((l, i) => (i == 0 ? "   obs: " : "        ") + l));
            }
        }

        lines.Add(new string('-', Width));
        if (order.Subtotal > 0) lines.Add(Pad("Subtotal", Money(order.Subtotal)));
        if (order.DeliveryFee > 0) lines.Add(Pad("Taxa de entrega", Money(order.DeliveryFee)));
        if (order.Surcharge > 0) lines.Add(Pad("Acrescimo", Money(order.Surcharge)));
        if (order.Discount > 0) lines.Add(Pad("Desconto", "-" + Money(order.Discount)));
        lines.Add(Pad("TOTAL", Money(order.EffectiveTotal)));
        if (!string.IsNullOrWhiteSpace(order.PaymentMethodName))
            lines.Add(KeyValue("Pagamento", order.PaymentMethodName!.Trim()));
        if (order.ChangeFor is > 0)
            lines.Add(KeyValue("Troco para", Money(order.ChangeFor.Value)));
        lines.Add(new string('=', Width));
        return lines;
    }

    private static string Money(decimal v) => v.ToString("C", Pt);

    private static string Center(string text) =>
        text.Length >= Width ? text : new string(' ', (Width - text.Length) / 2) + text;

    private static string KeyValue(string key, string value) => Pad(key + ":", value);

    /// <summary>Texto à esquerda e valor à direita; se não couber, o texto é cortado.</summary>
    private static string Pad(string left, string right)
    {
        var room = Width - right.Length - 1;
        if (left.Length > room) left = left[..Math.Max(0, room)];
        return left + new string(' ', Width - left.Length - right.Length) + right;
    }

    private static IEnumerable<string> Wrap(string text, int width)
    {
        var current = "";
        foreach (var word in text.Split(' ', StringSplitOptions.RemoveEmptyEntries))
        {
            var w = word;
            while (w.Length > width)
            {
                if (current.Length > 0) { yield return current; current = ""; }
                yield return w[..width];
                w = w[width..];
            }
            if (current.Length == 0) current = w;
            else if (current.Length + 1 + w.Length <= width) current += " " + w;
            else { yield return current; current = w; }
        }
        if (current.Length > 0) yield return current;
    }
}
