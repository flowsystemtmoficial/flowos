using System.Globalization;
using System.Text.Json.Serialization;

namespace GrillFlow.Core.Models;

/// <summary>Área de entrega (bairro/região) com taxa, pedido mínimo e tempo estimado.</summary>
public sealed class DeliveryArea
{
    private static readonly CultureInfo PtBr = new("pt-BR");

    [JsonPropertyName("_id")]
    public string Id { get; set; } = "";

    [JsonPropertyName("id")]
    public string? IdAlias
    {
        get => null;
        set
        {
            if (!string.IsNullOrWhiteSpace(value) && string.IsNullOrWhiteSpace(Id)) Id = value;
        }
    }

    [JsonPropertyName("name")]
    public string Name { get; set; } = "";

    [JsonPropertyName("fee")]
    [JsonConverter(typeof(GrillFlow.Core.Json.FlexibleDecimalConverter))]
    public decimal Fee { get; set; }

    [JsonPropertyName("minOrder")]
    [JsonConverter(typeof(GrillFlow.Core.Json.FlexibleDecimalConverter))]
    public decimal MinOrder { get; set; }

    [JsonPropertyName("etaMinutes")]
    [JsonConverter(typeof(GrillFlow.Core.Json.FlexibleNullableDecimalConverter))]
    public decimal? EtaMinutes { get; set; }

    [JsonPropertyName("active")]
    public bool Active { get; set; } = true;

    [JsonIgnore]
    public string FeeText => Fee.ToString("C2", PtBr);

    [JsonIgnore]
    public string MinOrderText => MinOrder > 0 ? $"Mínimo {MinOrder.ToString("C2", PtBr)}" : "Sem mínimo";

    [JsonIgnore]
    public string EtaText => EtaMinutes is > 0 ? $"{(int)EtaMinutes} min" : "—";

    /// <summary>Linha de resumo para listas: "R$ 5,00 · Mínimo R$ 20,00 · 40 min".</summary>
    [JsonIgnore]
    public string Summary => string.Join("  ·  ", new[] { FeeText, MinOrderText, EtaText }.Where(s => s != "—"));

    /// <summary>Texto do combo de área no pedido: "Centro — R$ 5,00".</summary>
    [JsonIgnore]
    public string PickerLabel => $"{Name} — {FeeText}";
}

public static class DeliveryAreaRules
{
    /// <summary>Acha a área cujo nome bate com o bairro (sem diferenciar maiúsculas nem acentos).</summary>
    public static DeliveryArea? FindByNeighborhood(IEnumerable<DeliveryArea> areas, string? neighborhood)
    {
        if (string.IsNullOrWhiteSpace(neighborhood)) return null;
        var wanted = TextSearch.Fold(neighborhood.Trim());
        return areas.FirstOrDefault(a => a.Active &&
            string.Equals(TextSearch.Fold(a.Name.Trim()), wanted, StringComparison.OrdinalIgnoreCase));
    }

    /// <summary>Mensagem se o subtotal não atinge o pedido mínimo da área; null se estiver ok.</summary>
    public static string? MinOrderError(DeliveryArea? area, decimal subtotal)
    {
        if (area is null || area.MinOrder <= 0 || subtotal >= area.MinOrder) return null;
        return $"Pedido mínimo para {area.Name}: {area.MinOrder.ToString("C2", new CultureInfo("pt-BR"))}.";
    }
}
