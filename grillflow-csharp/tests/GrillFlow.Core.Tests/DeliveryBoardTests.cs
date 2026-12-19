using System.Text.Json;
using GrillFlow.Core.Api;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;
using Xunit;

namespace GrillFlow.Core.Tests;

public class DeliveryBoardTests
{
    [Theory]
    [InlineData("preparando", DeliveryColumn.Cozinha)]
    [InlineData("pronto", DeliveryColumn.AguardandoEntrega)]
    [InlineData("saiu", DeliveryColumn.SaidaParaEntrega)]
    [InlineData("entregue", DeliveryColumn.Entregue)]
    [InlineData("pendente", DeliveryColumn.Cozinha)] // legado
    [InlineData("", DeliveryColumn.Cozinha)]
    [InlineData("PRONTO", DeliveryColumn.AguardandoEntrega)]
    public void Coluna_segue_o_status(string status, DeliveryColumn expected) =>
        Assert.Equal(expected, DeliveryStatus.ColumnOf(status));

    [Fact]
    public void Cancelado_nao_tem_coluna_e_e_final()
    {
        Assert.Null(DeliveryStatus.ColumnOf("cancelado"));
        Assert.True(DeliveryStatus.IsTerminal("cancelado"));
        Assert.True(DeliveryStatus.IsTerminal("entregue"));
        Assert.False(DeliveryStatus.CanCancel("entregue"));
        Assert.True(DeliveryStatus.CanCancel("saiu"));
    }

    [Fact]
    public void Fluxo_do_delivery_passa_por_saiu()
    {
        Assert.Equal("pronto", DeliveryStatus.Next("preparando", DeliveryKind.Delivery));
        Assert.Equal("saiu", DeliveryStatus.Next("pronto", DeliveryKind.Delivery));
        Assert.Equal("entregue", DeliveryStatus.Next("saiu", DeliveryKind.Delivery));
        Assert.Null(DeliveryStatus.Next("entregue", DeliveryKind.Delivery));
        Assert.Null(DeliveryStatus.Next("cancelado", DeliveryKind.Delivery));
    }

    [Theory]
    [InlineData(DeliveryKind.Balcao)]
    [InlineData(DeliveryKind.Ficha)]
    public void Balcao_e_ficha_pulam_a_saida_para_entrega(DeliveryKind kind) =>
        Assert.Equal("entregue", DeliveryStatus.Next("pronto", kind));

    [Fact]
    public void So_entregar_exige_pagamento()
    {
        Assert.True(DeliveryStatus.RequiresPayment("entregue"));
        Assert.False(DeliveryStatus.RequiresPayment("saiu"));
        Assert.False(DeliveryStatus.RequiresPayment("cancelado"));
    }

    [Fact]
    public void Tipo_ausente_ou_desconhecido_vira_delivery()
    {
        Assert.Equal(DeliveryKind.Delivery, DeliveryStatus.KindOf(null));
        Assert.Equal(DeliveryKind.Delivery, DeliveryStatus.KindOf("outro"));
        Assert.Equal(DeliveryKind.Balcao, DeliveryStatus.KindOf("Balcao"));
        Assert.Equal(DeliveryKind.Ficha, DeliveryStatus.KindOf("ficha"));
    }

    [Fact]
    public void Pedido_do_servidor_e_lido_com_itens_em_array_e_valores_em_texto()
    {
        var json = """
        {
          "_id": "3f8a1c52-9d4e-4b7a-8c11-2a6f0d9e5b34",
          "orderNumber": 1218,
          "orderType": "delivery",
          "customerName": "Ana",
          "customerPhone": "(88) 99999-1234",
          "address": "Canoas - Centro",
          "status": "pronto",
          "items": [{"id":"i1","nome":"X-Bacon","preco":"20.50","qtd":2}],
          "deliveryFee": "5.00",
          "subtotal": "41.00",
          "total": "46.00",
          "driverName": "Bruno",
          "createdAt": 1766000000000
        }
        """;

        var o = JsonSerializer.Deserialize<DeliveryOrder>(json, ConvexClient.CreateJsonOptions())!;

        Assert.Equal("#1218", o.DisplayNumber);
        Assert.Equal(DeliveryColumn.AguardandoEntrega, o.Column);
        Assert.Equal("(88) 99999-1234", o.CustomerPhone);
        Assert.Equal(46m, o.EffectiveTotal);
        Assert.Equal(5m, o.DeliveryFee);
        var item = Assert.Single(o.ParsedItems());
        Assert.Equal("X-Bacon", item.Nome);
        Assert.Equal(2, item.EffectiveQty);
        Assert.Equal(41m, item.LineTotal);
    }

