import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/convex_client.dart';
import 'models.dart';

final vehiclesProvider = FutureProvider.autoDispose.family<List<AutoVehicle>, String?>((ref, status) async {
  final client = ref.watch(convexClientProvider);
  final response = await client.query('vehicles:list', status != null ? {'status': status} : {});
  final list = (response as List<dynamic>? ?? []);
  return list.map((e) => AutoVehicle.fromJson(e as Map<String, dynamic>)).toList();
});

final vehicleDetailProvider = FutureProvider.autoDispose.family<AutoVehicle?, String>((ref, id) async {
  final client = ref.watch(convexClientProvider);
  final response = await client.query('vehicles:get', {'id': id});
  if (response == null) return null;
  return AutoVehicle.fromJson(response as Map<String, dynamic>);
});

final vehicleCostsProvider = FutureProvider.autoDispose.family<List<Map<String, dynamic>>, String>((ref, vehicleId) async {
  final client = ref.watch(convexClientProvider);
  final response = await client.query('vehicleCosts:listByVehicle', {'vehicleId': vehicleId});
  return (response as List<dynamic>? ?? []).cast<Map<String, dynamic>>();
});

final clientsProvider = FutureProvider.autoDispose<List<AutoClient>>((ref) async {
  final client = ref.watch(convexClientProvider);
  final response = await client.query('clients:list', {});
  final list = (response as List<dynamic>? ?? []);
  return list.map((e) => AutoClient.fromJson(e as Map<String, dynamic>)).toList();
});

final salesProvider = FutureProvider.autoDispose<List<AutoSale>>((ref) async {
  final client = ref.watch(convexClientProvider);
  final response = await client.query('vehicleSales:list', {});
  final list = (response as List<dynamic>? ?? []);
  return list.map((e) => AutoSale.fromJson(e as Map<String, dynamic>)).toList();
});

final saleInstallmentsProvider = FutureProvider.autoDispose.family<List<AutoInstallment>, String>((ref, saleId) async {
  final client = ref.watch(convexClientProvider);
  final response = await client.query('vehicleInstallments:listBySale', {'saleId': saleId});
  final list = (response as List<dynamic>? ?? []);
  return list.map((e) => AutoInstallment.fromJson(e as Map<String, dynamic>)).toList();
});

final installmentsProvider = FutureProvider.autoDispose.family<List<AutoInstallment>, String?>((ref, status) async {
  final client = ref.watch(convexClientProvider);
  final response = await client.query('vehicleInstallments:list', status != null ? {'status': status} : {});
  final list = (response as List<dynamic>? ?? []);
  return list.map((e) => AutoInstallment.fromJson(e as Map<String, dynamic>)).toList();
});

final dashboardProvider = FutureProvider.autoDispose<AutoDashboard>((ref) async {
  final client = ref.watch(convexClientProvider);
  final response = await client.query('finance:getDashboard', {});
  return AutoDashboard.fromJson(response as Map<String, dynamic>);
});

final agencyProvider = FutureProvider.autoDispose<Map<String, dynamic>?>((ref) async {
  final client = ref.watch(convexClientProvider);
  final response = await client.query('agencies:getMine', {});
  return response as Map<String, dynamic>?;
});

final infinityPayAccountProvider = FutureProvider.autoDispose<Map<String, dynamic>?>((ref) async {
  final client = ref.watch(convexClientProvider);
  final response = await client.query('infinityPay:getAccount', {});
  return response as Map<String, dynamic>?;
});

// ── FIPE ───────────────────────────────────────────────────────────────────

final fipeBrandsProvider = FutureProvider.autoDispose.family<List<Map<String, dynamic>>, String>((ref, vehicleType) async {
  final client = ref.watch(convexClientProvider);
  final response = await client.action('fipe:fetchBrands', {'vehicleType': vehicleType});
  return (response as List<dynamic>? ?? []).cast<Map<String, dynamic>>();
});

