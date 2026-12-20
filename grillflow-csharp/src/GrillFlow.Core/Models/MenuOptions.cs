using System.Text.Json.Serialization;

namespace GrillFlow.Core.Models;

/// <summary>Uma opção dentro de um grupo (ex.: "700ml" ou "Granola").</summary>
public sealed class OptionChoice
{
    [JsonPropertyName("nome")]
    public string Nome { get; set; } = "";

    /// <summary>Variação: preço que substitui o do item (0 = mantém). Adicional: valor somado (0 = grátis).</summary>
    [JsonPropertyName("preco")]
    [JsonConverter(typeof(GrillFlow.Core.Json.FlexibleDecimalConverter))]
    public decimal Preco { get; set; }

    /// <summary>Opção desligada some do PDV sem apagar o cadastro.</summary>
    [JsonPropertyName("ativo")]
    public bool Ativo { get; set; } = true;
}

/// <summary>Grupo de opções global (tela Opções / Variações): vale para todos os produtos em <see cref="ProdutoIds"/>.</summary>
public sealed class OptionGroupDef
{
    [JsonPropertyName("id")]
    public string Id { get; set; } = "";

    [JsonPropertyName("nome")]
    public string Nome { get; set; } = "";

    [JsonPropertyName("tipo")]
    public string Tipo { get; set; } = OptionGroup.AddonType;

    [JsonPropertyName("obrigatorio")]
    public bool Obrigatorio { get; set; }

    [JsonPropertyName("min")]
    [JsonConverter(typeof(GrillFlow.Core.Json.FlexibleIntConverter))]
    public int Min { get; set; }

    [JsonPropertyName("max")]
    [JsonConverter(typeof(GrillFlow.Core.Json.FlexibleIntConverter))]
    public int Max { get; set; }

    [JsonPropertyName("ativo")]
    public bool Ativo { get; set; } = true;

    [JsonPropertyName("opcoes")]
    public List<OptionChoice> Opcoes { get; set; } = [];

    [JsonPropertyName("produtoIds")]
    public List<string> ProdutoIds { get; set; } = [];

    [JsonIgnore]
    public bool IsVariation => string.Equals(Tipo, OptionGroup.VariationType, StringComparison.OrdinalIgnoreCase);
}

/// <summary>Grupo de opções do item: variações (escolha única) ou adicionais (até <see cref="Max"/>).</summary>
public sealed class OptionGroup
{
    public const string VariationType = "variacao";
    public const string AddonType = "adicional";

    [JsonPropertyName("nome")]
    public string Nome { get; set; } = "";

    [JsonPropertyName("tipo")]
    public string Tipo { get; set; } = AddonType;

    [JsonPropertyName("obrigatorio")]
    public bool Obrigatorio { get; set; }

    [JsonPropertyName("min")]
    [JsonConverter(typeof(GrillFlow.Core.Json.FlexibleIntConverter))]
    public int Min { get; set; }

    [JsonPropertyName("max")]
    [JsonConverter(typeof(GrillFlow.Core.Json.FlexibleIntConverter))]
    public int Max { get; set; }

    [JsonPropertyName("opcoes")]
    public List<OptionChoice> Opcoes { get; set; } = [];

    [JsonIgnore]
    public bool IsVariation => string.Equals(Tipo, VariationType, StringComparison.OrdinalIgnoreCase);

    /// <summary>Máximo efetivo: variação é sempre 1; sem máximo informado vale o total de opções.</summary>
    [JsonIgnore]
    public int EffectiveMax => IsVariation ? 1 : Max > 0 ? Math.Min(Max, Opcoes.Count) : Opcoes.Count;

    /// <summary>Mínimo efetivo: só obriga quando o grupo é obrigatório.</summary>
    [JsonIgnore]
    public int EffectiveMin => Obrigatorio ? Math.Clamp(Math.Max(1, Min), 1, Math.Max(1, EffectiveMax)) : 0;
}

/// <summary>Opção escolhida na linha do pedido (cópia com nome e preço, para não mudar se o cardápio mudar).</summary>
public sealed class ChosenOption
{
    [JsonPropertyName("grupo")]
    public string Grupo { get; set; } = "";

    [JsonPropertyName("nome")]
    public string Nome { get; set; } = "";

    [JsonPropertyName("preco")]
    [JsonConverter(typeof(GrillFlow.Core.Json.FlexibleDecimalConverter))]
    public decimal Preco { get; set; }

    [JsonPropertyName("tipo")]
    public string Tipo { get; set; } = OptionGroup.AddonType;

    [JsonIgnore]
    public bool IsVariation => string.Equals(Tipo, OptionGroup.VariationType, StringComparison.OrdinalIgnoreCase);
}

/// <summary>Regras puras de preço, validação e texto das opções (testadas sem UI).</summary>
public static class MenuOptionRules
{
    /// <summary>Variação com preço &gt; 0 substitui o preço-base; adicionais somam.</summary>
    public static decimal UnitPrice(decimal basePrice, IEnumerable<ChosenOption>? chosen)
    {
        if (chosen == null) return basePrice;
        var list = chosen.ToList();
        var price = basePrice;
        var replacement = list.LastOrDefault(o => o.IsVariation && o.Preco > 0);
        if (replacement != null) price = replacement.Preco;
        return price + list.Where(o => !o.IsVariation).Sum(o => o.Preco);
    }

    /// <summary>Texto curto para lista, cozinha e histórico: "700ml, Morango, Banana".</summary>
    public static string Summary(IEnumerable<ChosenOption>? chosen) =>
        chosen == null ? "" : string.Join(", ", chosen.Select(o => o.Nome));

    /// <summary>Linha única para a cozinha: opções escolhidas e, depois, a observação ("700ml, Morango | sem leite").</summary>
    public static string? KitchenNote(IEnumerable<ChosenOption>? chosen, string? note)
    {
        var parts = new[] { Summary(chosen), note?.Trim() ?? "" }.Where(p => p.Length > 0).ToList();
        return parts.Count == 0 ? null : string.Join(" | ", parts);
    }

    /// <summary>Chave estável da combinação, para agrupar linhas iguais (ordem das opções não importa).</summary>
    public static string Key(IEnumerable<ChosenOption>? chosen) =>
        chosen == null
            ? ""
            : string.Join("|", chosen
                .Select(o => $"{o.Grupo}:{o.Nome}")
                .OrderBy(x => x, StringComparer.Ordinal));

    /// <summary>Primeiro problema da seleção (por grupo), ou null se está tudo certo.</summary>
    public static string? Validate(IEnumerable<OptionGroup> groups, IReadOnlyDictionary<string, int> countsByGroup)
    {
        foreach (var g in groups)
        {
            countsByGroup.TryGetValue(g.Nome, out var count);
            if (count < g.EffectiveMin)
                return g.IsVariation ? $"Escolha uma opção em \"{g.Nome}\"." : $"Escolha pelo menos {g.EffectiveMin} em \"{g.Nome}\".";
            if (count > g.EffectiveMax)
                return $"\"{g.Nome}\": máximo de {g.EffectiveMax} opções.";
        }

        return null;
    }
}
