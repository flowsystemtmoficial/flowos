import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/convex_client.dart';

class GrillSaleItem {
  final String? id;
  final String? menuItemId;
  final String productName;
  final int quantity;
  final double unitPrice;
  final double unitCost;
  final String? observation;

  const GrillSaleItem({
    this.id,
    this.menuItemId,
    required this.productName,
    required this.quantity,
    required this.unitPrice,
    this.unitCost = 0,
    this.observation,
  });

  double get subtotal => quantity * unitPrice;

  factory GrillSaleItem.fromMap(Map<String, dynamic> map) {
    return GrillSaleItem(
      id: map['_id'] as String? ?? map['id'] as String?,
      menuItemId: map['menuItemId'] as String?,
      productName: map['productName'] as String? ?? map['nome'] as String? ?? '',
      quantity: (map['quantity'] as num?)?.toInt() ?? (map['qtd'] as num?)?.toInt() ?? 1,
      unitPrice: (map['unitPrice'] as num?)?.toDouble() ?? (map['preco'] as num?)?.toDouble() ?? 0,
      unitCost: (map['unitCost'] as num?)?.toDouble() ?? (map['custo'] as num?)?.toDouble() ?? 0,
      observation: map['observation'] as String? ?? map['observacao'] as String?,
    );
  }

  Map<String, dynamic> toPayload() => {
        if (id != null) 'id': id,
        if (menuItemId != null) 'menuItemId': menuItemId,
        'productName': productName,
        'quantity': quantity,
        'unitPrice': unitPrice,
        'unitCost': unitCost,
        if (observation != null) 'observation': observation,
      };

  GrillSaleItem copyWith({
    int? quantity,
    double? unitPrice,
    String? productName,
  }) {
    return GrillSaleItem(
      id: id,
      menuItemId: menuItemId,
      productName: productName ?? this.productName,
      quantity: quantity ?? this.quantity,
      unitPrice: unitPrice ?? this.unitPrice,
      unitCost: unitCost,
      observation: observation,
    );
  }
}

class GrillSaleRecord {
  final String id;
  final String modality;
  final int? tableNumber;
  final int? comandaNumber;
  final double subtotal;
  final double serviceFee;
  final double discount;
  final double total;
  final String? paymentMethodId;
  final String? paymentMethodName;
  final String? paymentType;
  final bool isOnCredit;
  final String status;
  final String? notes;
  final String? closedBy;
  final DateTime? createdAt;
  final List<GrillSaleItem> items;

  const GrillSaleRecord({
    required this.id,
    required this.modality,
    this.tableNumber,
    this.comandaNumber,
    required this.subtotal,
    required this.serviceFee,
    required this.discount,
    required this.total,
    this.paymentMethodId,
    this.paymentMethodName,
    this.paymentType,
    this.isOnCredit = false,
    required this.status,
    this.notes,
    this.closedBy,
    this.createdAt,
    this.items = const [],
  });

  String get title {
    switch (modality) {
      case 'mesa':
        return 'Mesa ${tableNumber ?? '-'}';
      case 'comanda':
        return 'Comanda #${comandaNumber ?? '-'}';
      case 'balcao':
      case 'counter':
        return 'Balcão';
      case 'delivery':
        return 'Delivery';
      default:
        return modality;
    }
  }

