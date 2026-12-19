using GrillFlow.Core.Models;

namespace GrillFlow.Core.Services;

/// <param name="Preco">Preço unitário final (já com variação e adicionais).</param>
/// <param name="Opcoes">Variações e adicionais escolhidos; o servidor guarda como snapshot.</param>
public sealed record DeliveryLineInput(
    string? MenuItemId, string Nome, decimal Preco, int Qtd, string? Observacao = null,
    IReadOnlyList<ChosenOption>? Opcoes = null);

public sealed record DeliveryCreateRequest(
    DeliveryKind Kind,
    IReadOnlyList<DeliveryLineInput> Items,
    string? CustomerId = null,
    string? CustomerName = null,
    string? CustomerPhone = null,
    string? Address = null,
    string? ComandaId = null,
    decimal DeliveryFee = 0,
    string? DriverName = null,
    string? Notes = null,
    DeliveryPaymentInput? Payment = null,
    decimal? ChangeFor = null,
    bool RequirePayment = false,
    string? SalesChannelId = null,
    string? SalesChannelName = null,
    string? ExternalOrderNumber = null,
    decimal Discount = 0,
    decimal Surcharge = 0,
    string? DeliveryNotes = null,
    string? CouponCode = null,
    decimal CouponDiscount = 0)
{
    /// <summary>Mesmas regras do servidor (delivery_rules.js), para avisar o operador antes de enviar.</summary>
    public string? Validate()
    {
        if (Items.Count == 0) return "Adicione pelo menos um item ao pedido.";
        if (Items.Any(i => i.Qtd <= 0)) return "Quantidade de item inválida.";
        if (Items.Any(i => i.Preco < 0)) return "Preço de item inválido.";
        if (DeliveryFee < 0) return "Taxa de entrega inválida.";
        if (Surcharge < 0) return "Acréscimo inválido.";
        if (Discount < 0) return "Desconto inválido.";
        if (Discount + CouponDiscount > Gross) return "O desconto não pode ser maior que o total do pedido.";
        if (RequirePayment && Kind != DeliveryKind.Ficha && Payment == null) return "Escolha a forma de pagamento.";
        if (ChangeFor is > 0 && ChangeFor < Total) return "O troco deve ser para um valor maior ou igual ao total.";

        switch (Kind)
        {
            case DeliveryKind.Delivery:
                if (string.IsNullOrWhiteSpace(CustomerName)) return "Informe o cliente do delivery.";
                if (string.IsNullOrWhiteSpace(Address)) return "Informe o endereço de entrega.";
                break;
            case DeliveryKind.Ficha:
                if (string.IsNullOrWhiteSpace(ComandaId)) return "Informe a ficha (comanda) do atendimento.";
                break;
        }

        return null;
    }

    public decimal Subtotal => Items.Sum(i => i.Preco * i.Qtd);
    /// <summary>Itens + entrega + acréscimo, antes do desconto.</summary>
    private decimal Gross => Subtotal + (Kind == DeliveryKind.Delivery ? DeliveryFee : 0m) + Surcharge;

    /// <summary>Total com o desconto manual e o do cupom (o servidor recalcula o do cupom ao criar).</summary>
    public decimal Total => Gross - Discount - CouponDiscount;
}

public sealed record DeliveryPaymentInput(string PaymentMethodId, string PaymentMethodName, string PaymentType);

/// <summary>
/// Monta os argumentos das rotas grill:delivery:*. Os nomes dos campos são os que o servidor lê
/// (por exemplo orderId, customerPhone); mandar outros faz a mudança ser ignorada em silêncio.
/// Campos nulos são omitidos.
/// </summary>
public static class DeliveryPayloads
{
    public static object List(string? scope, string? type, string? search)
    {
        var args = new Dictionary<string, object?>();
        if (!string.IsNullOrWhiteSpace(scope)) args["scope"] = scope;
        if (!string.IsNullOrWhiteSpace(type)) args["type"] = type;
        if (!string.IsNullOrWhiteSpace(search)) args["search"] = search.Trim();
        return args;
    }

