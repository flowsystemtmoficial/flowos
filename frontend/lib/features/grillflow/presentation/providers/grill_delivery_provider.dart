import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/network/convex_client.dart';
import '../../core/offline/grill_connectivity_service.dart';
import '../../core/offline/grill_device_id.dart';
import '../../core/offline/grill_offline_providers.dart';
import '../../core/offline/grill_sync_engine.dart';
import 'grill_pdv_provider.dart';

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
        id: m['_id'] as String? ?? m['id'] as String? ?? '',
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
    ref.watch(grillOfflineOrgBootstrapProvider);
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) => ref.invalidateSelf());
    ref.onDispose(() => _timer?.cancel());
    return _fetch();
  }

  Future<List<DeliveryOrderModel>> _fetch() async {
    final orgSlug = await ref.read(grillOrgSlugProvider.future);
    if (orgSlug == null) return [];
    final db = await ref.read(grillLocalDatabaseProvider.future);
    final isOnline = ref.read(grillIsOnlineProvider).maybeWhen(data: (v) => v, orElse: () => true);
    if (!isOnline) {
      final cached = await db.getCache(orgSlug, 'delivery');
      return (cached as List<dynamic>? ?? [])
          .map((e) => DeliveryOrderModel.fromMap(e as Map<String, dynamic>))
          .toList();
    }
    try {
      final convex = ref.read(convexClientProvider);
      final result = await convex.query('grill:delivery:list', <String, dynamic>{});
      final list = result as List<dynamic>? ?? [];
      await db.setCache(orgSlug, 'delivery', list);
      return list.map((e) => DeliveryOrderModel.fromMap(e as Map<String, dynamic>)).toList();
    } catch (_) {
      final cached = await db.getCache(orgSlug, 'delivery');
      return (cached as List<dynamic>? ?? [])
          .map((e) => DeliveryOrderModel.fromMap(e as Map<String, dynamic>))
          .toList();
    }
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
    final id = const Uuid().v4();
    final orgSlug = await ref.read(grillOrgSlugProvider.future);
    if (orgSlug != null) {
      final db = await ref.read(grillLocalDatabaseProvider.future);
      final cached = await db.getCache(orgSlug, 'delivery');
      final list = List<Map<String, dynamic>>.from(
        (cached as List<dynamic>? ?? []).map((e) => Map<String, dynamic>.from(e as Map)),
      );
      list.add({
        '_id': id,
        'customerName': customerName,
        'customerPhone': customerPhone,
        'address': address,
        'items': items,
        'total': items.fold<double>(0, (s, i) => s + (i['preco'] as num) * (i['qtd'] as num)) + deliveryFee,
        'status': 'preparando',
        'driverName': driverName,
      });
      await db.setCache(orgSlug, 'delivery', list);
    }
    final repo = await _repo();
    await repo?.enqueue('grill:delivery:create', {
      'localOrderId': id,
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
    return id;
  }

  Future<void> updateStatus({
    required String orderId,
    required String status,
    String? paymentMethodId,
    String? paymentMethodName,
    String? paymentType,
  }) async {
    final repo = await _repo();
    await repo?.enqueue('grill:delivery:updateStatus', {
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