final fipeModelsProvider = FutureProvider.autoDispose.family<List<Map<String, dynamic>>, ({String vehicleType, String brandCode})>((ref, params) async {
  final client = ref.watch(convexClientProvider);
  final response = await client.action('fipe:fetchModels', {'vehicleType': params.vehicleType, 'brandCode': params.brandCode});
  final models = (response as Map<String, dynamic>?)?['models'] as List<dynamic>? ?? [];
  return models.cast<Map<String, dynamic>>();
});

final fipeYearsProvider = FutureProvider.autoDispose.family<List<Map<String, dynamic>>, ({String vehicleType, String brandCode, String modelCode})>((ref, params) async {
  final client = ref.watch(convexClientProvider);
  final response = await client.action('fipe:fetchYears', {
    'vehicleType': params.vehicleType,
    'brandCode': params.brandCode,
    'modelCode': params.modelCode,
  });
  return (response as List<dynamic>? ?? []).cast<Map<String, dynamic>>();
});

final fipeDetailProvider = FutureProvider.autoDispose.family<Map<String, dynamic>?, ({String vehicleType, String brandCode, String modelCode, String yearCode})>((ref, params) async {
  final client = ref.watch(convexClientProvider);
  final response = await client.action('fipe:fetchDetail', {
    'vehicleType': params.vehicleType,
    'brandCode': params.brandCode,
    'modelCode': params.modelCode,
    'yearCode': params.yearCode,
  });
  return response as Map<String, dynamic>?;
});

// ── Mutations (helpers de uso direto nas telas) ──────────────────────────────

class AutoflowApi {
  AutoflowApi(this.ref);
  final Ref ref;

  Future<Map<String, dynamic>> createVehicle(Map<String, dynamic> args) async {
    final client = ref.read(convexClientProvider);
    return await client.mutation('vehicles:create', args) as Map<String, dynamic>;
  }

  Future<void> updateVehicle(String id, Map<String, dynamic> args) async {
    final client = ref.read(convexClientProvider);
    await client.mutation('vehicles:update', {'id': id, ...args});
  }

  Future<void> removeVehicle(String id) async {
    final client = ref.read(convexClientProvider);
    await client.mutation('vehicles:remove', {'id': id});
  }

  Future<void> addCostItem(String vehicleId, {String? category, String? description, required num amount}) async {
    final client = ref.read(convexClientProvider);
    await client.mutation('vehicleCosts:add', {
      'vehicleId': vehicleId,
      'category': category,
      'description': description,
      'amount': amount,
    });
  }

  Future<Map<String, dynamic>> createClient(Map<String, dynamic> args) async {
    final client = ref.read(convexClientProvider);
    return await client.mutation('clients:create', args) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> createSale(Map<String, dynamic> args) async {
    final client = ref.read(convexClientProvider);
    return await client.mutation('vehicleSales:create', args) as Map<String, dynamic>;
  }

  Future<void> markInstallmentPaid(String id, {required num paidAmount, String? paymentMethod}) async {
    final client = ref.read(convexClientProvider);
    await client.mutation('vehicleInstallments:markPaid', {
      'id': id,
      'paidAmount': paidAmount,
      'paymentMethod': paymentMethod,
    });
  }

  Future<void> updateAgency(Map<String, dynamic> args) async {
    final client = ref.read(convexClientProvider);
    await client.mutation('agencies:update', args);
  }

  Future<void> connectInfinityPay({required String handle, required String apiKey}) async {
    final client = ref.read(convexClientProvider);
    await client.mutation('infinityPay:connectAccount', {'handle': handle, 'apiKey': apiKey});
  }

  Future<Map<String, dynamic>> createInfinityPayCharge(String installmentId) async {
    final client = ref.read(convexClientProvider);
    return await client.action('infinityPay:createCharge', {'installmentId': installmentId}) as Map<String, dynamic>;
  }
}

final autoflowApiProvider = Provider<AutoflowApi>((ref) => AutoflowApi(ref));
