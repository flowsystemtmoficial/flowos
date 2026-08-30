import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/network/convex_client.dart';

class DeliveryOrderModel {
  final String id;
  final String? customerName;
  final String? customerPhone;
  final String? address;
  final double total;
  final String status;
  final String? driverName;
  final List<dynamic> items;

  const DeliveryOrderModel({
    required this.id,
    this.customerName,
    this.customerPhone,
    this.address,
    required this.total,
    required this.status,
    this.driverName,
    required this.items,
  });

  factory DeliveryOrderModel.fromMap(Map<String, dynamic> m) => DeliveryOrderModel(
        id: m['_id'] as String? ?? '',
        customerName: m['customerName'] as String?,
        customerPhone: m['customerPhone'] as String?,
        address: m['address'] as String?,
        total: (m['total'] as num?)?.toDouble() ?? 0,
        status: m['status'] as String? ?? 'preparando',
        driverName: m['driverName'] as String?,
        items: m['items'] as List<dynamic>? ?? [],
      );
}

class GrillDeliveryNotifier extends AutoDisposeAsyncNotifier<List<DeliveryOrderModel>> {
  Timer? _timer;

  @override
  Future<List<DeliveryOrderModel>> build() async {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) => ref.invalidateSelf());
    ref.onDispose(() => _timer?.cancel());
    return _fetch();
  }

  Future<List<DeliveryOrderModel>> _fetch() async {
    final convex = ref.read(convexClientProvider);
    final result = await convex.query('grill:delivery:list', <String, dynamic>{});
    final list = result as List<dynamic>? ?? [];
    return list.map((e) => DeliveryOrderModel.fromMap(e as Map<String, dynamic>)).toList();
  }

  Future<String> createOrder({
    required String customerName,
    String? customerPhone,
    String? address,
    required List<Map<String, dynamic>> items,
    double deliveryFee = 0,
    String? driverName,
    String? notes,
    String? customerId,
  }) async {
    final convex = ref.read(convexClientProvider);
    final id = await convex.mutation('grill:delivery:create', {
      'customerName': customerName,
      if (customerPhone != null) 'customerPhone': customerPhone,
      if (address != null) 'address': address,
      'items': items,
      'deliveryFee': deliveryFee,
      if (driverName != null) 'driverName': driverName,
      if (notes != null) 'notes': notes,
      if (customerId != null) 'customerId': customerId,
    });
    ref.invalidateSelf();
    return id as String;
  }

  Future<void> updateStatus({
    required String orderId,
    required String status,
    String? paymentMethodId,
    String? paymentMethodName,
    String? paymentType,
  }) async {
    final convex = ref.read(convexClientProvider);
    await convex.mutation('grill:delivery:updateStatus', {
      'orderId': orderId,
      'status': status,
      if (paymentMethodId != null) 'paymentMethodId': paymentMethodId,
      if (paymentMethodName != null) 'paymentMethodName': paymentMethodName,
      if (paymentType != null) 'paymentType': paymentType,
    });
    ref.invalidateSelf();
  }
}

final grillDeliveryProvider =
    AutoDisposeAsyncNotifierProvider<GrillDeliveryNotifier, List<DeliveryOrderModel>>(
  GrillDeliveryNotifier.new,
);
