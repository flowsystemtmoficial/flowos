import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/config/app_config.dart';
import '../../../../core/network/convex_client.dart';
import '../../../../core/providers/settings_provider.dart';
import '../../../../core/utils/url_helper.dart';
import '../../data/grill_item_library.dart';
import '../../data/models/mesa_model.dart';

String? _itemImageUrl(dynamic raw) {
  if (raw == null) return null;
  final value = raw.toString().trim();
  if (value.isEmpty) return null;
  if (value.startsWith('asset:')) return value;
  final normalized = normalizeUrl(value);
  return normalized.isEmpty ? null : normalized;
}

// ─── Provider do orgSlug dinâmico ─────────────────────────────────────────────
// Busca a organização do usuário autenticado via grill:getUserContext
final grillOrgSlugProvider = FutureProvider<String?>((ref) async {
  final config = ref.read(appConfigProvider);
  if (config.orgSlug != null &&
      config.orgSlug!.isNotEmpty &&
      config.orgSlug != 'grillflow') {
    return config.orgSlug;
  }

  try {
    final convex = ref.read(convexClientProvider);
    final ctx = await convex.query('grill:getUserContext', <String, dynamic>{});
    if (ctx == null) return null;
    final org = ctx['organization'] as Map<String, dynamic>?;
    final orgSlug = org?['slug'] as String?;
    if (orgSlug != null && orgSlug.isNotEmpty) return orgSlug;
    final authOrgSlug = ctx['orgSlug'] as String?;
    if (authOrgSlug != null && authOrgSlug.isNotEmpty) return authOrgSlug;
    return null;
  } catch (e) {
    return null;
  }
});

// ─── State ───────────────────────────────────────────────────────────────────

class GrillPdvState {
  final List<MesaModel> mesas;
  final int? mesaSelecionadaId; // Usamos o tableNumber como ID

  const GrillPdvState({
    required this.mesas,
    required this.mesaSelecionadaId,
  });

  MesaModel? get mesaSelecionada =>
      mesaSelecionadaId == null
          ? null
          : mesas.firstWhere(
              (m) => m.id == mesaSelecionadaId,
              orElse: () => mesas.first,
            );

  double get faturamentoDia {
    return mesas.fold(0.0, (sum, m) => sum + m.valorAtual);
  }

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

// ─── Notifier ────────────────────────────────────────────────────────────────

class GrillPdvNotifier extends AutoDisposeAsyncNotifier<GrillPdvState> {
  Timer? _pollingTimer;
  int? _mesaSelecionadaId;
  String? _orgSlug;

  @override
  Future<GrillPdvState> build() async {
    _pollingTimer?.cancel();

    // Busca o orgSlug do usuário autenticado no banco
    _orgSlug = await ref.read(grillOrgSlugProvider.future);

    _pollingTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      _fetchData();
    });

    ref.onDispose(() {
      _pollingTimer?.cancel();
    });

