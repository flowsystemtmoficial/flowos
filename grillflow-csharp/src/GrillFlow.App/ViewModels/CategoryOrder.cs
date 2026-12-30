using GrillFlow.Core.Models;

namespace GrillFlow.App.ViewModels;

/// <summary>Ordem das categorias nas telas de venda: Espetinhos primeiro, depois a ordem do cadastro.</summary>
internal static class CategoryOrder
{
    public const string First = "Espetinhos";

    /// <param name="registered">Categorias na ordem em que a API devolve (a do cadastro). Vazia = alfabética.</param>
    public static List<string> Sort(IEnumerable<string> names, IReadOnlyList<MenuCategory> registered)
    {
        // A API não manda o campo "ordem": vale a posição na lista.
        var order = new Dictionary<string, int>(StringComparer.OrdinalIgnoreCase);
        for (var i = 0; i < registered.Count; i++)
            order.TryAdd(registered[i].Nome.Trim(), i);

        return names
            .OrderBy(n => n.Equals(First, StringComparison.OrdinalIgnoreCase) ? 0
                : n.StartsWith("Espetinho", StringComparison.OrdinalIgnoreCase) ? 1 : 2)
            .ThenBy(n => order.TryGetValue(n.Trim(), out var position) ? position : int.MaxValue)
            .ThenBy(n => n, StringComparer.CurrentCultureIgnoreCase)
            .ToList();
    }
}
