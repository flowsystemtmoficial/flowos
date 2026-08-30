import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/network/convex_client.dart';

class PaymentMethodModel {
  final String id;
  final String name;
  final String type;

  const PaymentMethodModel({required this.id, required this.name, required this.type});

  factory PaymentMethodModel.fromMap(Map<String, dynamic> m) => PaymentMethodModel(
        id: m['_id'] as String? ?? '',
        name: m['name'] as String? ?? '',
        type: m['type'] as String? ?? 'other',
      );
}

class CustomerModel {
  final String id;
  final String name;
  final String? phone;
  final String? email;
  final String? address;

  const CustomerModel({
    required this.id,
    required this.name,
    this.phone,
    this.email,
    this.address,
  });

  factory CustomerModel.fromMap(Map<String, dynamic> m) => CustomerModel(
        id: m['_id'] as String? ?? '',
        name: m['name'] as String? ?? '',
        phone: m['phone'] as String?,
        email: m['email'] as String?,
        address: m['address'] as String?,
      );
}

class GrillPdvConfig {
  final double serviceFeePercent;
  final bool serviceFeeEnabled;
  final List<PaymentMethodModel> paymentMethods;
  final List<Map<String, dynamic>> sectors;
  final List<Map<String, dynamic>> fees;

  const GrillPdvConfig({
    required this.serviceFeePercent,
    required this.serviceFeeEnabled,
    required this.paymentMethods,
    required this.sectors,
    required this.fees,
  });

  factory GrillPdvConfig.fromMap(Map<String, dynamic> m) => GrillPdvConfig(
        serviceFeePercent: (m['serviceFeePercent'] as num?)?.toDouble() ?? 10,
        serviceFeeEnabled: m['serviceFeeEnabled'] as bool? ?? true,
        paymentMethods: (m['paymentMethods'] as List<dynamic>?)
                ?.map((e) => PaymentMethodModel.fromMap(e as Map<String, dynamic>))
                .toList() ??
            [],
        sectors: (m['sectors'] as List<dynamic>?)?.cast<Map<String, dynamic>>() ?? [],
        fees: (m['fees'] as List<dynamic>?)?.cast<Map<String, dynamic>>() ?? [],
      );
}

final grillPdvConfigProvider = FutureProvider<GrillPdvConfig>((ref) async {
  final convex = ref.read(convexClientProvider);
  final result = await convex.query('grill:config:get', <String, dynamic>{});
  if (result == null) {
    return const GrillPdvConfig(
      serviceFeePercent: 10,
      serviceFeeEnabled: true,
      paymentMethods: [],
      sectors: [],
      fees: [],
    );
  }
  return GrillPdvConfig.fromMap(result as Map<String, dynamic>);
});

final grillCustomersProvider = FutureProvider<List<CustomerModel>>((ref) async {
  final convex = ref.read(convexClientProvider);
  final result = await convex.query('grill:customers:list', <String, dynamic>{});
  final list = result as List<dynamic>? ?? [];
  return list.map((e) => CustomerModel.fromMap(e as Map<String, dynamic>)).toList();
});

class GrillPdvConfigNotifier extends AutoDisposeAsyncNotifier<GrillPdvConfig> {
  @override
  Future<GrillPdvConfig> build() async {
    return ref.watch(grillPdvConfigProvider.future);
  }

  Future<void> updateConfig({double? serviceFeePercent, bool? serviceFeeEnabled}) async {
    final convex = ref.read(convexClientProvider);
    await convex.mutation('grill:config:update', {
      if (serviceFeePercent != null) 'serviceFeePercent': serviceFeePercent,
      if (serviceFeeEnabled != null) 'serviceFeeEnabled': serviceFeeEnabled,
    });
    ref.invalidate(grillPdvConfigProvider);
    ref.invalidateSelf();
  }

  Future<void> addPaymentMethod(String name, String type) async {
    final convex = ref.read(convexClientProvider);
    await convex.mutation('grill:paymentMethods:create', {'name': name, 'type': type});
    ref.invalidate(grillPdvConfigProvider);
    ref.invalidateSelf();
  }

  Future<void> removePaymentMethod(String id) async {
    final convex = ref.read(convexClientProvider);
    await convex.mutation('grill:paymentMethods:remove', {'id': id});
    ref.invalidate(grillPdvConfigProvider);
    ref.invalidateSelf();
  }

  Future<void> addSector(String name) async {
    final convex = ref.read(convexClientProvider);
    await convex.mutation('grill:sectors:create', {'name': name});
    ref.invalidate(grillPdvConfigProvider);
    ref.invalidateSelf();
  }

  Future<String> createCustomer({
    required String name,
    String? phone,
    String? email,
    String? address,
  }) async {
    final convex = ref.read(convexClientProvider);
    final id = await convex.mutation('grill:customers:create', {
      'name': name,
      if (phone != null) 'phone': phone,
      if (email != null) 'email': email,
      if (address != null) 'address': address,
    });
    ref.invalidate(grillCustomersProvider);
    return id as String;
  }
}

final grillPdvConfigNotifierProvider =
    AutoDisposeAsyncNotifierProvider<GrillPdvConfigNotifier, GrillPdvConfig>(
  GrillPdvConfigNotifier.new,
);