  factory GrillSaleRecord.fromMap(Map<String, dynamic> map) {
    final rawItems = map['items'];
    final items = rawItems is List
        ? rawItems
            .map((e) => GrillSaleItem.fromMap(Map<String, dynamic>.from(e as Map)))
            .toList()
        : const <GrillSaleItem>[];

    DateTime? createdAt;
    final rawCreated = map['createdAt'] ?? map['created_at'];
    if (rawCreated is num) {
      createdAt = DateTime.fromMillisecondsSinceEpoch(rawCreated.toInt());
    } else if (rawCreated is String) {
      createdAt = DateTime.tryParse(rawCreated);
    }

    return GrillSaleRecord(
      id: map['_id'] as String? ?? map['id'] as String? ?? '',
      modality: map['modality'] as String? ?? 'mesa',
      tableNumber: (map['tableNumber'] as num?)?.toInt(),
      comandaNumber: (map['comandaNumber'] as num?)?.toInt(),
      subtotal: (map['subtotal'] as num?)?.toDouble() ?? 0,
      serviceFee: (map['serviceFee'] as num?)?.toDouble() ?? 0,
      discount: (map['discount'] as num?)?.toDouble() ?? 0,
      total: (map['total'] as num?)?.toDouble() ?? 0,
      paymentMethodId: map['paymentMethodId'] as String?,
      paymentMethodName: map['paymentMethodName'] as String?,
      paymentType: map['paymentType'] as String?,
      isOnCredit: map['isOnCredit'] == true,
      status: map['status'] as String? ?? 'closed',
      notes: map['notes'] as String?,
      closedBy: map['closedBy'] as String?,
      createdAt: createdAt,
      items: items,
    );
  }
}

class GrillSalesHistoryNotifier extends AutoDisposeAsyncNotifier<List<GrillSaleRecord>> {
  int _days = 30;
  String? _modality = 'mesa';

  int get days => _days;
  String? get modality => _modality;

  @override
  Future<List<GrillSaleRecord>> build() => _fetch();

  Future<List<GrillSaleRecord>> _fetch() async {
    final convex = ref.read(convexClientProvider);
    final result = await convex.query('grill:sales:list', {
      'days': _days,
      if (_modality != null) 'modality': _modality,
      'limit': 100,
    });
    final list = (result as List<dynamic>? ?? [])
        .map((e) => GrillSaleRecord.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();
    return list;
  }

  Future<void> setFilter({int? days, String? modality, bool clearModality = false}) async {
    if (days != null) _days = days;
    if (clearModality) {
      _modality = null;
    } else if (modality != null) {
      _modality = modality;
    }
    state = const AsyncLoading();
    state = AsyncData(await _fetch());
  }

  Future<void> refreshQuiet() async {
    try {
      state = AsyncData(await _fetch());
    } catch (_) {}
  }

  Future<GrillSaleRecord> getSale(String saleId) async {
    final convex = ref.read(convexClientProvider);
    final result = await convex.query('grill:sales:get', {'saleId': saleId});
    return GrillSaleRecord.fromMap(Map<String, dynamic>.from(result as Map));
  }

  Future<void> updateSale({
    required String saleId,
    List<GrillSaleItem>? items,
    double? serviceFee,
    double? discount,
    String? paymentMethodId,
    String? paymentMethodName,
    String? paymentType,
    bool? isOnCredit,
    String? notes,
  }) async {
    final convex = ref.read(convexClientProvider);
    await convex.mutation('grill:sales:update', {
      'saleId': saleId,
      if (items != null) 'items': items.map((e) => e.toPayload()).toList(),
      if (serviceFee != null) 'serviceFee': serviceFee,
      if (discount != null) 'discount': discount,
      if (paymentMethodId != null) 'paymentMethodId': paymentMethodId,
      if (paymentMethodName != null) 'paymentMethodName': paymentMethodName,
      if (paymentType != null) 'paymentType': paymentType,
      if (isOnCredit != null) 'isOnCredit': isOnCredit,
      if (notes != null) 'notes': notes,
    });
    await refreshQuiet();
  }

  Future<void> cancelSale(String saleId, {required String reason, bool refundCaixa = true}) async {
    final convex = ref.read(convexClientProvider);
    await convex.mutation('grill:cancelSale', {
      'saleId': saleId,
      'reason': reason,
      'refundCaixa': refundCaixa,
    });
    await refreshQuiet();
  }
}

final grillSalesHistoryProvider =
    AutoDisposeAsyncNotifierProvider<GrillSalesHistoryNotifier, List<GrillSaleRecord>>(
  GrillSalesHistoryNotifier.new,
);
