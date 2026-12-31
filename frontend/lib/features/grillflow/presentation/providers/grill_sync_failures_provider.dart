import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/offline/grill_sync_engine.dart';
import 'grill_pdv_provider.dart';

/// Situação da fila offline: o que o servidor recusou e o que ainda não subiu.
class GrillSyncFailures {
  const GrillSyncFailures({
    this.failed = const [],
    this.pending = const [],
    this.comandaNumbers = const {},
  });

  final List<Map<String, dynamic>> failed;
  final List<Map<String, dynamic>> pending;
  final Map<String, int> comandaNumbers;
}

final grillSyncFailuresProvider = StreamProvider.autoDispose<GrillSyncFailures>((ref) async* {
  var alive = true;
  ref.onDispose(() => alive = false);
  final db = await ref.watch(grillLocalDatabaseProvider.future);
  final orgSlug = await ref.watch(grillOrgSlugProvider.future);
  if (orgSlug == null) {
    yield const GrillSyncFailures();
    return;
  }
  while (alive) {
    final comandas = await db.getOpenComandas(orgSlug);
    yield GrillSyncFailures(
      failed: List<Map<String, dynamic>>.from(await db.failedOutbox(orgSlug)),
      pending: List<Map<String, dynamic>>.from(await db.pendingOutbox(orgSlug)),
      comandaNumbers: {
        for (final c in comandas)
          if (((c['comanda_number'] as num?)?.toInt() ?? 0) > 0)
            '${c['id']}': (c['comanda_number'] as num).toInt(),
      },
    );
    await Future<void>.delayed(const Duration(seconds: 3));
  }
});

const _actions = {
  'grill:openTable': 'Abrir mesa',
  'grill:placeOrder': 'Lançar pedido',
  'grill:removeOrderItem': 'Remover item',
  'grill:setTableWaiter': 'Trocar garçom',
  'grill:requestBill': 'Pedir a conta',
  'grill:cancelTable': 'Liberar mesa',
  'grill:closeTable': 'Fechar mesa',
  'grill:abrirCaixa': 'Abrir caixa',
  'grill:fecharCaixa': 'Fechar caixa',
  'grill:caixa:sangria': 'Sangria',
  'grill:caixa:suprimento': 'Suprimento',
  'grill:comandas:open': 'Abrir comanda',
  'grill:comandas:addItems': 'Lançar na comanda',
  'grill:comandas:close': 'Fechar comanda',
  'grill:printJobs:enqueue': 'Imprimir',
};

String grillOutboxAction(Map<String, dynamic> row) => _actions[row['path']] ?? '${row['path']}';

/// Mesa ou comanda e itens da operação, para o garçom reconhecer o que foi.
String grillOutboxDetail(Map<String, dynamic> row, Map<String, int> comandaNumbers) {
  final args = jsonDecode(row['args_json'] as String) as Map<String, dynamic>;
  final payload = args['payload'] as Map<String, dynamic>?;
  final table = args['tableNumber'] ?? payload?['tableNumber'];
  final comanda = comandaNumbers['${args['comandaId']}'];
  final items = (args['items'] as List<dynamic>? ?? [])
      .map((i) => '${(i as Map)['qtd'] ?? i['quantidade'] ?? 1}x ${i['nome']}')
      .join(', ');
  return [
    if (table != null) 'Mesa $table',
    if (comanda != null) 'Comanda $comanda',
    if (args['customerName'] != null) '${args['customerName']}',
    if (items.isNotEmpty) items,
    if (args['itemName'] != null) '${args['itemName']}',
    if (args['amount'] != null) 'R\$ ${args['amount']}',
  ].join(' · ');
}

String grillOutboxError(Map<String, dynamic> row) =>
    '${row['last_error'] ?? 'recusado'}'.replaceFirst('Exception: ', '');
