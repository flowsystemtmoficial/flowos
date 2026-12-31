/// Modelo de dados de uma Mesa do salão GrillFlow
enum StatusMesa { livre, ocupada, fechando, agrupada }

class ItemComanda {
  final String? lineId;
  final String descricao;
  final int quantidade;
  final double valorUnitario;
  final String? imageUrl;
  final String? observacao;
  /// Opções escolhidas no PDV (ponto, adicionais), já em texto.
  final String? opcoes;

  const ItemComanda({
    this.lineId,
    required this.descricao,
    required this.quantidade,
    required this.valorUnitario,
    this.imageUrl,
    this.observacao,
    this.opcoes,
  });

  double get subtotal => quantidade * valorUnitario;

  /// Mesmo formato do PDV: "700ml, Morango | sem leite".
  String? get notaCozinha {
    final parts = [opcoes, observacao].whereType<String>().where((p) => p.isNotEmpty);
    return parts.isEmpty ? null : parts.join(' | ');
  }
}

/// Um lançamento (rodada) na mesa — mapeia 1:1 com `grill_orders`.
class PedidoMesa {
  final String id;
  final DateTime createdAt;
  final String status;
  final List<ItemComanda> itens;

  const PedidoMesa({
    required this.id,
    required this.createdAt,
    required this.status,
    this.itens = const [],
  });

  double get total =>
      itens.fold<double>(0, (sum, i) => sum + i.subtotal);

  int get quantidadeItens =>
      itens.fold<int>(0, (sum, i) => sum + i.quantidade);
}

class MesaModel {
  final int id;
  final int numero;
  final StatusMesa status;
  final double valorAtual;
  final List<ItemComanda> itens;
  final List<PedidoMesa> pedidos;
  final String? nomeCliente;
  final String? garcom;
  final DateTime? horaAbertura;

  const MesaModel({
    required this.id,
    required this.numero,
    required this.status,
    required this.valorAtual,
    this.itens = const [],
    this.pedidos = const [],
    this.nomeCliente,
    this.garcom,
    this.horaAbertura,
  });
}
