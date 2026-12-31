import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../core/offline/grill_device_id.dart';
import '../../core/offline/grill_offline_mappers.dart';
import '../../core/offline/grill_offline_providers.dart';
import '../../core/offline/grill_sync_engine.dart';
import '../../../../core/network/convex_client.dart';
import '../../core/offline/grill_connectivity_service.dart';
import 'grill_pdv_provider.dart';

class ComandaModel {
  final String id;
  final int comandaNumber;
  final String status;
  final String? customerName;
  final double currentTotal;
  final String? openedBy;
  final int? tableNumber;

  const ComandaModel({
    required this.id,
    required this.comandaNumber,
    required this.status,
    this.customerName,
    required this.currentTotal,
    this.openedBy,
    this.tableNumber,
  });

  /// "Comanda 12 · João · Mesa 4". Sem número até o servidor confirmar: um provisório poderia mudar.
  String get title => [
        comandaNumber > 0 ? 'Comanda $comandaNumber' : 'Comanda nova',
        if (customerName?.trim().isNotEmpty ?? false) customerName!.trim(),
        if (tableNumber != null) 'Mesa $tableNumber',
      ].join(' · ');

  factory ComandaModel.fromMap(Map<String, dynamic> m) => ComandaModel(
        id: m['_id'] as String? ?? m['id'] as String? ?? '',
        comandaNumber: (m['comandaNumber'] as num?)?.toInt() ??
            (m['comanda_number'] as num?)?.toInt() ??
            0,
        status: m['status'] as String? ?? 'aberta',
        customerName: m['customerName'] as String? ?? m['customer_name'] as String?,
        // O servidor pode mandar o total como texto ("0.00").
        currentTotal: double.tryParse('${m['currentTotal'] ?? m['current_total']}') ?? 0,
        openedBy: m['openedBy'] as String? ?? m['opened_by'] as String?,
        tableNumber: (m['tableNumber'] as num?)?.toInt() ?? (m['table_number'] as num?)?.toInt(),
      );

  factory ComandaModel.fromLocalRow(Map<String, dynamic> row) => ComandaModel(
        id: row['id'] as String,
        comandaNumber: (row['comanda_number'] as num).toInt(),
        status: row['status'] as String,
        customerName: row['customer_name'] as String?,
        currentTotal: (row['current_total'] as num?)?.toDouble() ?? 0,
        openedBy: row['opened_by'] as String?,
        tableNumber: (row['table_number'] as num?)?.toInt(),
      );
}

class GrillComandasNotifier extends AutoDisposeAsyncNotifier<List<ComandaModel>> {
  Timer? _timer;