    [Fact]
    public void Pedido_antigo_sem_campos_novos_continua_valido()
    {
        var json = """{"_id":"abcd1234","customerName":"Bia","phone":"88","status":"pendente","total":30}""";
        var o = JsonSerializer.Deserialize<DeliveryOrder>(json, ConvexClient.CreateJsonOptions())!;

        Assert.Equal("88", o.CustomerPhone);
        Assert.Equal(DeliveryKind.Delivery, o.Kind);
        Assert.Equal(DeliveryColumn.Cozinha, o.Column);
        Assert.Equal("#ABCD", o.DisplayNumber);
        Assert.Empty(o.ParsedItems());
    }

    [Fact]
    public void Itens_como_texto_json_tambem_sao_lidos()
    {
        var json = """{"_id":"x","items":"[{\"nome\":\"Suco\",\"preco\":6,\"qtd\":1}]"}""";
        var o = JsonSerializer.Deserialize<DeliveryOrder>(json, ConvexClient.CreateJsonOptions())!;
        Assert.Equal("Suco", Assert.Single(o.ParsedItems()).Nome);
    }

    [Theory]
    [InlineData("1218", true)]
    [InlineData("#1218", true)]
    [InlineData("ana", true)]
    [InlineData("CANOAS", true)]
    [InlineData("99999-1234", true)]
    [InlineData("(88) 99999", true)]
    [InlineData("  ", true)]
    [InlineData("999", true)] // só 3 dígitos: casa com o telefone
    [InlineData("1219", false)]
    [InlineData("zeca", false)]
    public void Busca_local_acha_por_numero_cliente_endereco_ou_telefone(string term, bool expected)
    {
        var o = new DeliveryOrder
        {
            Id = "x", OrderNumber = 1218, CustomerName = "Ana", Address = "Canoas - Centro",
            CustomerPhone = "(88) 99999-1234",
        };
        Assert.Equal(expected, o.Matches(term));
    }

    [Fact]
    public void Payload_de_criacao_usa_os_nomes_que_o_servidor_le()
    {
        var request = new DeliveryCreateRequest(
            DeliveryKind.Delivery,
            [new DeliveryLineInput("m1", "X-Bacon", 20.5m, 2)],
            CustomerName: "Ana", CustomerPhone: "889", Address: "Rua A", DeliveryFee: 5m);

        var json = JsonSerializer.Serialize(DeliveryPayloads.Create(request), ConvexClient.CreateJsonOptions());
        using var doc = JsonDocument.Parse(json);
        var root = doc.RootElement;

        Assert.Equal("delivery", root.GetProperty("orderType").GetString());
        Assert.Equal("Ana", root.GetProperty("customerName").GetString());
        Assert.Equal("889", root.GetProperty("customerPhone").GetString());
        Assert.Equal("Rua A", root.GetProperty("address").GetString());
        Assert.Equal(5m, root.GetProperty("deliveryFee").GetDecimal());
        Assert.False(root.TryGetProperty("phone", out _));
        Assert.False(root.TryGetProperty("driverName", out _));

        var item = root.GetProperty("items")[0];
        Assert.Equal("X-Bacon", item.GetProperty("nome").GetString());
        Assert.Equal(20.5m, item.GetProperty("preco").GetDecimal());
        Assert.Equal(2, item.GetProperty("qtd").GetInt32());
        Assert.Equal("m1", item.GetProperty("id").GetString());
    }

