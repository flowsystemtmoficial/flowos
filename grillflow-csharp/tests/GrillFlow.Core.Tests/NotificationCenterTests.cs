using GrillFlow.Core.Models;
using GrillFlow.Core.Services;
using Xunit;

namespace GrillFlow.Core.Tests;

public class NotificationCenterTests
{
    [Fact]
    public void Push_mesma_chave_e_mesmo_conteudo_nao_duplica_nem_renotifica()
    {
        var center = new NotificationCenter();
        center.Push("sync", NotificationKind.Warning, "Sync", "2 pendentes");
        center.MarkAllRead();
        center.Push("sync", NotificationKind.Warning, "Sync", "2 pendentes");

        Assert.Single(center.Snapshot());
        Assert.Equal(0, center.UnreadCount);
    }

    [Fact]
    public void Push_mesma_chave_com_conteudo_novo_substitui_e_volta_a_nao_lida()
    {
        var center = new NotificationCenter();
        center.Push("sync", NotificationKind.Warning, "Sync", "2 pendentes");
        center.MarkAllRead();
        center.Push("sync", NotificationKind.Warning, "Sync", "3 pendentes");

        var item = Assert.Single(center.Snapshot());
        Assert.Equal("3 pendentes", item.Message);
        Assert.Equal(1, center.UnreadCount);
    }

    [Fact]
    public void Resolve_remove_e_snapshot_vem_do_mais_novo_para_o_mais_antigo()
    {
        var center = new NotificationCenter();
        center.Push("a", NotificationKind.Info, "A", "1");
        center.Push("b", NotificationKind.Info, "B", "2");

        Assert.Equal(["b", "a"], center.Snapshot().Select(i => i.Key).ToArray());

        center.Resolve("b");
        Assert.Equal(["a"], center.Snapshot().Select(i => i.Key).ToArray());
    }

    [Fact]
    public void Limita_a_quantidade_de_itens()
    {
        var center = new NotificationCenter();
        for (var i = 0; i < NotificationCenter.MaxItems + 10; i++)
            center.Push($"k{i}", NotificationKind.Info, "t", "m");

        Assert.Equal(NotificationCenter.MaxItems, center.Snapshot().Count);
    }

    [Fact]
    public void Detector_primeira_chamada_so_memoriza()
    {
        var detector = new NewOrderDetector();
        var alerts = detector.Detect([Delivery("d1")], [Comanda("c1")]);
        Assert.Empty(alerts);
    }

    [Fact]
    public void Detector_avisa_so_do_que_chegou_depois()
    {
        var detector = new NewOrderDetector();
        detector.Detect([Delivery("d1")], [Comanda("c1")]);

        var alerts = detector.Detect([Delivery("d1"), Delivery("d2")], [Comanda("c1"), Comanda("c2")]);

        Assert.Equal(["order:delivery:d2", "order:comanda:c2"], alerts.Select(a => a.Key).ToArray());
        Assert.Empty(detector.Detect([Delivery("d1"), Delivery("d2")], [Comanda("c1"), Comanda("c2")]));
    }

    [Fact]
    public void Detector_ignora_delivery_antigo_ou_nao_pendente()
    {
        var now = DateTimeOffset.Parse("2026-12-18T12:00:00-03:00");
        var detector = new NewOrderDetector(() => now);
        detector.Detect([], []);

        var old = Delivery("old", createdAt: now.AddHours(-2).ToUnixTimeMilliseconds());
        var done = Delivery("done", status: "entregue");
        var fresh = Delivery("fresh", createdAt: now.AddMinutes(-1).ToUnixTimeMilliseconds());

        var alerts = detector.Detect([old, done, fresh], []);
        Assert.Equal(["order:delivery:fresh"], alerts.Select(a => a.Key).ToArray());
    }

    [Fact]
    public void Detector_agrupa_rajada_em_um_aviso()
    {
        var detector = new NewOrderDetector();
        detector.Detect([], []);

        var burst = Enumerable.Range(0, NewOrderDetector.MaxIndividualAlerts + 1)
            .Select(i => Delivery($"d{i}"))
            .ToList();

        var alerts = detector.Detect(burst, []);
        var alert = Assert.Single(alerts);
        Assert.Contains((NewOrderDetector.MaxIndividualAlerts + 1).ToString(), alert.Message);
    }

    [Fact]
    public void Detector_reset_volta_a_memorizar_sem_avisar()
    {
        var detector = new NewOrderDetector();
        detector.Detect([], []);
        detector.Reset();

        Assert.Empty(detector.Detect([Delivery("d1")], []));
    }

    [Fact]
    public void Detector_trata_status_legado_pendente_como_pedido_novo()
    {
        var detector = new NewOrderDetector();
        detector.Detect([], []);

        var alerts = detector.Detect([Delivery("d1", status: "pendente")], []);
        Assert.Single(alerts);
    }

    [Fact]
    public void Detector_nao_avisa_de_pedido_que_so_mudou_de_status()
    {
        var detector = new NewOrderDetector();
        detector.Detect([Delivery("d1", status: "preparando")], []);

        Assert.Empty(detector.Detect([Delivery("d1", status: "pronto")], []));
    }

    private static DeliveryOrder Delivery(string id, string status = "preparando", long? createdAt = null) =>
        new() { Id = id, CustomerName = "Ana", Status = status, Total = 30m, CreatedAt = createdAt };

    private static Comanda Comanda(string id) =>
        new() { Id = id, ComandaNumber = 7, Status = "aberta", CustomerName = "Bia" };
}
