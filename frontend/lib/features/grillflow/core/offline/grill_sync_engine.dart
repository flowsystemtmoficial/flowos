import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/auth/auth_service.dart';
import '../../../../core/network/convex_client.dart';
import 'grill_connectivity_service.dart';
import 'grill_device_id.dart';
import 'grill_local_database.dart';
import 'grill_offline_mappers.dart';

class GrillSyncEngine {
  GrillSyncEngine({
    required this.db,
    required this.convex,
    required this.connectivity,
    required this.deviceId,
  });

  final GrillLocalDatabase db;
  final ConvexClient convex;
  final GrillConnectivityService connectivity;
  final String deviceId;

  Timer? _syncTimer;
  bool _syncing = false;
  String? _orgSlug;

  void start(String orgSlug) {
    _orgSlug = orgSlug;
    _syncTimer?.cancel();
    _syncTimer = Timer.periodic(const Duration(seconds: 5), (_) => syncNow());
    unawaited(syncNow());
  }

  void stop() {
    _syncTimer?.cancel();
    _syncTimer = null;
    _orgSlug = null;
  }

  Future<void> syncNow() async {
    // Sem login (depois de sair) não há o que sincronizar: só geraria 401.
    if (_orgSlug == null || _syncing || AuthNotifier.currentToken == null) return;
    if (!await connectivity.checkNow()) return;
    _syncing = true;
    try {
      await _pushOutbox(_orgSlug!);
      await _pullRemote(_orgSlug!);
    } catch (e, st) {
      debugPrint('[GrillSyncEngine] sync error: $e\n$st');
    } finally {
      _syncing = false;
    }
  }

  Future<void> seedFromServer(String orgSlug) async {
    _orgSlug = orgSlug;
    if (!await connectivity.checkNow()) return;
    await _pullRemote(orgSlug);
  }

  Future<void> _pushOutbox(String orgSlug) async {
    final pending = await db.pendingOutbox(orgSlug);
    if (pending.isEmpty) return;

    final mutations = pending.map((row) {
      final args = jsonDecode(row['args_json'] as String) as Map<String, dynamic>;
      return {
        'clientMutationId': row['client_mutation_id'],
        'path': row['path'],
        'args': args,
        'createdAt': row['created_at'],
      };
    }).toList();

    try {
      final result = await convex.mutation('grill:sync:push', {
        'deviceId': deviceId,
        'mutations': mutations,
      });
      if (result is Map) {
        final applied = result['applied'] as List<dynamic>? ?? [];
        for (final item in applied) {
          final id = (item as Map)['clientMutationId'] as String?;
          if (id != null) await db.markOutboxSynced(id);
        }
        final rejected = result['rejected'] as List<dynamic>? ?? [];
        for (final item in rejected) {
          final id = (item as Map)['clientMutationId'] as String?;
          final error = item['error'] as String? ?? 'rejected';
          if (id != null) await db.markOutboxFailed(id, error);
        }
        return;
      }
    } catch (_) {
      // fallback: push one-by-one
    }

    for (final row in pending) {
      final mutationId = row['client_mutation_id'] as String;
      final path = row['path'] as String;
      final args = jsonDecode(row['args_json'] as String) as Map<String, dynamic>;
      try {
        final payload = Map<String, dynamic>.from(args)
          ..['clientMutationId'] = mutationId
          ..['deviceId'] = deviceId;
        await convex.mutation(path, payload);
        await db.markOutboxSynced(mutationId);
      } catch (e) {
        // Token vencido: o pedido segue pendente e vai no próximo ciclo, já renovado.
        if (!e.toString().contains('Erro HTTP: 401')) {
          await db.markOutboxFailed(mutationId, e.toString());
        }
        break;
      }
    }
  }

