import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/network/convex_client.dart';
import '../../../../core/providers/settings_provider.dart';
import '../../core/offline/grill_device_id.dart';
import '../../core/offline/grill_offline_mappers.dart';
import '../../core/offline/grill_offline_providers.dart';
import '../../core/offline/grill_sync_engine.dart';
import '../../data/models/mesa_model.dart';

final grillOrgSlugProvider = FutureProvider<String?>((ref) async {
  // Prefer JWT/server org over dart-define WL slug (ex: build `bragas` vs
  // banco `braga`) so local SQLite and pull stay on the same key as the API.
  try {
    final convex = ref.read(convexClientProvider);
    final ctx = await convex.query('grill:getUserContext', <String, dynamic>{});
    if (ctx != null) {
      final org = ctx['organization'] as Map<String, dynamic>?;
      final orgSlug = org?['slug'] as String?;
      final resolved = (orgSlug != null && orgSlug.isNotEmpty)
          ? orgSlug
          : ctx['orgSlug'] as String?;
      if (resolved != null && resolved.isNotEmpty) {
        final db = await ref.read(grillLocalDatabaseProvider.future);
        await cacheOrgSlugForOffline(db, resolved);
        return resolved;
      }
    }
  } catch (_) {}

  final config = ref.read(appConfigProvider);
  if (config.orgSlug != null &&
      config.orgSlug!.isNotEmpty &&
      config.orgSlug != 'grillflow') {
    final db = await ref.read(grillLocalDatabaseProvider.future);
    await cacheOrgSlugForOffline(db, config.orgSlug!);
    return config.orgSlug;
  }

  return ref.read(grillOrgSlugForOfflineProvider.future);
});

class GrillPdvState {
  final List<MesaModel> mesas;
  final int? mesaSelecionadaId;

  const GrillPdvState({
    required this.mesas,
    required this.mesaSelecionadaId,
  });

  MesaModel? get mesaSelecionada {
    if (mesaSelecionadaId == null) return null;
    for (final m in mesas) {
      if (m.id == mesaSelecionadaId) return m;
    }
    return mesas.isEmpty ? null : mesas.first;
  }

  double get faturamentoDia => mesas.fold(0.0, (sum, m) => sum + m.valorAtual);
  int get mesasOcupadas => mesas.where((m) => m.status != StatusMesa.livre).length;
  int get mesasFechando => mesas.where((m) => m.status == StatusMesa.fechando).length;

  GrillPdvState copyWith({
    List<MesaModel>? mesas,
    int? mesaSelecionadaId,
    bool clearSelection = false,
  }) {
    return GrillPdvState(
      mesas: mesas ?? this.mesas,
      mesaSelecionadaId: clearSelection ? null : (mesaSelecionadaId ?? this.mesaSelecionadaId),
    );
  }
}

class GrillPdvNotifier extends AutoDisposeAsyncNotifier<GrillPdvState> {
  Timer? _refreshTimer;
  int? _mesaSelecionadaId;
  String? _orgSlug;