    /// <summary>Argumentos de <c>grill:delivery:byCustomer</c> (últimos pedidos do cliente).</summary>
    public static object CustomerHistory(string? customerId, string? phone, int limit = 10)
    {
        var args = new Dictionary<string, object?>();
        if (!string.IsNullOrWhiteSpace(customerId)) args["customerId"] = customerId.Trim();
        if (!string.IsNullOrWhiteSpace(phone)) args["phone"] = phone.Trim();
        args["limit"] = Math.Clamp(limit, 1, 20);
        return args;
    }

    public static object Create(DeliveryCreateRequest r)
    {
        var args = new Dictionary<string, object?>
        {
            ["orderType"] = DeliveryStatus.KindKey(r.Kind),
            ["items"] = r.Items.Select(i => ItemPayload(i)).ToList(),
        };
        Put(args, "customerId", r.CustomerId);
        Put(args, "customerName", r.CustomerName);
        Put(args, "customerPhone", r.CustomerPhone);
        Put(args, "address", r.Kind == DeliveryKind.Delivery ? r.Address : null);
        Put(args, "comandaId", r.ComandaId);
        Put(args, "driverName", r.DriverName);
        Put(args, "notes", r.Notes);
        if (r.Kind == DeliveryKind.Delivery) args["deliveryFee"] = r.DeliveryFee;
        Put(args, "salesChannelId", r.SalesChannelId);
        Put(args, "salesChannelName", r.SalesChannelName);
        Put(args, "externalOrderNumber", r.ExternalOrderNumber);
        if (r.Surcharge > 0) args["surcharge"] = r.Surcharge;
        if (r.Discount > 0) args["discount"] = r.Discount;
        Put(args, "deliveryNotes", r.DeliveryNotes);
        // Só o código vai ao servidor: ele calcula o desconto e confere validade, mínimo e limite de usos.
        Put(args, "couponCode", r.CouponCode);
        if (r.Kind != DeliveryKind.Ficha && r.Payment is { } pay)
        {
            Put(args, "paymentMethodId", pay.PaymentMethodId);
            Put(args, "paymentMethodName", pay.PaymentMethodName);
            Put(args, "paymentType", pay.PaymentType);
            if (r.ChangeFor is > 0) args["changeFor"] = r.ChangeFor;
        }
        return args;
    }

    public static object SalesChannel(string name) => new Dictionary<string, object?> { ["name"] = name.Trim() };

    public static object SalesChannel(string id, string name) =>
        new Dictionary<string, object?> { ["id"] = id, ["name"] = name.Trim() };

    public static object SalesChannelId(string id) => new Dictionary<string, object?> { ["id"] = id };

    public static object UpdateStatus(
        string orderId, string status, DeliveryPaymentInput? payment = null, string? driverName = null)
    {
        var args = new Dictionary<string, object?>
        {
            ["orderId"] = orderId,
            ["status"] = DeliveryStatus.Normalize(status),
        };
        Put(args, "driverName", driverName);
        if (payment != null)
        {
            args["paymentMethodId"] = payment.PaymentMethodId;
            args["paymentMethodName"] = payment.PaymentMethodName;
            args["paymentType"] = payment.PaymentType;
        }

        return args;
    }

    private static Dictionary<string, object?> ItemPayload(DeliveryLineInput i)
    {
        var item = new Dictionary<string, object?>
        {
            ["nome"] = i.Nome,
            ["preco"] = i.Preco,
            ["qtd"] = i.Qtd,
        };
        Put(item, "id", i.MenuItemId);
        Put(item, "observacao", i.Observacao);
        if (i.Opcoes is { Count: > 0 })
        {
            item["opcoes"] = i.Opcoes
                .Select(o => new Dictionary<string, object?>
                {
                    ["grupo"] = o.Grupo,
                    ["nome"] = o.Nome,
                    ["preco"] = o.Preco,
                    ["tipo"] = o.Tipo,
                })
                .ToList();
        }

        return item;
    }

    private static void Put(Dictionary<string, object?> args, string key, string? value)
    {
        if (!string.IsNullOrWhiteSpace(value)) args[key] = value.Trim();
    }
}
