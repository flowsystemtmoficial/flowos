using System.Text.Json;
using System.Text.Json.Serialization;

namespace GrillFlow.Core.Models;

public sealed class GrillTable
{
    [JsonPropertyName("_id")]
    public string Id { get; set; } = "";

    [JsonPropertyName("tableNumber")]
    public int TableNumber { get; set; }

    [JsonPropertyName("status")]
    public string Status { get; set; } = "livre";

    /// <summary>API Postgres usa current_total → currentTotal.</summary>
    [JsonPropertyName("currentTotal")]
    public decimal CurrentTotal { get; set; }

    [JsonPropertyName("total")]
    public decimal TotalAlias { get; set; }

    [JsonIgnore]
    public decimal Total
    {
        get => CurrentTotal != 0 ? CurrentTotal : TotalAlias;
        set => CurrentTotal = value;
    }

    [JsonPropertyName("openedAt")]
    public long? OpenedAt { get; set; }

    [JsonPropertyName("updatedAt")]
    public long? UpdatedAt { get; set; }

    [JsonPropertyName("waiterName")]
    public string? WaiterName { get; set; }

    [JsonPropertyName("organizationSlug")]
    public string? OrganizationSlug { get; set; }

    /// <summary>Identificação da mesa (ex.: nome do grupo); vem de grill_tables.ident.</summary>
    [JsonPropertyName("ident")]
    public string? Ident { get; set; }

    /// <summary>Quantidade de pessoas na mesa.</summary>
    [JsonPropertyName("guestCount")]
    public int GuestCount { get; set; }

    /// <summary>Preenchido no cliente a partir dos pedidos ativos.</summary>
    [JsonIgnore]
    public int ItemCount { get; set; }

    /// <summary>Soma dos itens dos pedidos ativos, calculada no cliente (0 = sem pedidos carregados).</summary>
    [JsonIgnore]
    public decimal OrdersTotal { get; set; }

    /// <summary>Valor atual da mesa: soma dos pedidos ativos; senão o total vindo da API.</summary>
    [JsonIgnore]
    public decimal DisplayTotal => OrdersTotal > 0 ? OrdersTotal : Total;

    /// <summary>Só mostra valor em mesas em consumo/pagamento.</summary>
    [JsonIgnore]
    public bool ShowDisplayTotal => StatusKey is "ocupada" or "fechando" && DisplayTotal > 0;

    [JsonIgnore]
    public string DisplayTotalText =>
        DisplayTotal.ToString("C", System.Globalization.CultureInfo.GetCultureInfo("pt-BR"));

    public bool IsOccupied =>
        string.Equals(Status, "ocupada", StringComparison.OrdinalIgnoreCase) ||
        string.Equals(Status, "aberta", StringComparison.OrdinalIgnoreCase) ||
        string.Equals(Status, "fechando", StringComparison.OrdinalIgnoreCase) ||
        Total > 0;

    [JsonIgnore]
    public string StatusKey
    {
        get
        {
            var s = Status?.Trim().ToLowerInvariant() ?? "livre";
            if (s.StartsWith("agrupada")) return "agrupada";
            if (s is "ocupada" or "aberta") return "ocupada";
            if (s is "fechando") return "fechando";
            return "livre";
        }
    }

    [JsonIgnore]
    public string StatusLabel => StatusKey switch
    {
        "ocupada" => "Em consumo",
        "fechando" => "Em pagamento",
        "agrupada" => "Em consumo", // mesa fundida: não tem rótulo próprio
        _ => "Disponível",
    };

    /// <summary>Chave de exibição: só 3 estados visíveis (livre, ocupada, fechando); agrupada conta como ocupada.</summary>
    [JsonIgnore]
    public string DisplayStatusKey => StatusKey == "agrupada" ? "ocupada" : StatusKey;

    [JsonIgnore]
    public bool CanSelect => StatusKey != "agrupada";

    /// <summary>Linha do garçom no cartão da mesa em consumo/pagamento.</summary>
    [JsonIgnore]
    public string? WaiterLine =>
        StatusKey is "livre" or "agrupada" ? null
        : string.IsNullOrWhiteSpace(WaiterName) ? "Sem garçom" : $"Garçom: {WaiterName!.Trim()}";

    [JsonIgnore]
    public string? CardFooter
    {
        get
        {
            if (StatusKey is "livre" or "agrupada")
                return string.IsNullOrWhiteSpace(WaiterName) ? null : WaiterName;

            var parts = new List<string>();
            if (ItemCount > 0)
                parts.Add(ItemCount == 1 ? "1 item" : $"{ItemCount} itens");

            var since = OpenedAt ?? UpdatedAt;
            if (since is long ms && ms > 0)
            {
                // API envia Date.getTime() (ms); valores pequenos ≈ segundos
                var opened = ms > 10_000_000_000L
                    ? DateTimeOffset.FromUnixTimeMilliseconds(ms).LocalDateTime
                    : DateTimeOffset.FromUnixTimeSeconds(ms).LocalDateTime;
                var elapsed = DateTime.Now - opened;
                if (elapsed.TotalHours >= 1)
                    parts.Add($"{(int)elapsed.TotalHours}h{elapsed.Minutes:D2}");
                else if (elapsed.TotalMinutes >= 1)
                    parts.Add($"{(int)elapsed.TotalMinutes} min");
                else if (elapsed.TotalSeconds >= 0)
                    parts.Add("agora");
            }

            return parts.Count == 0 ? null : string.Join(" · ", parts);
        }
    }
}

