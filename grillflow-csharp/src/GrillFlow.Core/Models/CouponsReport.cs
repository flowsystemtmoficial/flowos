using System.Globalization;

namespace GrillFlow.Core.Models;

/// <summary>Regras puras da tela "Cupons gerados" (sem WPF, testáveis).</summary>
public static class CouponsReportRules
{
    private static readonly CultureInfo PtBr = new("pt-BR");

    public const string PeriodOrder = "order";
    public const string PeriodValidity = "validity";

    public const string SalesAll = "all";
    public const string SalesValid = "valid";
    public const string SalesCancelled = "cancelled";

    public const string AllStatuses = "Todos";

    public static readonly IReadOnlyList<(string Value, string Label)> PeriodKinds =
    [
        (PeriodOrder, "Data do pedido"),
        (PeriodValidity, "Validade do cupom"),
    ];

    public static readonly IReadOnlyList<string> Statuses =
        [AllStatuses, "Ativo", "Inativo", "Expirado", "Agendado", "Esgotado"];

    public static readonly IReadOnlyList<(string Value, string Label)> SalesStatuses =
    [
        (SalesAll, "Todos"),
        (SalesValid, "Fechadas"),
        (SalesCancelled, "Canceladas"),
    ];

    public static string StatusOf(CouponUsageRow c, DateOnly today)
    {
        if (!c.Active) return "Inativo";
        var now = today.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture);
        if (c.ValidUntil is { Length: > 0 } until && string.CompareOrdinal(now, until) > 0) return "Expirado";
        if (c.ValidFrom is { Length: > 0 } from && string.CompareOrdinal(now, from) < 0) return "Agendado";
        if (c.MaxUses is { } max && c.UsedCount >= max) return "Esgotado";
        return "Ativo";
    }

    /// <summary>
    /// Filtra por situação do cupom e, em "Validade do cupom", pela data final de validade dentro de from..to
    /// (datas "aaaa-mm-dd"). Em "Data do pedido" o período já foi aplicado pelo servidor.
    /// </summary>
    public static List<CouponUsageRow> Filter(IEnumerable<CouponUsageRow> rows, string status, string periodKind,
        string from, string to)
    {
        var query = rows;
        if (!string.IsNullOrEmpty(status) && status != AllStatuses)
            query = query.Where(r => r.StatusText == status);
        if (periodKind == PeriodValidity)
            query = query.Where(r => r.ValidUntil is { Length: > 0 } u
                && string.CompareOrdinal(u, from) >= 0 && string.CompareOrdinal(u, to) <= 0);
        return query
            .OrderByDescending(r => r.PeriodUses)
            .ThenBy(r => r.Code, StringComparer.OrdinalIgnoreCase)
            .ToList();
    }

    public static int PageCount(int total, int pageSize) =>
        Math.Max(1, (int)Math.Ceiling(total / (double)Math.Max(1, pageSize)));

    public static List<T> Page<T>(IReadOnlyList<T> rows, int page, int pageSize)
    {
        var size = Math.Max(1, pageSize);
        var index = Math.Clamp(page, 1, PageCount(rows.Count, size));
        return rows.Skip((index - 1) * size).Take(size).ToList();
    }

    public static string TypeValueText(CouponUsageRow c) =>
        string.Equals(c.Type, Coupon.PercentType, StringComparison.OrdinalIgnoreCase)
            ? $"{c.Value.ToString("0.##", PtBr)}%"
            : c.Value.ToString("C2", PtBr);

    public static string UsesText(CouponUsageRow c) =>
        c.MaxUses is { } m ? $"{c.UsedCount}/{m}" : c.UsedCount.ToString(CultureInfo.InvariantCulture);

    public static string ValidityText(CouponUsageRow c)
    {
        var from = DriverSettlementRules.DayToBr(c.ValidFrom);
        var until = DriverSettlementRules.DayToBr(c.ValidUntil);
        if (from.Length == 0 && until.Length == 0) return "Sem validade";
        return $"{(from.Length > 0 ? from : "…")} a {(until.Length > 0 ? until : "…")}";
    }
}