    [Fact]
    public void Balcao_nao_manda_endereco_nem_taxa()
    {
        var request = new DeliveryCreateRequest(
            DeliveryKind.Balcao, [new DeliveryLineInput(null, "Água", 4m, 1)], Address: "x", DeliveryFee: 9m);

        var json = JsonSerializer.Serialize(DeliveryPayloads.Create(request), ConvexClient.CreateJsonOptions());
        using var doc = JsonDocument.Parse(json);

        Assert.Equal("balcao", doc.RootElement.GetProperty("orderType").GetString());
        Assert.False(doc.RootElement.TryGetProperty("address", out _));
        Assert.False(doc.RootElement.TryGetProperty("deliveryFee", out _));
        Assert.Equal(4m, request.Total);
    }

    [Fact]
    public void Payload_de_status_usa_orderId_e_so_leva_pagamento_ao_entregar()
    {
        var json = JsonSerializer.Serialize(
            DeliveryPayloads.UpdateStatus("o1", "Saiu"), ConvexClient.CreateJsonOptions());
        using var doc = JsonDocument.Parse(json);
        Assert.Equal("o1", doc.RootElement.GetProperty("orderId").GetString());
        Assert.Equal("saiu", doc.RootElement.GetProperty("status").GetString());
        Assert.False(doc.RootElement.TryGetProperty("id", out _));
        Assert.False(doc.RootElement.TryGetProperty("paymentMethodId", out _));

        var paid = JsonSerializer.Serialize(
            DeliveryPayloads.UpdateStatus("o1", "entregue", new DeliveryPaymentInput("pm1", "PIX", "pix")),
            ConvexClient.CreateJsonOptions());
        using var paidDoc = JsonDocument.Parse(paid);
        Assert.Equal("pm1", paidDoc.RootElement.GetProperty("paymentMethodId").GetString());
        Assert.Equal("pix", paidDoc.RootElement.GetProperty("paymentType").GetString());
    }

    [Fact]
    public void Lista_so_manda_os_filtros_informados()
    {
        Assert.Empty((Dictionary<string, object?>)DeliveryPayloads.List(null, " ", null));

        var args = (Dictionary<string, object?>)DeliveryPayloads.List("cancelados", "balcao", " Ana ");
        Assert.Equal("cancelados", args["scope"]);
        Assert.Equal("balcao", args["type"]);
        Assert.Equal("Ana", args["search"]);
    }

    [Fact]
    public void Validacao_espelha_o_servidor()
    {
        var item = new DeliveryLineInput(null, "X", 10m, 1);

        Assert.NotNull(new DeliveryCreateRequest(DeliveryKind.Delivery, []).Validate());
        Assert.NotNull(new DeliveryCreateRequest(DeliveryKind.Delivery, [item], CustomerName: "Ana").Validate());
        Assert.NotNull(new DeliveryCreateRequest(DeliveryKind.Delivery, [item], Address: "Rua A").Validate());
        Assert.Null(new DeliveryCreateRequest(DeliveryKind.Delivery, [item], CustomerName: "Ana", Address: "Rua A").Validate());

        Assert.Null(new DeliveryCreateRequest(DeliveryKind.Balcao, [item]).Validate());
        Assert.NotNull(new DeliveryCreateRequest(DeliveryKind.Ficha, [item]).Validate());
        Assert.Null(new DeliveryCreateRequest(DeliveryKind.Ficha, [item], ComandaId: "c1").Validate());

        Assert.NotNull(new DeliveryCreateRequest(DeliveryKind.Balcao, [new DeliveryLineInput(null, "X", 1m, 0)]).Validate());
        Assert.NotNull(new DeliveryCreateRequest(DeliveryKind.Balcao, [new DeliveryLineInput(null, "X", -1m, 1)]).Validate());
    }

