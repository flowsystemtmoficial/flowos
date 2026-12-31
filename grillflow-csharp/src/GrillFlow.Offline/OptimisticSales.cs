using System.Globalization;
using System.Text.Json;
using GrillFlow.Core.Api;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;

namespace GrillFlow.Offline;

/// <summary>
/// Cache otimista de balcão, comandas, delivery e pagamentos: o que foi feito sem internet
/// precisa aparecer na tela e no saldo do caixa antes de o servidor saber.
/// </summary>
internal static class OptimisticSales
{
    public static void Apply(SyncPullSnapshot snap, string path, JsonElement root)
    {
        switch (path)
        {
            case "grill:counterSale:create":
                if (IsCash(root)) AddCash(snap, ItemsTotal(root) - Number(root, "discount"));
                break;
            case "grill:addTablePayment":
                AddTablePayment(snap, root);
                break;
            case "grill:setTableInfo":
                SetTableInfo(snap, root);
                break;
            case "grill:setOrderItemNote":
                var table = (int)Number(root, "tableNumber");
                SetNote(snap.Orders.Where(o => o.TableNumber == table), root);
                break;
            case "grill:comandas:open":
                OpenComanda(snap, root);
                break;
            case "grill:comandas:addItems":
                AddComandaItems(snap, root);
                break;
            case "grill:comandas:removeOrderItem":
                RemoveComandaItem(snap, root);
                break;
            case "grill:comandas:setOrderItemNote":
                if (snap.ComandaOrders.TryGetValue(Text(root, "comandaId") ?? "", out var orders))
                    SetNote(orders, root);
                break;
            case "grill:comandas:close":
                CloseComanda(snap, root);
                break;
            case "grill:delivery:create":
                CreateDelivery(snap, root);
                break;
            case "grill:delivery:updateStatus":
                UpdateDelivery(snap, root);
                break;
        }
    }

    private static string? Text(JsonElement root, string name) =>
        root.TryGetProperty(name, out var el) && el.ValueKind == JsonValueKind.String ? el.GetString() : null;

    private static decimal Number(JsonElement root, string name) =>
        root.TryGetProperty(name, out var el) && el.ValueKind == JsonValueKind.Number && el.TryGetDecimal(out var v)
            ? v
            : 0m;

    private static decimal ItemsTotal(JsonElement root) =>
        root.TryGetProperty("items", out var items) && items.ValueKind == JsonValueKind.Array
            ? items.EnumerateArray().Sum(i => Number(i, "preco") * Math.Max(1, Number(i, "qtd")))
            : 0m;

    private static bool IsCash(JsonElement root) =>
        string.Equals(Text(root, "paymentType"), "cash", StringComparison.OrdinalIgnoreCase)
        && !(root.TryGetProperty("isOnCredit", out var credit) && credit.ValueKind == JsonValueKind.True);

    private static void AddCash(SyncPullSnapshot snap, decimal amount)
    {
        if (snap.Caixa != null) snap.Caixa.CurrentBalance += amount;
    }

    private static void AddTablePayment(SyncPullSnapshot snap, JsonElement root)
    {
        var number = (int)Number(root, "tableNumber");
        var key = number.ToString(CultureInfo.InvariantCulture);
        if (!snap.TablePayments.TryGetValue(key, out var list)) snap.TablePayments[key] = list = [];

        var allocations = root.TryGetProperty("allocations", out var a) && a.ValueKind == JsonValueKind.Array
            ? a.Deserialize<List<PaymentAllocation>>(ConvexClient.CreateJsonOptions()) ?? []
            : [];
        var amount = Number(root, "amount");
        // Com a chamada online o próximo refresh troca este registro pelo do servidor.
        list.Add(new TablePaymentRecord
        {
            Id = "local-" + Guid.NewGuid().ToString("N"),
            PaymentMethodId = Text(root, "paymentMethodId"),
            PaymentMethodName = Text(root, "paymentMethodName"),
            PaymentType = Text(root, "paymentType"),
            Amount = amount,
            Discount = Number(root, "discount"),
            DiscountReason = Text(root, "discountReason"),
            Surcharge = Number(root, "surcharge"),
            ServiceOverride = root.TryGetProperty("serviceOverride", out var so) && so.ValueKind == JsonValueKind.Number
                ? so.GetDecimal()
                : null,
            Allocations = allocations,
        });
        if (IsCash(root)) AddCash(snap, amount);

        var table = snap.Tables.FirstOrDefault(t => t.TableNumber == number);
        if (table != null) table.Status = "fechando";
    }

    private static void SetTableInfo(SyncPullSnapshot snap, JsonElement root)
    {
        var table = snap.Tables.FirstOrDefault(t => t.TableNumber == (int)Number(root, "tableNumber"));
        if (table == null) return;
        table.Ident = Text(root, "ident");
        table.GuestCount = (int)Number(root, "guestCount");
    }

    private static void SetNote(IEnumerable<GrillOrder> orders, JsonElement root)
    {
        var lineId = Text(root, "lineId");
        if (string.IsNullOrWhiteSpace(lineId)) return;
        foreach (var order in orders)
        {
            var items = order.ParsedItems().ToList();
            var item = items.FirstOrDefault(i => i.LineId == lineId);
            if (item == null) continue;
            item.Observacao = Text(root, "note");
            order.Items = JsonSerializer.SerializeToElement(items, ConvexClient.CreateJsonOptions());
            return;
        }
    }