public sealed class GrillOrder
{
    [JsonPropertyName("_id")]
    public string Id { get; set; } = "";

    [JsonPropertyName("tableId")]
    public string? TableId { get; set; }

    [JsonPropertyName("tableNumber")]
    public int? TableNumber { get; set; }

    [JsonPropertyName("status")]
    public string Status { get; set; } = "";

    [JsonPropertyName("total")]
    public decimal Total { get; set; }

    [JsonPropertyName("items")]
    public JsonElement Items { get; set; }

    [JsonPropertyName("createdAt")]
    public long? CreatedAt { get; set; }

    public IReadOnlyList<OrderLineItem> ParsedItems() => ParseItems(Items);

    /// <summary>Lê itens vindos como array, objeto indexado ou texto JSON (também usado pelo delivery).</summary>
    public static IReadOnlyList<OrderLineItem> ParseItems(JsonElement items)
    {
        try
        {
            var jsonOpts = GrillFlow.Core.Api.ConvexClient.CreateJsonOptions();
            var kind = items.ValueKind;
            if (kind == JsonValueKind.Undefined || kind == JsonValueKind.Null)
                return [];

            if (kind == JsonValueKind.String)
            {
                var raw = items.GetString();
                if (string.IsNullOrWhiteSpace(raw)) return [];
                using var doc = JsonDocument.Parse(raw);
                return ParseItemsElement(doc.RootElement, jsonOpts);
            }

            return ParseItemsElement(items, jsonOpts);
        }
        catch
        {
            // ignore malformed payloads
        }
        return [];
    }

    private static IReadOnlyList<OrderLineItem> ParseItemsElement(JsonElement el, JsonSerializerOptions jsonOpts)
    {
        if (el.ValueKind == JsonValueKind.Array)
        {
            // Item a item: um campo mal tipado não zera a comanda inteira.
            var list = new List<OrderLineItem>();
            foreach (var itemEl in el.EnumerateArray())
            {
                var item = TryDeserializeItem(itemEl, jsonOpts);
                if (item != null) list.Add(item);
            }
            return list;
        }

        // Alguns drivers devolvem objeto indexado {"0":{...},"1":{...}}
        if (el.ValueKind == JsonValueKind.Object)
        {
            var list = new List<OrderLineItem>();
            foreach (var prop in el.EnumerateObject())
            {
                if (prop.Value.ValueKind != JsonValueKind.Object) continue;
                var item = TryDeserializeItem(prop.Value, jsonOpts);
                if (item != null) list.Add(item);
            }
            return list;
        }

        return [];
    }

    private static OrderLineItem? TryDeserializeItem(JsonElement el, JsonSerializerOptions jsonOpts)
    {
        try
        {
            return el.Deserialize<OrderLineItem>(jsonOpts);
        }
        catch
        {
            return null;
        }
    }

    [JsonIgnore]
    public decimal ComputedTotal
    {
        get
        {
            var items = ParsedItems();
            if (items.Count > 0) return items.Sum(i => i.LineTotal);
            return Total;
        }
    }
}

public sealed class OrderLineItem
{
    [JsonPropertyName("lineId")]
    public string? LineId { get; set; }

    [JsonPropertyName("menuItemId")]
    public string? MenuItemId { get; set; }

    [JsonPropertyName("nome")]
    public string Nome { get; set; } = "";

    /// <summary>Alias legado / payloads em inglês.</summary>
    [JsonPropertyName("name")]
    public string? NameAlias
    {
        get => null;
        set
        {
            if (!string.IsNullOrWhiteSpace(value) && string.IsNullOrWhiteSpace(Nome))
                Nome = value;
        }
    }

    [JsonPropertyName("quantidade")]
    [JsonConverter(typeof(GrillFlow.Core.Json.FlexibleIntConverter))]
    public int Quantidade { get; set; }

    /// <summary>Legado Flutter / backend placeOrder.</summary>
    [JsonPropertyName("qtd")]
    [JsonConverter(typeof(GrillFlow.Core.Json.FlexibleNullableIntConverter))]
    public int? Qtd { get; set; }

    [JsonPropertyName("preco")]
    [JsonConverter(typeof(GrillFlow.Core.Json.FlexibleDecimalConverter))]
    public decimal Preco { get; set; }