    [Fact]
    public void Pagamento_e_troco_vao_no_payload_do_pedido()
    {
        var request = new DeliveryCreateRequest(
            DeliveryKind.Delivery,
            [new DeliveryLineInput("m1", "X", 40m, 1)],
            CustomerName: "Ana", Address: "Rua A", DeliveryFee: 5m,
            Payment: new DeliveryPaymentInput("pm1", "Dinheiro", "cash"), ChangeFor: 50m);

        var json = JsonSerializer.Serialize(DeliveryPayloads.Create(request), ConvexClient.CreateJsonOptions());
        using var doc = JsonDocument.Parse(json);
        var root = doc.RootElement;
        Assert.Equal("pm1", root.GetProperty("paymentMethodId").GetString());
        Assert.Equal("Dinheiro", root.GetProperty("paymentMethodName").GetString());
        Assert.Equal("cash", root.GetProperty("paymentType").GetString());
        Assert.Equal(50m, root.GetProperty("changeFor").GetDecimal());
    }

    [Fact]
    public void Desconto_acrescimo_e_obs_de_entrega_entram_no_total_e_no_payload()
    {
        var request = new DeliveryCreateRequest(
            DeliveryKind.Delivery,
            [new DeliveryLineInput("m1", "X", 50m, 2)],
            CustomerName: "Ana", Address: "Rua A", DeliveryFee: 8m,
            Discount: 10m, Surcharge: 2.5m, DeliveryNotes: " Portão azul ");

        Assert.Equal(100.5m, request.Total);
        Assert.Null(request.Validate());

        var json = JsonSerializer.Serialize(DeliveryPayloads.Create(request), ConvexClient.CreateJsonOptions());
        using var doc = JsonDocument.Parse(json);
        var root = doc.RootElement;
        Assert.Equal(10m, root.GetProperty("discount").GetDecimal());
        Assert.Equal(2.5m, root.GetProperty("surcharge").GetDecimal());
        Assert.Equal("Portão azul", root.GetProperty("deliveryNotes").GetString());
    }

    [Fact]
    public void Desconto_maior_que_o_total_ou_valores_negativos_sao_recusados()
    {
        var item = new DeliveryLineInput(null, "X", 10m, 1);
        Assert.NotNull(new DeliveryCreateRequest(DeliveryKind.Balcao, [item], Discount: 11m).Validate());
        Assert.NotNull(new DeliveryCreateRequest(DeliveryKind.Balcao, [item], Discount: -1m).Validate());
        Assert.NotNull(new DeliveryCreateRequest(DeliveryKind.Balcao, [item], Surcharge: -1m).Validate());
        Assert.Null(new DeliveryCreateRequest(DeliveryKind.Balcao, [item], Discount: 10m).Validate());
    }

    [Fact]
    public void Ficha_nao_manda_pagamento()
    {
        var request = new DeliveryCreateRequest(
            DeliveryKind.Ficha, [new DeliveryLineInput(null, "X", 4m, 1)], ComandaId: "c1",
            Payment: new DeliveryPaymentInput("pm1", "Pix", "pix"));
        var json = JsonSerializer.Serialize(DeliveryPayloads.Create(request), ConvexClient.CreateJsonOptions());
        using var doc = JsonDocument.Parse(json);
        Assert.False(doc.RootElement.TryGetProperty("paymentMethodId", out _));
    }

    [Fact]
    public void Pagamento_obrigatorio_so_quando_pedido_pela_tela_nova()
    {
        var item = new DeliveryLineInput(null, "X", 40m, 1);
        Assert.Null(new DeliveryCreateRequest(DeliveryKind.Balcao, [item]).Validate());
        Assert.NotNull(new DeliveryCreateRequest(DeliveryKind.Balcao, [item], RequirePayment: true).Validate());
        Assert.Null(new DeliveryCreateRequest(DeliveryKind.Ficha, [item], ComandaId: "c1", RequirePayment: true).Validate());
        Assert.Null(new DeliveryCreateRequest(DeliveryKind.Balcao, [item], Payment: new DeliveryPaymentInput("p", "Pix", "pix"), RequirePayment: true).Validate());
    }

