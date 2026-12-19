using System.Text.Json.Serialization;

namespace GrillFlow.Core.Models;

/// <summary>Linha de grill:reports:sales: vendas fechadas por dia e modalidade.</summary>
public sealed class SalesDayRow
{
    [JsonPropertyName("day")] public string Day { get; set; } = "";
    [JsonPropertyName("modality")] public string? Modality { get; set; }
    [JsonPropertyName("count")] public int Count { get; set; }
    [JsonPropertyName("total")] public decimal Total { get; set; }

    /// <summary>O servidor devolve a data como ISO (2026-12-19T00:00:00.000Z); só o dia interessa.</summary>
    [JsonIgnore]
    public DateTime? DayDate =>
        Day.Length >= 10 && DateTime.TryParseExact(Day[..10], "yyyy-MM-dd",
            System.Globalization.CultureInfo.InvariantCulture, System.Globalization.DateTimeStyles.None, out var d)
            ? d : null;

    [JsonIgnore]
    public string ModalityText => Modality?.ToLowerInvariant() switch
    {
        "mesa" => "Mesa",
        "comanda" => "Comanda",
        "balcao" => "Balcão",
        "delivery" => "Delivery",
        null or "" => "Outros",
        var m => char.ToUpperInvariant(m[0]) + m[1..],
    };
}

/// <summary>Linha de grill:reports:byProduct: quantidade e receita por item vendido.</summary>
public sealed class ProductSalesRow
{
    [JsonPropertyName("product_name")] public string ProductName { get; set; } = "";
    [JsonPropertyName("qty")] public int Qty { get; set; }
    [JsonPropertyName("revenue")] public decimal Revenue { get; set; }
}

/// <summary>Uma área de entrega em grill:reports:deliveryAreas.</summary>
public sealed class DeliveryAreaRow
{
    [JsonPropertyName("area")] public string Area { get; set; } = "";
    [JsonPropertyName("orders")] public int Orders { get; set; }
    [JsonPropertyName("subtotal")] public decimal Subtotal { get; set; }
    [JsonPropertyName("deliveryFees")] public decimal DeliveryFees { get; set; }
    [JsonPropertyName("total")] public decimal Total { get; set; }
    [JsonPropertyName("avgTicket")] public decimal AvgTicket { get; set; }
    [JsonPropertyName("percent")] public decimal Percent { get; set; }

    [JsonIgnore] public string TotalText => DriverSettlementRules.Money(Total);
    [JsonIgnore] public string PercentText => $"{Percent:0.##}%".Replace('.', ',');
}

public sealed class DeliveryAreasReport
{
    [JsonPropertyName("orders")] public int Orders { get; set; }
    [JsonPropertyName("total")] public decimal Total { get; set; }
    [JsonPropertyName("rows")] public List<DeliveryAreaRow> Rows { get; set; } = [];
}

/// <summary>Um cupom com o uso no período (grill:reports:coupons).</summary>
public sealed class CouponUsageRow
{
    [JsonPropertyName("code")] public string Code { get; set; } = "";
    [JsonPropertyName("type")] public string Type { get; set; } = "percent";
    [JsonPropertyName("value")] public decimal Value { get; set; }
    [JsonPropertyName("active")] public bool Active { get; set; }
    [JsonPropertyName("usedCount")] public int UsedCount { get; set; }
    [JsonPropertyName("maxUses")] public int? MaxUses { get; set; }
    [JsonPropertyName("validFrom")] public string? ValidFrom { get; set; }
    [JsonPropertyName("validUntil")] public string? ValidUntil { get; set; }
    [JsonPropertyName("periodUses")] public int PeriodUses { get; set; }
    [JsonPropertyName("periodDiscount")] public decimal PeriodDiscount { get; set; }

    /// <summary>Ativo, Inativo, Expirado, Agendado ou Esgotado (mesma regra do cadastro).</summary>
    [JsonIgnore]
    public string StatusText => CouponsReportRules.StatusOf(this, Coupon.Today());
}

/// <summary>Consumo teórico de um ingrediente (vendas x ficha técnica) em grill:reports:consumedItems.</summary>
public sealed class ConsumedItemRow
{
    [JsonPropertyName("name")] public string Name { get; set; } = "";
    [JsonPropertyName("unit")] public string Unit { get; set; } = "un";
    [JsonPropertyName("groupName")] public string? GroupName { get; set; }
    [JsonPropertyName("quantity")] public decimal Quantity { get; set; }
    [JsonPropertyName("unitCost")] public decimal UnitCost { get; set; }
    [JsonPropertyName("totalCost")] public decimal TotalCost { get; set; }
}

/// <summary>Uma loja da franquia (matriz ou unidade) em grill:franchise:units.</summary>
public sealed class FranchiseStore
{
    [JsonPropertyName("slug")] public string Slug { get; set; } = "";
    [JsonPropertyName("name")] public string Name { get; set; } = "";
    public override string ToString() => Name;
}

public sealed class FranchiseInfo
{
    [JsonPropertyName("isFranchisor")] public bool IsFranchisor { get; set; }
    [JsonPropertyName("units")] public List<FranchiseStore> Units { get; set; } = [];
}

public sealed class FranchiseUnitRow
{
    [JsonPropertyName("slug")] public string Slug { get; set; } = "";
    [JsonPropertyName("name")] public string Name { get; set; } = "";
    [JsonPropertyName("count")] public int Count { get; set; }
    [JsonPropertyName("total")] public decimal Total { get; set; }
    [JsonPropertyName("avgTicket")] public decimal AvgTicket { get; set; }
    [JsonPropertyName("sharePercent")] public decimal SharePercent { get; set; }
}

public sealed class FranchiseDayRow
{
    [JsonPropertyName("day")] public string Day { get; set; } = "";
    [JsonPropertyName("count")] public int Count { get; set; }
    [JsonPropertyName("total")] public decimal Total { get; set; }
}

public sealed class FranchiseRevenue
{
    [JsonPropertyName("total")] public decimal Total { get; set; }
    [JsonPropertyName("count")] public int Count { get; set; }
    [JsonPropertyName("avgTicket")] public decimal AvgTicket { get; set; }
    [JsonPropertyName("units")] public List<FranchiseUnitRow> Units { get; set; } = [];
    [JsonPropertyName("days")] public List<FranchiseDayRow> Days { get; set; } = [];
}

public sealed class FranchiseChannelRow
{
    [JsonPropertyName("channel")] public string Channel { get; set; } = "";
    [JsonPropertyName("isChannel")] public bool IsChannel { get; set; }
    [JsonPropertyName("count")] public int Count { get; set; }
    [JsonPropertyName("total")] public decimal Total { get; set; }
    [JsonPropertyName("avgTicket")] public decimal AvgTicket { get; set; }
    [JsonPropertyName("sharePercent")] public decimal SharePercent { get; set; }
}

public sealed class FranchiseChannels
{
    [JsonPropertyName("total")] public decimal Total { get; set; }
    [JsonPropertyName("count")] public int Count { get; set; }
    [JsonPropertyName("channels")] public List<FranchiseChannelRow> Channels { get; set; } = [];
}