  @override
  Future<GrillPdvState> build() async {
    ref.watch(grillOfflineOrgBootstrapProvider);
    _orgSlug = await ref.read(grillOrgSlugProvider.future);

    _refreshTimer?.cancel();
    _refreshTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      unawaited(_refreshQuiet());
    });
    ref.onDispose(() {
      _refreshTimer?.cancel();
      _refreshTimer = null;
    });

    return _loadLocalState();
  }

  Future<void> _refreshQuiet() async {
    try {
      final engine = await ref.read(grillSyncEngineProvider.future);
      await engine?.syncNow();
      _orgSlug = await ref.read(grillOrgSlugProvider.future);
      state = AsyncData(await _loadLocalState());
    } catch (_) {}
  }

  Future<GrillPdvState> _loadLocalState() async {
    if (_orgSlug == null) {
      return GrillPdvState(mesas: const [], mesaSelecionadaId: _mesaSelecionadaId);
    }

    final db = await ref.read(grillLocalDatabaseProvider.future);
    final settings = await ref.read(settingsProvider.future);
    final tables = await db.getTables(_orgSlug!);
    final orders = await db.getActiveOrders(_orgSlug!);

    final mesas = buildMesasFromLocal(
      tables: tables,
      orders: orders,
      tableCount: settings.tableCount,
    );

    return GrillPdvState(mesas: mesas, mesaSelecionadaId: _mesaSelecionadaId);
  }

  Future<GrillOfflineRepository?> _repo() async {
    if (_orgSlug == null) return null;
    final db = await ref.read(grillLocalDatabaseProvider.future);
    final deviceId = await ref.read(grillDeviceIdProvider.future);
    final syncEngine = await ref.read(grillSyncEngineProvider.future);
    return GrillOfflineRepository(
      db: db,
      deviceId: deviceId,
      orgSlug: _orgSlug!,
      syncEngine: syncEngine,
    );
  }

  void selecionarMesa(int id) {
    _mesaSelecionadaId = id;
    if (state is AsyncData) {
      state = AsyncValue.data(state.value!.copyWith(mesaSelecionadaId: id));
    }
  }

  void deselecionarMesa() {
    _mesaSelecionadaId = null;
    if (state is AsyncData) {
      state = AsyncValue.data(state.value!.copyWith(clearSelection: true));
    }
  }

  Future<void> _mutate(String path, Map<String, dynamic> args) async {
    final repo = await _repo();
    if (repo == null) throw Exception('Organização não configurada');
    await repo.enqueue(path, args);
    state = AsyncValue.data(await _loadLocalState());
  }

  Future<void> abrirMesa(int tableNumber, {String? nomeGarcom}) async {
    final args = <String, dynamic>{'tableNumber': tableNumber};
    if (nomeGarcom != null && nomeGarcom.isNotEmpty) args['waiterName'] = nomeGarcom;
    await _mutate('grill:openTable', args);
  }

  Future<void> adicionarItensMesa(int tableNumber, List<Map<String, dynamic>> items) async {
    final enriched = enrichItemsWithLineIds(items);
    await _mutate('grill:placeOrder', {'tableNumber': tableNumber, 'items': enriched});
  }

  Future<void> removerItemMesa(
    int tableNumber,
    String itemName,
    double itemPrice, {
    String? lineId,
  }) async {
    await _mutate('grill:removeOrderItem', {
      'tableNumber': tableNumber,
      'itemName': itemName,
      'itemPrice': itemPrice,
      if (lineId != null) 'lineId': lineId,
    });
  }

  Future<void> fecharMesa(
    int tableNumber, {
    String? paymentMethodId,
    String? paymentMethodName,
    String? paymentType,
    double serviceFee = 0,
    double discount = 0,
    bool isOnCredit = false,
    String? notes,
  }) async {
    await _mutate('grill:closeTable', {
      'tableNumber': tableNumber,
      if (paymentMethodId != null) 'paymentMethodId': paymentMethodId,
      if (paymentMethodName != null) 'paymentMethodName': paymentMethodName,
      if (paymentType != null) 'paymentType': paymentType,
      'serviceFee': serviceFee,
      'discount': discount,
      'isOnCredit': isOnCredit,
      if (notes != null) 'notes': notes,
    });
    deselecionarMesa();
  }

  Future<void> pedirConta(int tableNumber) async {
    await _mutate('grill:requestBill', {'tableNumber': tableNumber});
  }

  Future<void> juntarMesas(int sourceMesaNum, int targetMesaNum) async {
    await _mutate('grill:mergeTables', {
      'sourceTableNumber': sourceMesaNum,
      'targetTableNumber': targetMesaNum,
    });
    if (_mesaSelecionadaId == sourceMesaNum) {
      selecionarMesa(targetMesaNum);
    }
  }
}

final grillPdvProvider =
    AutoDisposeAsyncNotifierProvider<GrillPdvNotifier, GrillPdvState>(
  () => GrillPdvNotifier(),
);
