import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/network/convex_client.dart';

class ComandaModel {
  final String id;
  final int comandaNumber;
  final String status;
  final String? customerName;
  final double currentTotal;
  final String? openedBy;

  const ComandaModel({
    required this.id,
    required this.comandaNumber,
    required this.status,
    this.customerName,
    required this.currentTotal,
    this.openedBy,
  });

  factory ComandaModel.fromMap(Map<String, dynamic> m) => ComandaModel(
        id: m['_id'] as String? ?? '',
        comandaNumber: (m['comandaNumber'] as num?)?.toInt() ?? 0,
        status: m['status'] as String? ?? 'aberta',
        customerName: m['customerName'] as String?,
        currentTotal: (m['currentTotal'] as num?)?.toDouble() ?? 0,
        openedBy: m['openedBy'] as String?,
      );
}

class GrillComandasNotifier extends AutoDisposeAsyncNotifier<List<ComandaModel>> {
  Timer? _timer;

  @override
  Future<List<ComandaModel>> build() async {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 3), (_) => ref.invalidateSelf());
    ref.onDispose(() => _timer?.cancel());
    return _fetch();
  }

  Future<List<ComandaModel>> _fetch() async {
    final convex = ref.read(convexClientProvider);
    final result = await convex.query('grill:comandas:list', <String, dynamic>{});
    final list = result as List<dynamic>? ?? [];
    return list.map((e) => ComandaModel.fromMap(e as Map<String, dynamic>)).toList();
  }

  Future<ComandaModel> openComanda({String? customerName, String? customerId}) async {
    final convex = ref.read(convexClientProvider);
    final result = await convex.mutation('grill:comandas:open', {
      if (customerName != null) 'customerName': customerName,
      if (customerId != null) 'customerId': customerId,
    });
    ref.invalidateSelf();
    return ComandaModel.fromMap(result as Map<String, dynamic>);
  }

  Future<void> addItems(String comandaId, List<Map<String, dynamic>> items) async {
    final convex = ref.read(convexClientProvider);
    await convex.mutation('grill:comandas:addItems', {'comandaId': comandaId, 'items': items});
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
    final convex = ref.read(convexClientProvider);
    final result = await convex.mutation('grill:comandas:close', {
      'comandaId': comandaId,
      if (paymentMethodId != null) 'paymentMethodId': paymentMethodId,
      if (paymentMethodName != null) 'paymentMethodName': paymentMethodName,
      if (paymentType != null) 'paymentType': paymentType,
      'serviceFee': serviceFee,
      'discount': discount,
      'isOnCredit': isOnCredit,
      if (customerId != null) 'customerId': customerId,
    });
    ref.invalidateSelf();
    return result as Map<String, dynamic>;
  }

  Future<List<Map<String, dynamic>>> getOrders(String comandaId) async {
    final convex = ref.read(convexClientProvider);
    final result = await convex.query('grill:comandas:getOrders', {'comandaId': comandaId});
    return (result as List<dynamic>? ?? []).cast<Map<String, dynamic>>();
  }
}

final grillComandasProvider =
    AutoDisposeAsyncNotifierProvider<GrillComandasNotifier, List<ComandaModel>>(
  GrillComandasNotifier.new,
);
