namespace GrillFlow.Core.Models;

public enum DeliveryKind
{
    Delivery,
    Balcao,
    Ficha,
}

/// <summary>Colunas do quadro de pedidos, da esquerda para a direita.</summary>
public enum DeliveryColumn
{
    Cozinha,
    AguardandoEntrega,
    SaidaParaEntrega,
    Entregue,
}

/// <summary>
/// Status e fluxo dos pedidos do quadro. Espelha servidor/src/grill/delivery_rules.js:
/// preparando → pronto → saiu → entregue, com cancelado a qualquer momento.
/// </summary>
public static class DeliveryStatus
{
    public const string Preparando = "preparando";
    public const string Pronto = "pronto";
    public const string Saiu = "saiu";
    public const string Entregue = "entregue";
    public const string Cancelado = "cancelado";

    public static string Normalize(string? status)
    {
        var s = status?.Trim().ToLowerInvariant() ?? "";
        return s switch
        {
            Preparando or Pronto or Saiu or Entregue or Cancelado => s,
            // Valores legados ("pendente", vazio…) são pedidos recém-criados.
            _ => Preparando,
        };
    }

    public static bool IsTerminal(string? status) => Normalize(status) is Entregue or Cancelado;

    public static DeliveryKind KindOf(string? orderType) =>
        orderType?.Trim().ToLowerInvariant() switch
        {
            "balcao" => DeliveryKind.Balcao,
            "ficha" => DeliveryKind.Ficha,
            _ => DeliveryKind.Delivery,
        };

    public static string KindKey(DeliveryKind kind) => kind switch
    {
        DeliveryKind.Balcao => "balcao",
        DeliveryKind.Ficha => "ficha",
        _ => "delivery",
    };

    /// <summary>Coluna do quadro; cancelado não tem coluna (aparece só na aba Cancelados).</summary>
    public static DeliveryColumn? ColumnOf(string? status) => Normalize(status) switch
    {
        Preparando => DeliveryColumn.Cozinha,
        Pronto => DeliveryColumn.AguardandoEntrega,
        Saiu => DeliveryColumn.SaidaParaEntrega,
        Entregue => DeliveryColumn.Entregue,
        _ => null,
    };

    /// <summary>Status que uma coluna representa (usado ao filtrar o quadro).</summary>
    public static string StatusOf(DeliveryColumn column) => column switch
    {
        DeliveryColumn.Cozinha => Preparando,
        DeliveryColumn.AguardandoEntrega => Pronto,
        DeliveryColumn.SaidaParaEntrega => Saiu,
        _ => Entregue,
    };

    /// <summary>
    /// Próximo passo do fluxo. Balcão e ficha não têm entregador: depois de "pronto" já são entregues.
    /// Null quando o pedido está em status final.
    /// </summary>
    public static string? Next(string? status, DeliveryKind kind)
    {
        return Normalize(status) switch
        {
            Preparando => Pronto,
            Pronto => kind == DeliveryKind.Delivery ? Saiu : Entregue,
            Saiu => Entregue,
            _ => null,
        };
    }

    public static string NextActionLabel(string? status, DeliveryKind kind) => Next(status, kind) switch
    {
        Pronto => "Marcar pronto",
        Saiu => "Saiu para entrega",
        Entregue => kind == DeliveryKind.Delivery ? "Confirmar entrega" : "Finalizar",
        _ => "",
    };

    /// <summary>Entregar gera venda e movimento de caixa: exige forma de pagamento e caixa aberto.</summary>
    public static bool RequiresPayment(string? nextStatus) => Normalize(nextStatus) == Entregue;

    public static bool CanCancel(string? status) => !IsTerminal(status);

    public static string ColumnTitle(DeliveryColumn column) => column switch
    {
        DeliveryColumn.Cozinha => "Cozinha",
        DeliveryColumn.AguardandoEntrega => "Aguardando Entrega",
        DeliveryColumn.SaidaParaEntrega => "Saída para Entrega",
        _ => "Pedido Entregue",
    };

    public static string KindLabel(DeliveryKind kind) => kind switch
    {
        DeliveryKind.Balcao => "Balcão",
        DeliveryKind.Ficha => "Ficha",
        _ => "Delivery",
    };
}