    return await _fetchDataFromVps();
  }

  Future<void> _fetchData() async {
    try {
      final newState = await _fetchDataFromVps();
      state = AsyncValue.data(newState);
    } catch (_) {
      // Silencia erros de polling para não quebrar a UI
    }
  }

  Future<GrillPdvState> _fetchDataFromVps() async {
    final convex = ref.read(convexClientProvider);

    if (_orgSlug == null) {
      return GrillPdvState(mesas: const [], mesaSelecionadaId: _mesaSelecionadaId);
    }

    // orgSlug é resolvido no backend via JWT — não precisa ser passado explicitamente
    final tablesResult = await convex.query('grill:getTables', <String, dynamic>{});
    final ordersResult = await convex.query('grill:getActiveOrders', <String, dynamic>{});

    final List<dynamic> tablesRaw = tablesResult as List<dynamic>? ?? [];
    final List<dynamic> ordersRaw = ordersResult as List<dynamic>? ?? [];

    final Map<int, List<ItemComanda>> itensPorMesa = {};
    final Map<int, DateTime> horaAberturaPorMesa = {};

    for (var order in ordersRaw) {
      final tableNum = (order['tableNumber'] as num?)?.toInt();
      if (tableNum == null) continue;

      if (!itensPorMesa.containsKey(tableNum)) {
        itensPorMesa[tableNum] = [];
      }

      final itemsArray = order['items'] as List<dynamic>? ?? [];
      for (var item in itemsArray) {
        itensPorMesa[tableNum]!.add(ItemComanda(
          descricao: item['nome'],
          quantidade: (item['qtd'] as num).toInt(),
          valorUnitario: (item['preco'] as num).toDouble(),
          imageUrl: _itemImageUrl(item['imageUrl']),
        ));
      }

      final createdAtMs = order['createdAt'];
      if (createdAtMs != null) {
        final createdAt = DateTime.fromMillisecondsSinceEpoch((createdAtMs as num).toInt());
        if (!horaAberturaPorMesa.containsKey(tableNum) ||
            createdAt.isBefore(horaAberturaPorMesa[tableNum]!)) {
          horaAberturaPorMesa[tableNum] = createdAt;
        }
      }
    }

    final List<MesaModel> mesasParsed = tablesRaw.map((t) {
      final tNum = (t['tableNumber'] as num).toInt();
      final statusStr = t['status'] as String;

      StatusMesa parsedStatus = StatusMesa.livre;
      if (statusStr == 'ocupada') parsedStatus = StatusMesa.ocupada;
      if (statusStr == 'fechando') parsedStatus = StatusMesa.fechando;
      if (statusStr.startsWith('agrupada')) parsedStatus = StatusMesa.agrupada;

      return MesaModel(
        id: tNum,
        numero: tNum,
        status: parsedStatus,
        valorAtual: (t['currentTotal'] as num).toDouble(),
        itens: itensPorMesa[tNum] ?? [],
        horaAbertura: horaAberturaPorMesa[tNum],
        nomeCliente: 'Mesa $tNum',
        garcom: t['waiterName'] as String?,
      );
    }).toList();

    final settings = await ref.read(settingsProvider.future);
    final tableCount = settings.tableCount;

    final Map<int, MesaModel> mesasMap = {
      for (var m in mesasParsed) m.numero: m
    };

    final List<MesaModel> mesasFinais = List.generate(tableCount, (i) {
      final numero = i + 1;
      if (mesasMap.containsKey(numero)) return mesasMap[numero]!;
      return MesaModel(id: numero, numero: numero, status: StatusMesa.livre, valorAtual: 0);
    });

    return GrillPdvState(mesas: mesasFinais, mesaSelecionadaId: _mesaSelecionadaId);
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

  Future<void> abrirMesa(int tableNumber, {String? nomeGarcom}) async {
    if (_orgSlug == null) return;
    try {
      final convex = ref.read(convexClientProvider);
      final args = <String, dynamic>{'tableNumber': tableNumber};
      if (nomeGarcom != null && nomeGarcom.isNotEmpty) args['waiterName'] = nomeGarcom;
      await convex.mutation('grill:openTable', args);
      await _fetchData();
    } catch (e) {
      rethrow;
    }
  }

  Future<void> adicionarItensMesa(int tableNumber, List<Map<String, dynamic>> items) async {
    if (_orgSlug == null) return;
    try {
      final convex = ref.read(convexClientProvider);
      await convex.mutation('grill:placeOrder', {'tableNumber': tableNumber, 'items': items});
      await _fetchData();
    } catch (e) {
      rethrow;
    }
  }

  Future<void> removerItemMesa(int tableNumber, String itemName, double itemPrice) async {
    if (_orgSlug == null) return;
    try {
      final convex = ref.read(convexClientProvider);
      await convex.mutation('grill:removeOrderItem', {
        'tableNumber': tableNumber,
        'itemName': itemName,
        'itemPrice': itemPrice,
      });
      await _fetchData();
    } catch (e) {
      rethrow;
    }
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
    if (_orgSlug == null) return;
    try {
      final convex = ref.read(convexClientProvider);
      await convex.mutation('grill:closeTable', {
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
      await _fetchData();
    } catch (e) {
      rethrow;
    }
  }

  Future<void> pedirConta(int tableNumber) async {
    if (_orgSlug == null) return;
    final convex = ref.read(convexClientProvider);
    await convex.mutation('grill:requestBill', {'tableNumber': tableNumber});
    await _fetchData();
  }

  Future<void> juntarMesas(int sourceMesaNum, int targetMesaNum) async {
    if (_orgSlug == null) return;
    try {
      final convex = ref.read(convexClientProvider);
      await convex.mutation('grill:mergeTables', {
        'sourceTableNumber': sourceMesaNum,
        'targetTableNumber': targetMesaNum,
      });
      if (_mesaSelecionadaId == sourceMesaNum) {
        selecionarMesa(targetMesaNum);
      }
      await _fetchData();
    } catch (e) {
      rethrow;
    }
  }
}

// ─── Providers ───────────────────────────────────────────────────────────────

final grillPdvProvider =
    AutoDisposeAsyncNotifierProvider<GrillPdvNotifier, GrillPdvState>(
  () => GrillPdvNotifier(),
);
