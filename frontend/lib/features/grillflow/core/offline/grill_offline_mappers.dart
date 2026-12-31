import 'dart:convert';

import 'package:uuid/uuid.dart';

import '../../../../core/utils/url_helper.dart';
import '../../data/models/mesa_model.dart';

String? itemImageUrl(dynamic raw) {
  if (raw == null) return null;
  final value = raw.toString().trim();
  if (value.isEmpty) return null;
  if (value.startsWith('asset:')) return value;
  final normalized = normalizeUrl(value);
  return normalized.isEmpty ? null : normalized;
}

StatusMesa parseTableStatus(String statusStr) {
  if (statusStr == 'ocupada') return StatusMesa.ocupada;
  if (statusStr == 'fechando') return StatusMesa.fechando;
  if (statusStr.startsWith('agrupada')) return StatusMesa.agrupada;
  return StatusMesa.livre;
}

List<ItemComanda> parseOrderItems(dynamic itemsRaw) {
  final items = itemsRaw is String ? jsonDecode(itemsRaw) : itemsRaw;
  if (items is! List) return const [];
  return items.map((item) {
    final map = Map<String, dynamic>.from(item as Map);
    final obs = (map['observacao'] ?? map['obs'])?.toString().trim();
    final rawOpcoes = map['opcoes'];
    final opcoes = rawOpcoes is List
        ? rawOpcoes
            .whereType<Map>()
            .map((o) => o['nome']?.toString().trim() ?? '')
            .where((n) => n.isNotEmpty)
            .join(', ')
        : '';
    return ItemComanda(
      lineId: map['lineId'] as String?,
      descricao: map['nome'] as String? ?? '',
      quantidade: (map['qtd'] as num?)?.toInt() ?? 1,
      valorUnitario: (map['preco'] as num?)?.toDouble() ?? 0,
      imageUrl: itemImageUrl(map['imageUrl']),
      observacao: (obs == null || obs.isEmpty) ? null : obs,
      opcoes: opcoes.isEmpty ? null : opcoes,
    );
  }).toList();
}

PedidoMesa? parsePedidoFromLocalOrder(Map<String, dynamic> order) {
  final id = order['id']?.toString();
  if (id == null || id.isEmpty) return null;
  final createdAtStr = order['created_at'] as String?;
  final createdAt = createdAtStr != null
      ? DateTime.tryParse(createdAtStr) ?? DateTime.now()
      : DateTime.now();
  return PedidoMesa(
    id: id,
    createdAt: createdAt,
    status: order['status'] as String? ?? 'preparando',
    itens: parseOrderItems(order['items_json']),
  );
}

List<MesaModel> buildMesasFromLocal({
  required List<Map<String, dynamic>> tables,
  required List<Map<String, dynamic>> orders,
  required int tableCount,
  List<int> tableNumbers = const [],
}) {
  final pedidosPorMesa = <int, List<PedidoMesa>>{};
  final horaAberturaPorMesa = <int, DateTime>{};

  for (final order in orders) {
    final tableNum = (order['table_number'] as num?)?.toInt();
    if (tableNum == null) continue;
    final pedido = parsePedidoFromLocalOrder(order);
    // Pedido que ficou sem itens após remoção não vira "Pedido R$ 0,00".
    if (pedido == null || pedido.itens.isEmpty) continue;

    pedidosPorMesa.putIfAbsent(tableNum, () => []).add(pedido);

    if (!horaAberturaPorMesa.containsKey(tableNum) ||
        pedido.createdAt.isBefore(horaAberturaPorMesa[tableNum]!)) {
      horaAberturaPorMesa[tableNum] = pedido.createdAt;
    }
  }

  for (final list in pedidosPorMesa.values) {
    list.sort((a, b) => a.createdAt.compareTo(b.createdAt));
  }

  final mesasParsed = tables.map((t) {
    final tNum = (t['table_number'] as num).toInt();
    final pedidos = pedidosPorMesa[tNum] ?? const <PedidoMesa>[];
    final itens = pedidos.expand((p) => p.itens).toList();
    final totalFromItems = itens.fold<double>(
      0,
      (sum, i) => sum + (i.valorUnitario * i.quantidade),
    );
    final storedTotal = (t['current_total'] as num?)?.toDouble() ?? 0;
    final valorAtual = itens.isNotEmpty ? totalFromItems : storedTotal;
    return MesaModel(
      id: tNum,
      numero: tNum,
      status: parseTableStatus(t['status'] as String? ?? 'livre'),
      valorAtual: valorAtual,
      itens: itens,
      pedidos: pedidos,
      horaAbertura: horaAberturaPorMesa[tNum],
      nomeCliente: 'Mesa $tNum',
      garcom: t['waiter_name'] as String?,
    );
  }).toList();

  final mesasMap = {for (final m in mesasParsed) m.numero: m};
  // Mesma regra do PDV: a lista da casa (ou 1..N) e, depois, mesa ocupada fora dela.
  final layout = tableNumbers.isNotEmpty
      ? List<int>.of(tableNumbers)
      : List<int>.generate(tableCount, (i) => i + 1);
  for (final numero in mesasMap.keys.toList()..sort()) {
    final ocupada = mesasMap[numero]!.status != StatusMesa.livre || pedidosPorMesa.containsKey(numero);
    if (ocupada && !layout.contains(numero)) layout.add(numero);
  }

  return [
    for (final numero in layout)
      mesasMap[numero] ??
          MesaModel(
            id: numero,
            numero: numero,
            status: StatusMesa.livre,
            valorAtual: 0,
          ),
  ];
}

List<Map<String, dynamic>> enrichItemsWithLineIds(List<Map<String, dynamic>> items) {
  return items.map((item) {
    final copy = Map<String, dynamic>.from(item);
    copy['lineId'] ??= const Uuid().v4();
    return copy;
  }).toList();
}

List<Map<String, dynamic>> kitchenLinesFromItems(List<Map<String, dynamic>> items) {
  return items
      .map((i) => {
            'name': (i['nome'] ?? i['name'] ?? '').toString(),
            'qty': ((i['qtd'] ?? i['quantidade'] ?? 1) as num).round(),
            if ((i['observacao'] ?? i['obs']) != null &&
                (i['observacao'] ?? i['obs']).toString().trim().isNotEmpty)
              'obs': (i['observacao'] ?? i['obs']).toString().trim(),
          })
      .where((l) => (l['name'] as String).isNotEmpty)
      .toList();
}

List<Map<String, dynamic>> kitchenLinesFromPedido(PedidoMesa pedido) {
  return pedido.itens
      .map((i) => {
            'name': i.descricao,
            'qty': i.quantidade,
            if (i.notaCozinha != null) 'obs': i.notaCozinha,
          })
      .where((l) => (l['name'] as String).isNotEmpty)
      .toList();
}