    private static void OpenComanda(SyncPullSnapshot snap, JsonElement root)
    {
        var id = Text(root, "localComandaId");
        if (string.IsNullOrWhiteSpace(id) || snap.Comandas.Any(c => c.Id == id)) return;
        var table = (int)Number(root, "tableNumber");
        snap.Comandas.Add(new Comanda
        {
            Id = id,
            // Número provisório: o servidor dá o definitivo ao receber.
            ComandaNumber = snap.Comandas.Select(c => c.ComandaNumber).DefaultIfEmpty(0).Max() + 1,
            Status = "aberta",
            CustomerName = Text(root, "customerName"),
            TableNumber = table > 0 ? table : null,
        });
    }

    private static void AddComandaItems(SyncPullSnapshot snap, JsonElement root)
    {
        var id = Text(root, "comandaId");
        if (id == null || !root.TryGetProperty("items", out var items)) return;
        if (!snap.ComandaOrders.TryGetValue(id, out var orders)) snap.ComandaOrders[id] = orders = [];

        var total = ItemsTotal(root);
        orders.Add(new GrillOrder
        {
            Id = Guid.NewGuid().ToString(),
            Status = "preparando",
            Total = total,
            CreatedAt = DateTimeOffset.UtcNow.ToUnixTimeMilliseconds(),
            Items = items.Clone(),
        });
        var comanda = snap.Comandas.FirstOrDefault(c => c.Id == id);
        if (comanda != null) comanda.Total += total;
    }

    private static void RemoveComandaItem(SyncPullSnapshot snap, JsonElement root)
    {
        var id = Text(root, "comandaId") ?? "";
        if (!snap.ComandaOrders.TryGetValue(id, out var orders)) return;
        var lineId = Text(root, "lineId");
        var name = Text(root, "itemName");

        foreach (var order in Enumerable.Reverse(orders).ToList())
        {
            var items = order.ParsedItems().ToList();
            var index = items.FindIndex(i => lineId != null ? i.LineId == lineId : i.Nome == name);
            if (index < 0) continue;

            var item = items[index];
            var price = item.Preco;
            if (item.EffectiveQty > 1)
            {
                var next = item.EffectiveQty - 1;
                item.Quantidade = next;
                item.Qtd = next;
            }
            else
            {
                items.RemoveAt(index);
            }

            order.Items = JsonSerializer.SerializeToElement(items, ConvexClient.CreateJsonOptions());
            order.Total = items.Sum(i => i.LineTotal);
            var comanda = snap.Comandas.FirstOrDefault(c => c.Id == id);
            if (comanda != null) comanda.Total = Math.Max(0m, comanda.Total - price);
            return;
        }
    }

    private static void CloseComanda(SyncPullSnapshot snap, JsonElement root)
    {
        var id = Text(root, "comandaId") ?? "";
        if (IsCash(root))
        {
            var subtotal = snap.ComandaOrders.TryGetValue(id, out var orders)
                ? orders.SelectMany(o => o.ParsedItems()).Sum(i => i.LineTotal)
                : snap.Comandas.FirstOrDefault(c => c.Id == id)?.Total ?? 0m;
            AddCash(snap, subtotal + Number(root, "serviceFee") - Number(root, "discount"));
        }

        snap.Comandas.RemoveAll(c => c.Id == id);
        snap.ComandaOrders.Remove(id);
    }

    private static void CreateDelivery(SyncPullSnapshot snap, JsonElement root)
    {
        var id = Text(root, "localOrderId");
        if (string.IsNullOrWhiteSpace(id) || snap.Delivery.Any(d => d.Id == id)) return;

        var order = root.Deserialize<DeliveryOrder>(ConvexClient.CreateJsonOptions()) ?? new DeliveryOrder();
        order.Id = id;
        order.Status = DeliveryStatus.Preparando;
        order.CreatedAt = DateTimeOffset.UtcNow.ToUnixTimeMilliseconds();
        order.Subtotal = ItemsTotal(root);
        order.Total = order.Subtotal + order.DeliveryFee + order.Surcharge - order.Discount;
        if (root.TryGetProperty("items", out var items)) order.Items = items.Clone();
        snap.Delivery.Insert(0, order);
    }

    private static void UpdateDelivery(SyncPullSnapshot snap, JsonElement root)
    {
        var order = snap.Delivery.FirstOrDefault(d => d.Id == Text(root, "orderId"));
        if (order == null) return;
        var status = Text(root, "status") ?? order.Status;
        order.Status = status;
        if (Text(root, "driverName") is { } driver) order.DriverName = driver;

        if (status == DeliveryStatus.Entregue)
        {
            var type = Text(root, "paymentType") ?? order.PaymentType;
            if (string.Equals(type, "cash", StringComparison.OrdinalIgnoreCase)) AddCash(snap, order.Total);
        }

        if (status == DeliveryStatus.Cancelado)
            snap.Delivery.Remove(order);
    }
}