  @override
  Future<List<ComandaModel>> build() async {
    ref.watch(grillOfflineOrgBootstrapProvider);
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 3), (_) => ref.invalidateSelf());
    ref.onDispose(() => _timer?.cancel());
    return _fetchLocal();
  }

  Future<List<ComandaModel>> _fetchLocal() async {
    final orgSlug = await ref.read(grillOrgSlugProvider.future);
    if (orgSlug == null) return [];
    final db = await ref.read(grillLocalDatabaseProvider.future);
    final rows = await db.getOpenComandas(orgSlug);
    return rows.map(ComandaModel.fromLocalRow).toList();
  }

  Future<GrillOfflineRepository?> _repo() async {
    final orgSlug = await ref.read(grillOrgSlugProvider.future);
    if (orgSlug == null) return null;
    final db = await ref.read(grillLocalDatabaseProvider.future);
    final deviceId = await ref.read(grillDeviceIdProvider.future);
    final syncEngine = await ref.read(grillSyncEngineProvider.future);
    return GrillOfflineRepository(
      db: db,
      deviceId: deviceId,
      orgSlug: orgSlug,
      syncEngine: syncEngine,
    );
  }

  /// Mesas do salão para ligar a comanda (lista local, funciona sem rede).
  Future<List<int>> tableNumbers() async {
    final orgSlug = await ref.read(grillOrgSlugProvider.future);
    if (orgSlug == null) return [];
    final db = await ref.read(grillLocalDatabaseProvider.future);
    final rows = await db.getTables(orgSlug);
    return rows.map((r) => (r['table_number'] as num).toInt()).toList()..sort();
  }

  Future<ComandaModel> openComanda({String? customerName, String? customerId, int? tableNumber}) async {
    final orgSlug = await ref.read(grillOrgSlugProvider.future);
    if (orgSlug == null) throw Exception('Org não configurada');
    final db = await ref.read(grillLocalDatabaseProvider.future);
    final id = const Uuid().v4();
    await db.raw.insert('local_comandas', {
      'id': id,
      'org_slug': orgSlug,
      // 0 = ainda sem número; o servidor gera e o próximo pull traz.
      'comanda_number': 0,
      'status': 'aberta',
      'customer_name': customerName,
      'customer_id': customerId,
      'table_number': tableNumber,
      'current_total': 0,
      'opened_by': null,
      'orders_json': '[]',
      'updated_at': DateTime.now().toIso8601String(),
      'is_local_only': 1,
    });
    final repo = await _repo();
    await repo?.enqueue('grill:comandas:open', {
      if (customerName != null) 'customerName': customerName,
      if (customerId != null) 'customerId': customerId,
      if (tableNumber != null) 'tableNumber': tableNumber,
      'localComandaId': id,
    });
    ref.invalidateSelf();
    return ComandaModel(
      id: id,
      comandaNumber: 0,
      status: 'aberta',
      customerName: customerName,
      tableNumber: tableNumber,
      currentTotal: 0,
    );
  }

  Future<void> addItems(String comandaId, List<Map<String, dynamic>> items) async {
    final orgSlug = await ref.read(grillOrgSlugProvider.future);
    if (orgSlug == null) return;
    final db = await ref.read(grillLocalDatabaseProvider.future);
    final rows = await db.getOpenComandas(orgSlug);
    final row = rows.firstWhere((r) => r['id'] == comandaId);
    final enriched = enrichItemsWithLineIds(items);
    final orders = List<Map<String, dynamic>>.from(
      jsonDecode(row['orders_json'] as String? ?? '[]') as List,
    );
    orders.add({'items': enriched, 'status': 'preparando'});
    final addTotal = enriched.fold<double>(
      0,
      (s, i) => s + ((i['preco'] as num).toDouble() * (i['qtd'] as num).toInt()),
    );
    await db.raw.update(
      'local_comandas',
      {
        'orders_json': jsonEncode(orders),
        'current_total': ((row['current_total'] as num?)?.toDouble() ?? 0) + addTotal,
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [comandaId],
    );
    final repo = await _repo();
    await repo?.enqueue('grill:comandas:addItems', {
      'comandaId': comandaId,
      'items': enriched,
    });
    ref.invalidateSelf();
  }

  Future<Map<String, dynamic>> closeComanda({
    required String comandaId,
    String? paymentMethodId,
    String? paymentMethodName,
    String? paymentType,
    double serviceFee = 0,
    double discount = 0,
    bool isOnCredit = false,
    String? customerId,
  }) async {
    final repo = await _repo();
    await repo?.enqueue('grill:comandas:close', {
      'comandaId': comandaId,
      if (paymentMethodId != null) 'paymentMethodId': paymentMethodId,
      if (paymentMethodName != null) 'paymentMethodName': paymentMethodName,
      if (paymentType != null) 'paymentType': paymentType,
      'serviceFee': serviceFee,
      'discount': discount,
      'isOnCredit': isOnCredit,
      if (customerId != null) 'customerId': customerId,
    });
    final orgSlug = await ref.read(grillOrgSlugProvider.future);
    if (orgSlug != null) {
      final db = await ref.read(grillLocalDatabaseProvider.future);
      await db.raw.delete(
        'local_comandas',
        where: 'id = ? AND org_slug = ?',
        whereArgs: [comandaId, orgSlug],
      );
    }
    ref.invalidateSelf();
    return {'success': true};
  }

  Future<List<Map<String, dynamic>>> getOrders(String comandaId) async {
    final isOnline = ref.read(grillIsOnlineProvider).maybeWhen(data: (v) => v, orElse: () => true);
    if (isOnline) {
      try {
        final convex = ref.read(convexClientProvider);
        final result = await convex.query('grill:comandas:getOrders', {'comandaId': comandaId});
        final sent = (result as List<dynamic>? ?? []).cast<Map<String, dynamic>>();
        if (sent.isNotEmpty) return sent;
      } catch (_) {
        // sem resposta do servidor: mostra o que está guardado no aparelho
      }
    }
    final orgSlug = await ref.read(grillOrgSlugProvider.future);
    if (orgSlug == null) return [];
    final db = await ref.read(grillLocalDatabaseProvider.future);
    final rows = await db.getOpenComandas(orgSlug);
    final row = rows.where((r) => r['id'] == comandaId).toList();
    if (row.isEmpty) return [];
    final orders = jsonDecode(row.first['orders_json'] as String? ?? '[]') as List;
    return orders.cast<Map<String, dynamic>>();
  }
}

final grillComandasProvider =
    AutoDisposeAsyncNotifierProvider<GrillComandasNotifier, List<ComandaModel>>(
  GrillComandasNotifier.new,
);
