class AutoVehicle {
  final String id;
  final String name;
  final String vehicleType;
  final String? plateOrChassis;
  final String? sourceType;
  final String? sourceName;
  final num? fipeValue;
  final String? fipeBrandCode;
  final String? fipeModelCode;
  final String? fipeYearCode;
  final num? salePrice;
  final String status;
  final String? notes;
  final String? photoStorageId;
  final int createdAt;

  AutoVehicle({
    required this.id,
    required this.name,
    required this.vehicleType,
    this.plateOrChassis,
    this.sourceType,
    this.sourceName,
    this.fipeValue,
    this.fipeBrandCode,
    this.fipeModelCode,
    this.fipeYearCode,
    this.salePrice,
    required this.status,
    this.notes,
    this.photoStorageId,
    required this.createdAt,
  });

  factory AutoVehicle.fromJson(Map<String, dynamic> json) => AutoVehicle(
        id: json['_id'] as String,
        name: json['name'] ?? '',
        vehicleType: json['vehicleType'] ?? 'car',
        plateOrChassis: json['plateOrChassis'],
        sourceType: json['sourceType'],
        sourceName: json['sourceName'],
        fipeValue: json['fipeValue'] as num?,
        fipeBrandCode: json['fipeBrandCode'],
        fipeModelCode: json['fipeModelCode'],
        fipeYearCode: json['fipeYearCode'],
        salePrice: json['salePrice'] as num?,
        status: json['status'] ?? 'stock',
        notes: json['notes'],
        photoStorageId: json['photoStorageId'],
        createdAt: (json['createdAt'] as num?)?.toInt() ?? 0,
      );

  String get statusLabel {
    switch (status) {
      case 'sold':
        return 'Vendido';
      case 'reserved':
        return 'Reservado';
      default:
        return 'Em estoque';
    }
  }
}

class AutoClient {
  final String id;
  final String name;
  final String? email;
  final String? phone;
  final String? cpf;
  final String? notes;

  AutoClient({required this.id, required this.name, this.email, this.phone, this.cpf, this.notes});

  factory AutoClient.fromJson(Map<String, dynamic> json) => AutoClient(
        id: json['_id'] as String,
        name: json['name'] ?? '',
        email: json['email'],
        phone: json['phone'],
        cpf: json['cpf'],
        notes: json['notes'],
      );
}

class AutoSale {
  final String id;
  final String vehicleId;
  final String clientId;
  final num totalAmount;
  final num downPayment;
  final int installmentCount;
  final String status;
  final String? vehicleName;
  final String? clientName;

  AutoSale({
    required this.id,
    required this.vehicleId,
    required this.clientId,
    required this.totalAmount,
    required this.downPayment,
    required this.installmentCount,
    required this.status,
    this.vehicleName,
    this.clientName,
  });

  factory AutoSale.fromJson(Map<String, dynamic> json) => AutoSale(
        id: json['_id'] as String,
        vehicleId: json['vehicleId'] as String,
        clientId: json['clientId'] as String,
        totalAmount: json['totalAmount'] as num? ?? 0,
        downPayment: json['downPayment'] as num? ?? 0,
        installmentCount: (json['installmentCount'] as num?)?.toInt() ?? 1,
        status: json['status'] ?? 'active',
        vehicleName: json['vehicleName'],
        clientName: json['clientName'],
      );
}

class AutoInstallment {
  final String id;
  final String saleId;
  final int installmentNumber;
  final String dueDate;
  final num expectedAmount;
  final num paidAmount;
  final String status;
  final String? clientName;
  final String? vehicleName;

  AutoInstallment({
    required this.id,
    required this.saleId,
    required this.installmentNumber,
    required this.dueDate,
    required this.expectedAmount,
    required this.paidAmount,
    required this.status,
    this.clientName,
    this.vehicleName,
  });

  factory AutoInstallment.fromJson(Map<String, dynamic> json) => AutoInstallment(
        id: json['_id'] as String,
        saleId: json['saleId'] as String,
        installmentNumber: (json['installmentNumber'] as num?)?.toInt() ?? 1,
        dueDate: json['dueDate']?.toString() ?? '',
        expectedAmount: json['expectedAmount'] as num? ?? 0,
        paidAmount: json['paidAmount'] as num? ?? 0,
        status: json['status'] ?? 'pending',
        clientName: json['clientName'],
        vehicleName: json['vehicleName'],
      );

  String get statusLabel {
    switch (status) {
      case 'paid':
        return 'Paga';
      case 'overdue':
        return 'Atrasada';
      case 'cancelled':
        return 'Cancelada';
      default:
        return 'Pendente';
    }
  }
}

class AutoDashboard {
  final int stockCount;
  final num stockValue;
  final int soldCount;
  final num soldValue;
  final num receivable;
  final num overdue;
  final num due30d;
  final num dueLater;
  final List<Map<String, dynamic>> cashFlow;

  AutoDashboard({
    required this.stockCount,
    required this.stockValue,
    required this.soldCount,
    required this.soldValue,
    required this.receivable,
    required this.overdue,
    required this.due30d,
    required this.dueLater,
    required this.cashFlow,
  });

  factory AutoDashboard.fromJson(Map<String, dynamic> json) => AutoDashboard(
        stockCount: (json['stock']?['count'] as num?)?.toInt() ?? 0,
        stockValue: json['stock']?['totalValue'] as num? ?? 0,
        soldCount: (json['sold']?['count'] as num?)?.toInt() ?? 0,
        soldValue: json['sold']?['totalValue'] as num? ?? 0,
        receivable: json['receivable'] as num? ?? 0,
        overdue: json['aging']?['overdue'] as num? ?? 0,
        due30d: json['aging']?['due30d'] as num? ?? 0,
        dueLater: json['aging']?['dueLater'] as num? ?? 0,
        cashFlow: (json['cashFlow'] as List<dynamic>? ?? [])
            .map((e) => e as Map<String, dynamic>)
            .toList(),
      );
}

String formatCurrency(num value) {
  return 'R\$ ${value.toStringAsFixed(2).replaceAll('.', ',')}';
}