  Future<void> _pullRemote(String orgSlug) async {
    // Full pull always: incremental `since` skipped table updates across
    // devices (card total stale while comanda items refreshed).
    dynamic result;
    try {
      result = await convex.query('grill:sync:pull', {
        'deviceId': deviceId,
      });
    } catch (e) {
      // Token recusado: o caminho antigo levaria o mesmo 401.
      if (e.toString().contains('Erro HTTP: 401')) rethrow;
      await _pullLegacy(orgSlug);
      return;
    }

    if (result == null) {
      await _pullLegacy(orgSlug);
      return;
    }

    final map = Map<String, dynamic>.from(result as Map);
    final tables = (map['tables'] as List<dynamic>? ?? [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    final comandas = (map['comandas'] as List<dynamic>? ?? [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();

    await db.replaceTablesFromServer(orgSlug, tables);
    if (map.containsKey('orders')) {
      final orders = (map['orders'] as List<dynamic>? ?? [])
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
      await db.replaceOrdersFromServer(orgSlug, orders);
    } else {
      await db.replaceOrdersFromServer(orgSlug, const []);
    }
    await db.replaceComandasFromServer(orgSlug, comandas);

    await _applyPulledCaixa(orgSlug, map['caixa']);
    if (map['menu'] != null) {
      await db.setCache(orgSlug, 'menu', map['menu']);
    }
    if (map['config'] != null) {
      await db.setCache(orgSlug, 'config', map['config']);
    }
    if (map['customers'] != null) {
      await db.setCache(orgSlug, 'customers', map['customers']);
    }
    if (map['delivery'] != null) {
      await db.setCache(orgSlug, 'delivery', map['delivery']);
    }
    if (map['employees'] != null) {
      await db.setCache(orgSlug, 'employees', map['employees']);
    }
    if (map['reports'] != null) {
      await db.setCache(orgSlug, 'reports', {
        'data': map['reports'],
        'cachedAt': DateTime.now().toIso8601String(),
      });
    }

    final conflicts = map['conflicts'] as List<dynamic>? ?? [];
    for (final c in conflicts) {
      final conflict = Map<String, dynamic>.from(c as Map);
      await db.insertConflict(
        orgSlug: orgSlug,
        entityType: conflict['entityType'] as String? ?? 'table',
        entityId: conflict['entityId'] as String? ?? '',
        local: Map<String, dynamic>.from(conflict['local'] as Map? ?? {}),
        server: Map<String, dynamic>.from(conflict['server'] as Map? ?? {}),
      );
    }

    await db.setSyncCursor(
      orgSlug,
      deviceId,
      cursor: map['cursor'] as String?,
      pullAt: DateTime.now(),
    );
  }

  Future<void> _applyPulledCaixa(String orgSlug, dynamic caixaRaw) async {
    final pending = await db.pendingOutbox(orgSlug);
    final opening = pending.any((row) => row['path'] == 'grill:abrirCaixa');
    if (caixaRaw != null) {
      await db.upsertCaixa(orgSlug, Map<String, dynamic>.from(caixaRaw as Map));
      return;
    }
    if (!opening) {
      await db.upsertCaixa(orgSlug, null);
    }
  }

  Future<void> _pullLegacy(String orgSlug) async {
    final tablesResult =
        await convex.query('grill:getTables', <String, dynamic>{});
    final ordersResult =
        await convex.query('grill:getActiveOrders', <String, dynamic>{});
    final caixaResult = await convex.query('grill:getCaixa', <String, dynamic>{});

    final tables = (tablesResult as List<dynamic>? ?? [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    final orders = (ordersResult as List<dynamic>? ?? [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();

    if (tables.isNotEmpty) await db.replaceTablesFromServer(orgSlug, tables);
    await db.replaceOrdersFromServer(orgSlug, orders);
    await _applyPulledCaixa(orgSlug, caixaResult);

    try {
      final menu = await convex.query('grill:getMenuItems', <String, dynamic>{});
      await db.setCache(orgSlug, 'menu', menu);
    } catch (_) {}
    try {
      final config = await convex.query('grill:config:get', <String, dynamic>{});
      await db.setCache(orgSlug, 'config', config);
    } catch (_) {}
    try {
      final comandas = await convex.query('grill:comandas:list', <String, dynamic>{});
      final list = (comandas as List<dynamic>? ?? [])
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
      await db.replaceComandasFromServer(orgSlug, list);
    } catch (_) {}

    await db.setSyncCursor(orgSlug, deviceId, pullAt: DateTime.now());
  }
}

final grillLocalDatabaseProvider = FutureProvider<GrillLocalDatabase>((ref) async {
  return GrillLocalDatabase.open();
});

final grillSyncEngineProvider = FutureProvider<GrillSyncEngine?>((ref) async {
  final db = await ref.watch(grillLocalDatabaseProvider.future);
  final deviceId = await ref.watch(grillDeviceIdProvider.future);
  final connectivity = ref.watch(grillConnectivityServiceProvider);
  final convex = ref.watch(convexClientProvider);
  return GrillSyncEngine(
    db: db,
    convex: convex,
    connectivity: connectivity,
    deviceId: deviceId,
  );
});

final grillPendingSyncCountProvider = StreamProvider<int>((ref) async* {
  final db = await ref.watch(grillLocalDatabaseProvider.future);
  final orgSlug = await ref.watch(grillOrgSlugForOfflineProvider.future);
  if (orgSlug == null) {
    yield 0;
    return;
  }
  yield* db.watchPendingOutboxCount(orgSlug);
});

/// Resolved org slug for offline layer (includes cached fallback).
final grillOrgSlugForOfflineProvider = FutureProvider<String?>((ref) async {
  final db = await ref.watch(grillLocalDatabaseProvider.future);
  final cached = await db.getCache('_global', 'org_slug');
  if (cached is String && cached.isNotEmpty) return cached;
  return null;
});

Future<void> cacheOrgSlugForOffline(GrillLocalDatabase db, String orgSlug) async {
  await db.setCache('_global', 'org_slug', orgSlug);
}

/// Enqueue mutation + apply optimistic local change.
class GrillOfflineRepository {
  GrillOfflineRepository({
    required this.db,
    required this.deviceId,
    required this.orgSlug,
    this.syncEngine,
  });

  final GrillLocalDatabase db;
  final String deviceId;
  final String orgSlug;
  final GrillSyncEngine? syncEngine;

  Future<String> enqueue(String path, Map<String, dynamic> args) async {
    final id = const Uuid().v4();
    await db.enqueueOutbox(
      clientMutationId: id,
      orgSlug: orgSlug,
      deviceId: deviceId,
      path: path,
      args: args,
    );
    await _applyOptimistic(path, args);
    unawaited(syncEngine?.syncNow());
    return id;
  }

  Future<void> _applyOptimistic(String path, Map<String, dynamic> args) async {
    switch (path) {
      case 'grill:openTable':
        await db.upsertTable(orgSlug, {
          'tableNumber': args['tableNumber'],
          'status': 'ocupada',
          'currentTotal': 0,
          'waiterName': args['waiterName'],
        });
        break;
      case 'grill:placeOrder':
        final items = enrichItemsWithLineIds(
          (args['items'] as List<dynamic>)
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList(),
        );
        final total = items.fold<double>(
          0,
          (s, i) => s + ((i['preco'] as num).toDouble() * (i['qtd'] as num).toInt()),
        );
        final tableNumber = args['tableNumber'] as int;
        await db.raw.insert('local_orders', {
          'id': const Uuid().v4(),
          'org_slug': orgSlug,
          'table_number': tableNumber,
          'items_json': jsonEncode(items),
          'status': 'preparando',
          'created_at': DateTime.now().toIso8601String(),
          'is_local_only': 1,
        });
        final tables = await db.getTables(orgSlug);
        final existing = tables.where((t) => t['table_number'] == tableNumber).toList();
        final current = existing.isEmpty
            ? 0.0
            : (existing.first['current_total'] as num?)?.toDouble() ?? 0;
        await db.upsertTable(orgSlug, {
          'tableNumber': tableNumber,
          'status': 'ocupada',
          'currentTotal': current + total,
          'waiterName': existing.isEmpty ? null : existing.first['waiter_name'],
        });
        break;
      case 'grill:requestBill':
        await db.upsertTable(orgSlug, {
          'tableNumber': args['tableNumber'],
          'status': 'fechando',
        });
        break;
      case 'grill:closeTable':
        final tableNumber = args['tableNumber'] as int;
        await db.raw.delete(
          'local_orders',
          where: 'org_slug = ? AND table_number = ?',
          whereArgs: [orgSlug, tableNumber],
        );
        await db.upsertTable(orgSlug, {
          'tableNumber': tableNumber,
          'status': 'livre',
          'currentTotal': 0,
          'waiterName': null,
        });
        break;
      case 'grill:removeOrderItem':
        await _removeItemOptimistic(args);
        break;
      case 'grill:abrirCaixa':
        await db.upsertCaixa(orgSlug, {
          'id': const Uuid().v4(),
          'status': 'aberto',
          'openedBy': args['openedBy'],
          'initialBalance': args['initialBalance'] ?? 0,
          'currentBalance': args['initialBalance'] ?? 0,
          'openedAt': DateTime.now().millisecondsSinceEpoch,
        });
        break;
      case 'grill:fecharCaixa':
        await db.upsertCaixa(orgSlug, null);
        break;
      default:
        break;
    }
  }

  Future<void> _removeItemOptimistic(Map<String, dynamic> args) async {
    final tableNumber = args['tableNumber'] as int;
    final lineId = args['lineId'] as String?;
    final itemName = args['itemName'] as String?;
    final itemPrice = (args['itemPrice'] as num?)?.toDouble() ?? 0;
    final orders = await db.getActiveOrders(orgSlug);
    for (final order in orders.where((o) => o['table_number'] == tableNumber)) {
      final items = List<Map<String, dynamic>>.from(
        jsonDecode(order['items_json'] as String) as List,
      );
      // O lineId vale mais que o nome: o mesmo produto pode estar em várias linhas.
      var index = lineId == null ? -1 : items.indexWhere((item) => item['lineId'] == lineId);
      if (index == -1 && itemName != null) {
        index = items.indexWhere((item) => item['nome'] == itemName);
      }
      if (index != -1) {
        final qty = ((items[index]['qtd'] ?? items[index]['quantidade']) as num?)?.toInt() ?? 1;
        if (qty > 1) {
          items[index]['qtd'] = qty - 1;
          items[index]['quantidade'] = qty - 1;
        } else {
          items.removeAt(index);
        }
        await db.raw.update(
          'local_orders',
          {'items_json': jsonEncode(items)},
          where: 'id = ?',
          whereArgs: [order['id']],
        );
        final tables = await db.getTables(orgSlug);
        final row = tables.firstWhere((t) => t['table_number'] == tableNumber);
        final current = (row['current_total'] as num?)?.toDouble() ?? 0;
        await db.upsertTable(orgSlug, {
          'tableNumber': tableNumber,
          'status': row['status'],
          'currentTotal': (current - itemPrice).clamp(0, double.infinity),
          'waiterName': row['waiter_name'],
        });
        break;
      }
    }
  }
}

final grillOfflineRepositoryProvider = FutureProvider<GrillOfflineRepository?>((ref) async {
  final db = await ref.watch(grillLocalDatabaseProvider.future);
  final deviceId = await ref.watch(grillDeviceIdProvider.future);
  final syncEngine = await ref.watch(grillSyncEngineProvider.future);
  final orgSlug = await ref.watch(grillOrgSlugForOfflineProvider.future);
  if (orgSlug == null) return null;
  return GrillOfflineRepository(
    db: db,
    deviceId: deviceId,
    orgSlug: orgSlug,
    syncEngine: syncEngine,
  );
});
