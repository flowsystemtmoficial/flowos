/// Modelo de dados de uma Mesa do salão GrillFlow
enum StatusMesa { livre, ocupada, fechando, agrupada }

class ItemComanda {
  final String? lineId;
  final String descricao;
  final int quantidade;
  final double valorUnitario;
  final String? imageUrl;

  const ItemComanda({
    this.lineId,
    required this.descricao,
    required this.quantidade,
    required this.valorUnitario,
    this.imageUrl,
  });

  double get subtotal => quantidade * valorUnitario;
}

class MesaModel {
  final int id;
  final int numero;
  final StatusMesa status;
  final double valorAtual;
  final List<ItemComanda> itens;
  final String? nomeCliente;
  final String? garcom;
  final DateTime? horaAbertura;

  const MesaModel({
    required this.id,
    required this.numero,
    required this.status,
    required this.valorAtual,
    this.itens = const [],
    this.nomeCliente,
    this.garcom,
    this.horaAbertura,
  });
}
