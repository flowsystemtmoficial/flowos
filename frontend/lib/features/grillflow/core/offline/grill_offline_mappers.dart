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
    return ItemComanda(
      lineId: map['lineId'] as String?,
      descricao: map['nome'] as String? ?? '',
      quantidade: (map['qtd'] as num?)?.toInt() ?? 1,
      valorUnitario: (map['preco'] as num?)?.toDouble() ?? 0,
      imageUrl: itemImageUrl(map['imageUrl']),
    );
  }).toList();
}

List<MesaModel> buildMesasFromLocal({
  required List<Map<String, dynamic>> tables,
  required List<Map<String, dynamic>> orders,
  required int tableCount,
}) {
  final itensPorMesa = <int, List<ItemComanda>>{};
  final horaAberturaPorMesa = <int, DateTime>{};

  for (final order in orders) {
    final tableNum = (order['table_number'] as num?)?.toInt();
    if (tableNum == null) continue;
    itensPorMesa.putIfAbsent(tableNum, () => []);
    final items = parseOrderItems(order['items_json']);
    itensPorMesa[tableNum]!.addAll(items);

    final createdAtStr = order['created_at'] as String?;
    if (createdAtStr != null) {
      final createdAt = DateTime.tryParse(createdAtStr);
      if (createdAt != null) {
        if (!horaAberturaPorMesa.containsKey(tableNum) ||
            createdAt.isBefore(horaAberturaPorMesa[tableNum]!)) {
          horaAberturaPorMesa[tableNum] = createdAt;
        }
      }
    }
  }

  final mesasParsed = tables.map((t) {
    final tNum = (t['table_number'] as num).toInt();
    final itens = itensPorMesa[tNum] ?? const <ItemComanda>[];
    final totalFromItems = itens.fold<double>(
      0,
      (sum, i) => sum + (i.valorUnitario * i.quantidade),
    );
    final storedTotal = (t['current_total'] as num?)?.toDouble() ?? 0;
    // Items are source of truth when present (avoids card vs panel mismatch).
    final valorAtual = itens.isNotEmpty ? totalFromItems : storedTotal;
    return MesaModel(
      id: tNum,
      numero: tNum,
      status: parseTableStatus(t['status'] as String? ?? 'livre'),
      valorAtual: valorAtual,
      itens: itens,
      horaAbertura: horaAberturaPorMesa[tNum],
      nomeCliente: 'Mesa $tNum',
      garcom: t['waiter_name'] as String?,
    );
  }).toList();

  final mesasMap = {for (final m in mesasParsed) m.numero: m};
  return List.generate(tableCount, (i) {
    final numero = i + 1;
    return mesasMap[numero] ??
        MesaModel(
          id: numero,
          numero: numero,
          status: StatusMesa.livre,
          valorAtual: 0,
        );
  });
}

List<Map<String, dynamic>> enrichItemsWithLineIds(List<Map<String, dynamic>> items) {
  return items.map((item) {
    final copy = Map<String, dynamic>.from(item);
    copy['lineId'] ??= const Uuid().v4();
    return copy;
  }).toList();
}