    [JsonPropertyName("price")]
    [JsonConverter(typeof(GrillFlow.Core.Json.FlexibleNullableDecimalConverter))]
    public decimal? PriceAlias
    {
        get => null;
        set
        {
            if (value is decimal d && Preco == 0) Preco = d;
        }
    }

    [JsonPropertyName("observacao")]
    public string? Observacao { get; set; }

    /// <summary>Variações e adicionais escolhidos (snapshot gravado no pedido).</summary>
    [JsonPropertyName("opcoes")]
    public List<ChosenOption>? Opcoes { get; set; }

    [JsonIgnore]
    public int EffectiveQty
    {
        get
        {
            if (Quantidade > 0) return Quantidade;
            if (Qtd is > 0) return Qtd.Value;
            return 1;
        }
    }

    [JsonIgnore]
    public decimal LineTotal => EffectiveQty * Preco;
}

/// <summary>Linha flattenada para o painel de pedidos da mesa.</summary>
public sealed class MesaOrderLine
{
    public string? OrderId { get; init; }
    public string? LineId { get; init; }
    public string Nome { get; init; } = "";
    public int Quantidade { get; init; } = 1;
    public decimal UnitPrice { get; init; }
    public decimal LineTotal { get; init; }
    public string Status { get; init; } = "";
    public long SortKey { get; init; }
    public string? Note { get; init; }
    /// <summary>Só a observação digitada (<see cref="Note"/> junta as opções escolhidas).</summary>
    public string? Observacao { get; init; }

    public string Title => $"{Quantidade}× {Nome}";
    public string StatusLabel => string.IsNullOrWhiteSpace(Status) ? "" : Status;
    public bool CanRemove => !string.IsNullOrWhiteSpace(Nome);
    public bool HasNote => !string.IsNullOrWhiteSpace(Note);
    /// <summary>Só dá para editar a observação de itens com lineId (lançados pelo app novo).</summary>
    public bool CanEdit => !string.IsNullOrWhiteSpace(LineId);
}

public sealed class MenuItem
{
    [JsonPropertyName("_id")]
    public string Id { get; set; } = "";

    [JsonPropertyName("nome")]
    public string Nome { get; set; } = "";

    [JsonPropertyName("descricao")]
    public string? Descricao { get; set; }

    [JsonPropertyName("preco")]
    [JsonConverter(typeof(GrillFlow.Core.Json.FlexibleDecimalConverter))]
    public decimal Preco { get; set; }

    [JsonPropertyName("categoria")]
    public string Categoria { get; set; } = "Geral";

    [JsonPropertyName("ativo")]
    public bool Ativo { get; set; } = true;

    /// <summary>Já aparece em alguma venda (só na listagem de cadastro).</summary>
    [JsonPropertyName("vendido")]
    public bool Vendido { get; set; }

    /// <summary>API toConvex: image_url → imageUrl (Flutter usa o mesmo nome).</summary>
    [JsonPropertyName("imageUrl")]
    public string? ImagemUrl { get; set; }

    /// <summary>Fallback se o payload vier sem camelCase.</summary>
    [JsonPropertyName("image_url")]
    public string? ImagemUrlSnake
    {
        get => null;
        set
        {
            if (!string.IsNullOrWhiteSpace(value) && string.IsNullOrWhiteSpace(ImagemUrl))
                ImagemUrl = value;
        }
    }

    /// <summary>API toConvex: estoque_atual → estoqueAtual.</summary>
    [JsonPropertyName("estoqueAtual")]
    [JsonConverter(typeof(GrillFlow.Core.Json.FlexibleNullableDecimalConverter))]
    public decimal? Estoque { get; set; }

    /// <summary>Variações e adicionais do item (cadastro no cardápio). Vazio = só observação.</summary>
    [JsonPropertyName("optionGroups")]
    public List<OptionGroup> OptionGroups { get; set; } = [];

    [JsonIgnore]
    public bool HasOptions => OptionGroups.Count > 0;
}

public sealed class MenuCategory
{
    [JsonPropertyName("_id")]
    public string Id { get; set; } = "";

    [JsonPropertyName("nome")]
    public string Nome { get; set; } = "";

    [JsonPropertyName("ativo")]
    public bool Ativo { get; set; } = true;

    [JsonPropertyName("ordem")]
    public int Ordem { get; set; }

    /// <summary>Quantidade de produtos cadastrados na categoria (só na listagem de cadastro).</summary>
    [JsonPropertyName("produtos")]
    public int Produtos { get; set; }

    /// <summary>Posição (1..n) mostrada na tela de cadastro; preenchida pelo ViewModel.</summary>
    [JsonIgnore]
    public int Position { get; set; }

    /// <summary>Falso na primeira linha; preenchido pelo ViewModel.</summary>
    [JsonIgnore]
    public bool CanMoveUp { get; set; }

    /// <summary>Falso na última linha; preenchido pelo ViewModel.</summary>
    [JsonIgnore]
    public bool CanMoveDown { get; set; }
}
