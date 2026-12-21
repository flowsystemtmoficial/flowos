import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../../core/auth/auth_service.dart';
import '../../../core/network/convex_client.dart';
import 'models.dart';

/// Sobe a cada gravação; todas as consultas observam e recarregam.
final autoflowRevisionProvider = StateProvider<int>((ref) => 0);

Future<dynamic> _query(Ref ref, String path, [Json args = const {}]) {
  ref.watch(autoflowRevisionProvider);
  return ref.watch(convexClientProvider).query(path, args);
}

// ── Perfil e revenda ─────────────────────────────────────────────────────────

final autoflowProfileProvider = FutureProvider.autoDispose<Json>(
  (ref) async => asJson(await _query(ref, 'autoflow:profile')),
);

/// Funcionário vê só Resumo e Configurações; o servidor também barra.
final isAutoflowAdminProvider = Provider.autoDispose<bool>((ref) {
  final profile = ref.watch(autoflowProfileProvider).valueOrNull;
  if (profile != null) return (profile['user'] as Map)['role'] == 'admin';
  return ref.watch(currentUserProvider)?.role != 'autoflow_employee';
});

final autoflowSummaryProvider = FutureProvider.autoDispose<Json>(
  (ref) async => asJson(await _query(ref, 'autoflow:summary')),
);

// ── Veículos ─────────────────────────────────────────────────────────────────

typedef VehiclePageQuery = ({String tab, String search, int limit});

final vehiclePageProvider =
    FutureProvider.autoDispose.family<({List<AutoVehicle> items, bool hasMore}), VehiclePageQuery>((ref, q) async {
  final res = asJson(await _query(ref, 'autoflow:vehicles', {'tab': q.tab, 'search': q.search, 'limit': q.limit}));
  return (items: asJsonList(res['items']).map(AutoVehicle.fromJson).toList(), hasMore: res['hasMore'] == true);
});

final vehiclesProvider = FutureProvider.autoDispose<List<AutoVehicle>>(
  (ref) async => asJsonList(await _query(ref, 'vehicles:list')).map(AutoVehicle.fromJson).toList(),
);

final vehicleDetailProvider = FutureProvider.autoDispose.family<AutoVehicle?, String>((ref, id) async {
  final res = await _query(ref, 'vehicles:get', {'id': id});
  return res == null ? null : AutoVehicle.fromJson(asJson(res));
});

final vehicleCostsProvider = FutureProvider.autoDispose.family<List<Json>, String>(
  (ref, vehicleId) async => asJsonList(await _query(ref, 'vehicleCosts:listByVehicle', {'vehicleId': vehicleId})),
);

final vehicleSaleProvider = FutureProvider.autoDispose
    .family<({AutoSale sale, List<AutoInstallment> installments})?, String>((ref, vehicleId) async {
  final res = await _query(ref, 'autoflow:vehicleSale', {'vehicleId': vehicleId});
  if (res == null) return null;
  final data = asJson(res);
  return (
    sale: AutoSale.fromJson(asJson(data['sale'])),
    installments: asJsonList(data['installments']).map(AutoInstallment.fromJson).toList(),
  );
});

// ── Clientes, contratos e parcelas ───────────────────────────────────────────

final clientsProvider = FutureProvider.autoDispose<List<AutoClient>>(
  (ref) async => asJsonList(await _query(ref, 'clients:list')).map(AutoClient.fromJson).toList(),
);

typedef SearchPageQuery = ({String search, int limit});

final clientPageProvider =
    FutureProvider.autoDispose.family<({List<AutoClient> items, bool hasMore}), SearchPageQuery>((ref, q) async {
  final res = asJson(await _query(ref, 'autoflow:clients', {'search': q.search, 'limit': q.limit}));
  return (items: asJsonList(res['items']).map(AutoClient.fromJson).toList(), hasMore: res['hasMore'] == true);
});

typedef ClientDetail = ({AutoClient client, SaleSummary summary, List<AutoSale> sales, List<AutoInstallment> installments});

final clientDetailProvider = FutureProvider.autoDispose.family<ClientDetail, String>((ref, id) async {
  final data = asJson(await _query(ref, 'autoflow:client', {'id': id}));
  return (
    client: AutoClient.fromJson(asJson(data['client'])),
    summary: SaleSummary.fromJson(asJson(data['summary'])),
    sales: asJsonList(data['sales']).map(AutoSale.fromJson).toList(),
    installments: asJsonList(data['installments']).map(AutoInstallment.fromJson).toList(),
  );
});

typedef SalePageQuery = ({String? status, int limit});

