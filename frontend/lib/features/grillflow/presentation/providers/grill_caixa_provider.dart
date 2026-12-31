import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/auth/auth_service.dart';
import '../../../../core/network/convex_client.dart';
import '../../core/offline/grill_connectivity_service.dart';
import '../../core/offline/grill_device_id.dart';
import '../../core/offline/grill_offline_providers.dart';
import '../../core/offline/grill_sync_engine.dart';
import '../../data/models/caixa_model.dart';
import 'grill_pdv_provider.dart';

final grillCaixaProvider = AutoDisposeAsyncNotifierProvider<GrillCaixaNotifier, CaixaModel?>(
  GrillCaixaNotifier.new,
);

class GrillCaixaNotifier extends AutoDisposeAsyncNotifier<CaixaModel?> {
  Timer? _timer;

  @override
  Future<CaixaModel?> build() async {
    ref.watch(grillOfflineOrgBootstrapProvider);
    final orgSlug = await ref.read(grillOrgSlugProvider.future);
    if (orgSlug == null) return null;

    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) => _refreshQuiet());
    ref.onDispose(() {
      _timer?.cancel();
      _timer = null;
    });

    return _load(orgSlug);
  }

  Future<void> _refreshQuiet() async {
    // Sem login (depois de sair) a consulta só geraria 401.
    if (AuthNotifier.currentToken == null) return;
    final orgSlug = await ref.read(grillOrgSlugProvider.future);
    if (orgSlug == null) return;
    try {
      state = AsyncData(await _load(orgSlug));
    } catch (_) {}
  }

  Future<CaixaModel?> _load(String orgSlug) async {
    final db = await ref.read(grillLocalDatabaseProvider.future);
    final isOnline = ref.read(grillConnectivityServiceProvider).isOnline;

    if (isOnline) {
      try {
        final convex = ref.read(convexClientProvider);
        final result = await convex.query('grill:getCaixa', <String, dynamic>{});
        if (result != null) {
          final map = Map<String, dynamic>.from(result as Map);
          await db.upsertCaixa(orgSlug, map);
          return CaixaModel.fromJson(map);
        }
        final pending = await db.pendingOutbox(orgSlug);
        final opening = pending.any((row) => row['path'] == 'grill:abrirCaixa');
        if (!opening) {
          await db.upsertCaixa(orgSlug, null);
          return null;
        }
      } catch (_) {}
    }

    final row = await db.getOpenCaixa(orgSlug);
    if (row == null) return null;
    return CaixaModel.fromJson(_mapCaixaRow(row));
  }

  Map<String, dynamic> _mapCaixaRow(Map<String, dynamic> row) {
    return {
      '_id': row['id'],
      'id': row['id'],
      'status': row['status'],
      'openedBy': row['opened_by'],
      'initialBalance': row['initial_balance'],
      'currentBalance': row['current_balance'],
      'openedAt': row['opened_at'] != null
          ? DateTime.tryParse(row['opened_at'] as String)?.millisecondsSinceEpoch
          : null,
    };
  }

  Future<GrillOfflineRepository?> _repo(String orgSlug) async {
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

  Future<void> abrirCaixa(String openedBy, double initialBalance) async {
    final orgSlug = await ref.read(grillOrgSlugProvider.future);
    if (orgSlug == null) return;
    final repo = await _repo(orgSlug);
    await repo?.enqueue('grill:abrirCaixa', {
      'openedBy': openedBy,
      'initialBalance': initialBalance,
    });
    ref.invalidate(grillCaixaHistoryProvider);
    ref.invalidateSelf();
  }

  Future<void> fecharCaixa(String caixaId) async {
    final orgSlug = await ref.read(grillOrgSlugProvider.future);
    if (orgSlug == null) return;
    final repo = await _repo(orgSlug);
    await repo?.enqueue('grill:fecharCaixa', {'id': caixaId});
    ref.invalidate(grillCaixaHistoryProvider);
    ref.invalidateSelf();
  }

  Future<void> sangria(double amount, {String? description}) async {
    final orgSlug = await ref.read(grillOrgSlugProvider.future);
    if (orgSlug == null) return;
    final repo = await _repo(orgSlug);
    await repo?.enqueue('grill:caixa:sangria', {
      'amount': amount,
      if (description != null) 'description': description,
    });
    ref.invalidateSelf();
  }

  Future<void> suprimento(double amount, {String? description}) async {
    final orgSlug = await ref.read(grillOrgSlugProvider.future);
    if (orgSlug == null) return;
    final repo = await _repo(orgSlug);
    await repo?.enqueue('grill:caixa:suprimento', {
      'amount': amount,
      if (description != null) 'description': description,
    });
    ref.invalidateSelf();
  }
}

final grillCaixaMovementsProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  ref.watch(grillOfflineOrgBootstrapProvider);
  final isOnline = ref.read(grillConnectivityServiceProvider).isOnline;
  final orgSlug = await ref.read(grillOrgSlugProvider.future);
  if (orgSlug == null) return [];

  if (!isOnline) {
    final db = await ref.read(grillLocalDatabaseProvider.future);
    final cached = await db.getCache(orgSlug, 'caixa_movements');
    return (cached as List<dynamic>? ?? []).cast<Map<String, dynamic>>();
  }

  final convex = ref.read(convexClientProvider);
  final result = await convex.query('grill:caixa:movements', <String, dynamic>{});
  final list = (result as List<dynamic>? ?? []).cast<Map<String, dynamic>>();
  final db = await ref.read(grillLocalDatabaseProvider.future);
  await db.setCache(orgSlug, 'caixa_movements', list);
  return list;
});

final grillCaixaHistoryProvider = FutureProvider<List<CaixaModel>>((ref) async {
  ref.watch(grillOfflineOrgBootstrapProvider);
  final isOnline = ref.read(grillConnectivityServiceProvider).isOnline;
  final orgSlug = await ref.read(grillOrgSlugProvider.future);
  if (orgSlug == null) return [];

  if (!isOnline) {
    final db = await ref.read(grillLocalDatabaseProvider.future);
    final cached = await db.getCache(orgSlug, 'caixa_history');
    return (cached as List<dynamic>? ?? [])
        .map((row) => CaixaModel.fromJson(Map<String, dynamic>.from(row as Map)))
        .toList();
  }

  final convex = ref.read(convexClientProvider);
  final result = await convex.query('grill:caixa:history', <String, dynamic>{});
  final list = (result as List<dynamic>? ?? [])
      .map((row) => CaixaModel.fromJson(Map<String, dynamic>.from(row as Map)))
      .toList();
  final db = await ref.read(grillLocalDatabaseProvider.future);
  await db.setCache(orgSlug, 'caixa_history', result);
  return list;
});