    [Fact]
    public void Troco_menor_que_o_total_e_recusado()
    {
        var pay = new DeliveryPaymentInput("p", "Dinheiro", "cash");
        var item = new DeliveryLineInput(null, "X", 40m, 1);
        Assert.NotNull(new DeliveryCreateRequest(DeliveryKind.Balcao, [item], Payment: pay, ChangeFor: 30m).Validate());
        Assert.Null(new DeliveryCreateRequest(DeliveryKind.Balcao, [item], Payment: pay, ChangeFor: 50m).Validate());
    }

    [Fact]
    public void Pedido_com_forma_gravada_nao_precisa_perguntar_na_entrega()
    {
        Assert.False(new DeliveryOrder().HasChosenPayment);
        Assert.True(new DeliveryOrder { PaymentMethodName = "Pix" }.HasChosenPayment);
        Assert.True(new DeliveryOrder { PaymentType = "cash" }.HasChosenPayment);
    }

    [Fact]
    public void Historico_do_cliente_manda_id_telefone_e_limite_dentro_do_teto()
    {
        var json = JsonSerializer.Serialize(DeliveryPayloads.CustomerHistory(" c1 ", "(88) 99610-5846", 500), ConvexClient.CreateJsonOptions());
        using var doc = JsonDocument.Parse(json);
        Assert.Equal("c1", doc.RootElement.GetProperty("customerId").GetString());
        Assert.Equal("(88) 99610-5846", doc.RootElement.GetProperty("phone").GetString());
        Assert.Equal(20, doc.RootElement.GetProperty("limit").GetInt32());

        var semId = JsonSerializer.Serialize(DeliveryPayloads.CustomerHistory(null, "  ", 0), ConvexClient.CreateJsonOptions());
        using var doc2 = JsonDocument.Parse(semId);
        Assert.False(doc2.RootElement.TryGetProperty("customerId", out _));
        Assert.False(doc2.RootElement.TryGetProperty("phone", out _));
        Assert.Equal(1, doc2.RootElement.GetProperty("limit").GetInt32());
    }

    [Fact]
    public void Canal_de_venda_e_numero_externo_vao_no_payload()
    {
        var request = new DeliveryCreateRequest(
            DeliveryKind.Balcao, [new DeliveryLineInput(null, "X", 10m, 1)],
            SalesChannelId: "ch1", SalesChannelName: "Rappi", ExternalOrderNumber: " 4521 ");
        var json = JsonSerializer.Serialize(DeliveryPayloads.Create(request), ConvexClient.CreateJsonOptions());
        using var doc = JsonDocument.Parse(json);
        Assert.Equal("ch1", doc.RootElement.GetProperty("salesChannelId").GetString());
        Assert.Equal("Rappi", doc.RootElement.GetProperty("salesChannelName").GetString());
        Assert.Equal("4521", doc.RootElement.GetProperty("externalOrderNumber").GetString());

        var plain = JsonSerializer.Serialize(
            DeliveryPayloads.Create(new DeliveryCreateRequest(DeliveryKind.Balcao, [new DeliveryLineInput(null, "X", 10m, 1)])),
            ConvexClient.CreateJsonOptions());
        using var doc2 = JsonDocument.Parse(plain);
        Assert.False(doc2.RootElement.TryGetProperty("salesChannelName", out _));
    }

    [Fact]
    public void Canal_de_venda_aceita_id_ou_underscore_id_do_servidor()
    {
        var a = JsonSerializer.Deserialize<SalesChannel>("{\"id\":\"u1\",\"name\":\"iFood\"}")!;
        var b = JsonSerializer.Deserialize<SalesChannel>("{\"_id\":\"u2\",\"name\":\"Rappi\",\"active\":true}")!;
        Assert.Equal("u1", a.Id);
        Assert.Equal("u2", b.Id);
    }
}
