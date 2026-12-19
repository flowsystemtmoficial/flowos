using System.Text.Json;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;
using Xunit;

namespace GrillFlow.Core.Tests;

public class DeliveryTicketTests
{
    private static DeliveryOrder Sample() => new()
    {
        Id = "abcd1234",
        OrderNumber = 2,
        OrderType = "delivery",
        CustomerName = "Gabriel",
        CustomerPhone = "88999990000",
        Address = "Rua Jose com a Rua das Flores, 120, Centro, Itapipoca",
        Subtotal = 6.5m,
        DeliveryFee = 3m,
        Total = 9.5m,
        PaymentMethodName = "Dinheiro",
        Items = JsonDocument.Parse("""[{"nome":"Agua Com Gas","quantidade":1,"preco":6.5}]""").RootElement.Clone(),
    };

    [Fact]
    public void Comanda_traz_entregador_cliente_endereco_itens_e_total()
    {
        var text = string.Join("\n", DeliveryTicketFormatter.BuildLines(Sample(), "Bruno", new DateTime(2026, 12, 18, 20, 5, 0)));

        Assert.Contains("COMANDA DE ENTREGA", text);
        Assert.Contains("#2", text);
        Assert.Contains("Entregador:", text);
        Assert.Contains("Bruno", text);
        Assert.Contains("Gabriel", text);
        Assert.Contains("Itapipoca", text);
        Assert.Contains("1x Agua Com Gas", text);
        Assert.Contains("Dinheiro", text);
        Assert.Contains("TOTAL", text);
    }

    [Fact]
    public void Nenhuma_linha_passa_de_42_colunas()
    {
        var order = Sample();
        order.Address = string.Join(" ", Enumerable.Repeat("Avenida-Muito-Comprida-Do-Bairro", 6));
        var lines = DeliveryTicketFormatter.BuildLines(order, "Entregador Com Um Nome Bem Comprido Mesmo", DateTime.Now);

        Assert.All(lines, l => Assert.True(l.Length <= 42, $"linha de {l.Length} colunas: {l}"));
    }

    [Fact]
    public void Sem_entregador_a_linha_some()
    {
        var text = string.Join("\n", DeliveryTicketFormatter.BuildLines(Sample(), null, DateTime.Now));
        Assert.DoesNotContain("Entregador:", text);
    }

    [Fact]
    public void Balcao_nao_imprime_endereco()
    {
        var order = Sample();
        order.OrderType = "balcao";
        var text = string.Join("\n", DeliveryTicketFormatter.BuildLines(order, "Bruno", DateTime.Now));
        Assert.DoesNotContain("Endereco:", text);
    }
}