final salePageProvider =
    FutureProvider.autoDispose.family<({List<AutoSale> items, bool hasMore}), SalePageQuery>((ref, q) async {
  final res = asJson(await _query(ref, 'autoflow:sales', {'status': q.status, 'limit': q.limit}));
  return (items: asJsonList(res['items']).map(AutoSale.fromJson).toList(), hasMore: res['hasMore'] == true);
});

final saleInstallmentsProvider = FutureProvider.autoDispose.family<List<AutoInstallment>, String>(
  (ref, saleId) async => asJsonList(await _query(ref, 'vehicleInstallments:listBySale', {'saleId': saleId}))
      .map(AutoInstallment.fromJson)
      .toList(),
);

typedef InstallmentPageQuery = ({String? status, String? dueMonth, int limit});

final installmentPageProvider = FutureProvider.autoDispose
    .family<({List<AutoInstallment> items, bool hasMore}), InstallmentPageQuery>((ref, q) async {
  final res = asJson(await _query(
      ref, 'autoflow:installments', {'status': q.status, 'dueMonth': q.dueMonth, 'limit': q.limit}));
  return (items: asJsonList(res['items']).map(AutoInstallment.fromJson).toList(), hasMore: res['hasMore'] == true);
});

// ── Financeiro, cobrança, notificações e administradores ─────────────────────

final financeOverviewProvider = FutureProvider.autoDispose<Json>(
  (ref) async => asJson(await _query(ref, 'autoflow:financeOverview')),
);

final cashFlowProvider = FutureProvider.autoDispose<Json>(
  (ref) async => asJson(await _query(ref, 'autoflow:cashFlow')),
);

final agingProvider = FutureProvider.autoDispose<Json>(
  (ref) async => asJson(await _query(ref, 'autoflow:aging')),
);

final infinityPayAccountProvider = FutureProvider.autoDispose<Json?>((ref) async {
  final res = await _query(ref, 'infinityPay:getAccount');
  return res == null ? null : asJson(res);
});

final notificationsProvider = FutureProvider.autoDispose<List<Json>>(
  (ref) async => asJsonList(await _query(ref, 'autoflow:notifications')),
);

final adminsProvider = FutureProvider.autoDispose<Json>(
  (ref) async => asJson(await _query(ref, 'autoflow:admins')),
);

// ── FIPE ─────────────────────────────────────────────────────────────────────

/// path: fipe:fetchBrands | fetchModels | fetchYears | fetchDetail.
typedef FipeQuery = ({String vehicleType, String? brandCode, String? modelCode});

Json _fipeArgs(FipeQuery q) => {
      'vehicleType': q.vehicleType,
      'brandCode': ?q.brandCode,
      'modelCode': ?q.modelCode,
    };

final fipeOptionsProvider = FutureProvider.autoDispose.family<List<Json>, FipeQuery>((ref, q) async {
  final path = q.brandCode == null
      ? 'fipe:fetchBrands'
      : q.modelCode == null
          ? 'fipe:fetchModels'
          : 'fipe:fetchYears';
  final res = await ref.watch(convexClientProvider).action(path, _fipeArgs(q));
  // A API devolve os modelos dentro de 'models' em algumas versões.
  return asJsonList(res is Map ? res['models'] : res);
});

// ── Gravações ────────────────────────────────────────────────────────────────

class AutoflowApi {
  AutoflowApi(this.ref);
  final Ref ref;

  ConvexClient get _client => ref.read(convexClientProvider);

  void refresh() => ref.read(autoflowRevisionProvider.notifier).state++;

  Future<dynamic> query(String path, [Json args = const {}]) => _client.query(path, args);

  Future<dynamic> run(String path, [Json args = const {}]) async {
    final result = await _client.mutation(path, args);
    refresh();
    return result;
  }

  Future<dynamic> action(String path, [Json args = const {}]) => _client.action(path, args);

  Future<Json> fipeDetail(FipeQuery q, String yearCode) async =>
      asJson(await action('fipe:fetchDetail', {..._fipeArgs(q), 'yearCode': yearCode}));

  /// Envia o arquivo e devolve o storageId.
  Future<String> upload(Uint8List bytes, String contentType) async {
    final url = await _client.mutation('auth:generateUploadUrl', {});
    final response = await http.post(Uri.parse(url as String), headers: {'Content-Type': contentType}, body: bytes);
    if (response.statusCode != 200) throw Exception('Erro ao enviar arquivo ao servidor.');
    return (jsonDecode(response.body) as Map)['storageId'] as String;
  }
}

final autoflowApiProvider = Provider<AutoflowApi>((ref) => AutoflowApi(ref));
