export 'format.dart';

typedef Json = Map<String, dynamic>;

Json asJson(dynamic value) => Map<String, dynamic>.from(value as Map);
List<Json> asJsonList(dynamic value) => ((value as List?) ?? const []).map(asJson).toList();
num _num(dynamic value) => value as num? ?? 0;

const vehicleTypeLabels = {'car': 'Carro', 'motorcycle': 'Moto', 'truck': 'Caminhão'};
const sourceTypeLabels = {'fornecedor': 'Fornecedor', 'leilao': 'Leilão'};
const costCategoryLabels = {'custos': 'Custos', 'pecas': 'Peças', 'outros': 'Outros'};
const clientTypeLabels = {'buyer': 'Comprador', 'seller': 'Vendedor', 'tenant': 'Locatário', 'landlord': 'Proprietário'};
const saleStatusLabels = {'active': 'Ativo', 'completed': 'Quitado', 'cancelled': 'Cancelado'};
const installmentStatusLabels = {'pending': 'Pendente', 'overdue': 'Atrasada', 'paid': 'Paga', 'cancelled': 'Cancelada'};
const paymentMethodLabels = {
  'pix': 'Pix',
  'credit_card': 'Cartão de crédito',
  'debit_card': 'Cartão de débito',
  'cash': 'Dinheiro',
  'bank_transfer': 'Transferência',
  'other': 'Outro',
};

String installmentLabel(int number) => number == 0 ? 'Entrada' : 'Parcela $number';

class AutoVehicle {
  AutoVehicle.fromJson(this.json);
  final Json json;

  String get id => json['_id'] as String;
  String get name => json['name'] as String? ?? '';
  String get vehicleType => json['vehicleType'] as String? ?? 'car';
  String? get plateOrChassis => json['plateOrChassis'] as String?;
  String? get sourceType => json['sourceType'] as String?;
  String? get sourceName => json['sourceName'] as String?;
  String? get purchaseDate => json['purchaseDate'] as String?;
  String? get saleDate => json['saleDate'] as String?;
  num? get fipeValue => json['fipeValue'] as num?;
  num? get salePrice => json['salePrice'] as num?;
  String get status => json['status'] as String? ?? 'stock';
  String? get notes => json['notes'] as String?;
  String? get photoStorageId => json['photoStorageId'] as String?;
  String? get photoUrl => json['photoUrl'] as String?;
  num get totalCost => _num((json['finance'] as Map?)?['totalCost']);
  num? get profit => (json['finance'] as Map?)?['profit'] as num?;
  num? get marginPercent => (json['finance'] as Map?)?['marginPercent'] as num?;

  String get statusLabel => status == 'sold' ? 'Vendido' : 'Em estoque';
}

class AutoClient {
  AutoClient.fromJson(this.json);
  final Json json;

  String get id => json['_id'] as String;
  String get name => json['name'] as String? ?? '';
  String? get email => json['email'] as String?;
  String? get phone => json['phone'] as String?;
  String? get cpf => json['cpf'] as String?;
  String? get notes => json['notes'] as String?;
  String get type => json['type'] as String? ?? 'buyer';
  bool get hasOverdue => json['hasOverdue'] == true;
}

class SaleSummary {
  SaleSummary.fromJson(this.json);
  final Json json;

  num get totalExpected => _num(json['totalExpected']);
  num get totalPaid => _num(json['totalPaid']);
  num get balance => _num(json['balance']);
  int get pendingCount => _num(json['pendingCount']).toInt();
  int get overdueCount => _num(json['overdueCount']).toInt();
  int get progressPercent => _num(json['progressPercent']).toInt();
}

class AutoSale {
  AutoSale.fromJson(this.json);
  final Json json;

  String get id => json['_id'] as String;
  String? get vehicleId => json['vehicleId'] as String?;
  String get clientId => json['clientId'] as String;
  num get totalAmount => _num(json['totalAmount']);
  num get downPayment => _num(json['downPayment']);
  int get installmentCount => _num(json['installmentCount']).toInt();
  String? get saleDate => json['saleDate'] as String?;
  String? get notes => json['notes'] as String?;
  String get status => json['status'] as String? ?? 'active';
  String get vehicleName => json['vehicleName'] as String? ?? 'Veículo removido';
  bool get vehicleMissing => json['vehicleMissing'] == true;
  String get clientName => json['clientName'] as String? ?? '';
  SaleSummary get summary => SaleSummary.fromJson(json['summary'] == null ? {} : asJson(json['summary']));
}

class AutoInstallment {
  AutoInstallment.fromJson(this.json);
  final Json json;

  String get id => json['_id'] as String;
  String get saleId => json['saleId'] as String;
  int get number => _num(json['installmentNumber']).toInt();
  String get dueDate => json['dueDate'] as String? ?? '';
  num get expectedAmount => _num(json['expectedAmount']);
  num get paidAmount => _num(json['paidAmount']);
  String get status => json['status'] as String? ?? 'pending';
  String? get paymentMethod => json['paymentMethod'] as String?;
  String? get paidDate => json['paidDate'] as String?;
  String? get notes => json['notes'] as String?;
  String get clientName => json['clientName'] as String? ?? '';
  String? get clientPhone => json['clientPhone'] as String?;
  String get vehicleName => json['vehicleName'] as String? ?? 'Veículo removido';
  String? get proofUrl => json['proofUrl'] as String?;

  bool get isOpen => status == 'pending' || status == 'overdue';
  String get label => installmentLabel(number);
}
