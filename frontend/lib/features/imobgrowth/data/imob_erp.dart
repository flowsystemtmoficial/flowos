import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:flow_os/core/network/convex_client.dart';
import 'package:flow_os/features/imobgrowth/data/imobgrowth_repository.dart';

// ERP de aluguéis (servidor/src/imobgrowth/erp/).

double _num(dynamic v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}') ?? 0;
String _str(dynamic v) => v == null ? '' : '$v';
String _id(Map<String, dynamic> j) => _str(j['_id'] ?? j['id']);
List<Map<String, dynamic>> _maps(dynamic v) => [for (final e in (v as List? ?? const [])) Map<String, dynamic>.from(e as Map)];

final _money = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');
String erpMoney(double v) => _money.format(v);

/// 'YYYY-MM-DD' → 'dd/mm/aaaa'.
String erpDate(String iso) => iso.length < 10 ? '' : '${iso.substring(8, 10)}/${iso.substring(5, 7)}/${iso.substring(0, 4)}';

/// 'YYYY-MM' → 'mm/aaaa'.
String erpMonth(String ym) => ym.length < 7 ? '' : '${ym.substring(5, 7)}/${ym.substring(0, 4)}';

String erpIso(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// "1.500,50", "1500.50" e "1.500" viram número; vazio vale zero; texto inválido, null.
double? erpParse(String text) {
  var t = text.replaceAll('R\$', '').replaceAll(RegExp(r'\s'), '');
  if (t.isEmpty) return 0;
  if (t.contains(',')) {
    t = t.replaceAll('.', '').replaceAll(',', '.');
  } else if (!RegExp(r'\.\d{1,2}$').hasMatch(t)) {
    t = t.replaceAll('.', '');
  }
  return double.tryParse(t);
}

const erpPayMethods = {
  'pix': 'Pix',
  'boleto': 'Boleto',
  'transfer': 'Transferência',
  'cash': 'Dinheiro',
  'card': 'Cartão',
  'other': 'Outro',
};
const erpAdjustIndexes = {'igpm': 'IGP-M', 'ipca': 'IPCA', 'other': 'Outro'};
const erpGuarantees = {
  'none': 'Sem garantia',
  'deposit': 'Caução',
  'guarantor': 'Fiador',
  'insurance': 'Seguro-fiança',
  'other': 'Outra',
};
const erpItemKinds = {
  'rent': 'Aluguel',
  'condo': 'Condomínio',
  'iptu': 'IPTU',
  'discount': 'Desconto',
  'extra': 'Extra',
  'fine': 'Multa',
  'interest': 'Juros',
};

class ErpPerson {
  final String id, name, document, email, phone, pixKey, address, notes;

  ErpPerson.fromJson(Map<String, dynamic> j)
      : id = _id(j),
        name = _str(j['name']),
        document = _str(j['document']),
        email = _str(j['email']),
        phone = _str(j['phone']),
        pixKey = _str(j['pixKey']),
        address = _str(j['address']),
        notes = _str(j['notes']);
}

class ErpPropertyOption {
  final String id, title, ownerName, ownerPhone, ownerEmail;
  final double price, condoFee;
  final bool forRent, rented;

  ErpPropertyOption.fromJson(Map<String, dynamic> j)
      : id = _id(j),
        title = _str(j['title']),
        ownerName = _str(j['ownerName']),
        ownerPhone = _str(j['ownerPhone']),
        ownerEmail = _str(j['ownerEmail']),
        price = _num(j['price']),
        condoFee = _num(j['condoFee']),
        forRent = j['purpose'] == 'rent',
        rented = j['rented'] == true;
}

class ErpOptions {
  final List<ErpPropertyOption> properties;
  final List<ErpPerson> people;

  ErpOptions.fromJson(Map<String, dynamic> j)
      : properties = _maps(j['properties']).map(ErpPropertyOption.fromJson).toList(),
        people = _maps(j['people']).map(ErpPerson.fromJson).toList();
}

class ErpContract {
  final String id, propertyTitle, renterName, renterPhone, guarantorId, guarantorName;
  final String status, startDate, endDate, billingMode, adjustIndex, guarantee, notes;
  final double rentAmount, adminFeePercent, intermediationPercent;
  final double lateFinePercent, interestMonthPercent, earlyDiscountPercent, terminationFineMonths;
  final int termMonths, dueDay, overdueCount;
  final bool guaranteedPayout;

  ErpContract.fromJson(Map<String, dynamic> j)
      : id = _id(j),
        propertyTitle = _str(j['propertyTitle']),
        renterName = _str(j['renterName']),
        renterPhone = _str(j['renterPhone']),
        guarantorId = _str(j['guarantorId']),
        guarantorName = _str(j['guarantorName']),
        status = _str(j['status']),
        startDate = _str(j['startDate']),
        endDate = _str(j['endDate']),
        billingMode = _str(j['billingMode']),
        adjustIndex = _str(j['adjustIndex']),
        guarantee = _str(j['guarantee']),
        notes = _str(j['notes']),
        rentAmount = _num(j['rentAmount']),
        lateFinePercent = _num(j['lateFinePercent']),
        interestMonthPercent = _num(j['interestMonthPercent']),
        earlyDiscountPercent = _num(j['earlyDiscountPercent']),
        terminationFineMonths = _num(j['terminationFineMonths']),
        adminFeePercent = _num(j['adminFeePercent']),
        intermediationPercent = _num(j['intermediationPercent']),
        termMonths = _num(j['termMonths']).toInt(),
        dueDay = _num(j['dueDay']).toInt(),
        overdueCount = _num(j['overdueCount']).toInt(),
        guaranteedPayout = j['guaranteedPayout'] == true;

  bool get isActive => status == 'active';
}

class ErpContractOwner {
  final String personId, name, pixKey;
  final double sharePercent;

  ErpContractOwner.fromJson(Map<String, dynamic> j)
      : personId = _str(j['personId']),
        name = _str(j['name']),
        pixKey = _str(j['pixKey']),
        sharePercent = _num(j['sharePercent']);
}

class ErpItem {
  final String kind, description, destination;
  final double amount;

  const ErpItem({required this.kind, required this.description, required this.amount, required this.destination});

  ErpItem.fromJson(Map<String, dynamic> j)
      : kind = _str(j['kind']),
        description = _str(j['description']),
        destination = _str(j['destination']),
        amount = _num(j['amount']);

  String get label => description.isNotEmpty ? description : (erpItemKinds[kind] ?? kind);

  Map<String, dynamic> toJson() => {'kind': kind, 'description': description, 'amount': amount, 'destination': destination};
}

class ErpCharge {
  final String id, contractId, competence, dueDate, status, paidOn, paidMethod;
  final String propertyTitle, renterName, renterPhone, gatewayUrl;
  final double total;
  final bool guaranteedPayout;
  final List<ErpItem> items;

  ErpCharge.fromJson(Map<String, dynamic> j)
      : id = _id(j),
        contractId = _str(j['contractId']),
        competence = _str(j['competence']),
        dueDate = _str(j['dueDate']),
        status = _str(j['status']),
        paidOn = _str(j['paidOn']),
        paidMethod = _str(j['paidMethod']),
        propertyTitle = _str(j['propertyTitle']),
        renterName = _str(j['renterName']),
        renterPhone = _str(j['renterPhone']),
        gatewayUrl = _str(j['gatewayUrl']),
        total = _num(j['total']),
        guaranteedPayout = j['guaranteedPayout'] == true,
        items = _maps(j['items']).map(ErpItem.fromJson).toList();

  bool get isOpen => status == 'open';
  bool get isOverdue => isOpen && dueDate.compareTo(erpIso(DateTime.now())) < 0;
  String get statusLabel => switch (status) {
        'paid' => 'Recebida',
        'canceled' => 'Cancelada',
        _ => isOverdue ? 'Atrasada' : 'Em aberto',
      };
}

class ErpPayout {
  final String id, competence, chargeStatus, chargePaidOn, propertyTitle, ownerName, ownerDocument, ownerPixKey, renterName;
  final String status, paidOn, paidMethod, expensesNote;
  final double sharePercent, gross, adminFee, intermediationFee, irrf, expenses, net;

  ErpPayout.fromJson(Map<String, dynamic> j)
      : id = _id(j),
        competence = _str(j['competence']),
        chargeStatus = _str(j['chargeStatus']),
        chargePaidOn = _str(j['chargePaidOn']),
        propertyTitle = _str(j['propertyTitle']),
        ownerName = _str(j['ownerName']),
        ownerDocument = _str(j['ownerDocument']),
        ownerPixKey = _str(j['ownerPixKey']),
        renterName = _str(j['renterName']),
        status = _str(j['status']),
        paidOn = _str(j['paidOn']),
        paidMethod = _str(j['paidMethod']),
        expensesNote = _str(j['expensesNote']),
        sharePercent = _num(j['sharePercent']),
        gross = _num(j['gross']),
        adminFee = _num(j['adminFee']),
        intermediationFee = _num(j['intermediationFee']),
        irrf = _num(j['irrf']),
        expenses = _num(j['expenses']),
        net = _num(j['net']);

  bool get isPending => status == 'pending';
}

class ImobErpRepository {
  ImobErpRepository(this._client, this._tenantSlug);
  final ConvexClient _client;
  final String? _tenantSlug;

  Map<String, dynamic> _args([Map<String, dynamic> args = const {}]) => {...args, 'tenantSlug': ?_tenantSlug};

  Future<List<Map<String, dynamic>>> _list(String path, [Map<String, dynamic> args = const {}]) async =>
      _maps(await _client.query(path, _args(args)));

  Future<dynamic> run(String path, Map<String, dynamic> args) => _client.mutation(path, _args(args));

  Future<dynamic> query(String path, [Map<String, dynamic> args = const {}]) => _client.query(path, _args(args));

  Future<ErpOptions> options() async =>
      ErpOptions.fromJson(Map<String, dynamic>.from(await _client.query('imob:erpFormOptions', _args()) as Map));

  Future<List<ErpContract>> contracts() async => (await _list('imob:erpListContracts')).map(ErpContract.fromJson).toList();

  Future<({ErpContract contract, List<ErpContractOwner> owners})> contract(String id) async {
    final res = Map<String, dynamic>.from(await _client.query('imob:erpGetContract', _args({'id': id})) as Map);
    return (
      contract: ErpContract.fromJson(Map<String, dynamic>.from(res['contract'] as Map)),
      owners: _maps(res['owners']).map(ErpContractOwner.fromJson).toList(),
    );
  }

  Future<List<ErpCharge>> charges({String? contractId, String? month}) async =>
      (await _list('imob:erpListCharges', {'contractId': ?contractId, 'month': ?month})).map(ErpCharge.fromJson).toList();

  Future<List<ErpPayout>> payouts(String status) async =>
      (await _list('imob:erpListPayouts', {'status': status})).map(ErpPayout.fromJson).toList();
}

final imobErpRepositoryProvider = Provider<ImobErpRepository>(
    (ref) => ImobErpRepository(ref.watch(convexClientProvider), ref.watch(imobActingTenantSlugProvider)));

final erpOptionsProvider = FutureProvider.autoDispose((ref) => ref.watch(imobErpRepositoryProvider).options());
final erpContractsProvider = FutureProvider.autoDispose((ref) => ref.watch(imobErpRepositoryProvider).contracts());
final erpContractProvider = FutureProvider.autoDispose.family<({ErpContract contract, List<ErpContractOwner> owners}), String>(
    (ref, id) => ref.watch(imobErpRepositoryProvider).contract(id));
final erpContractChargesProvider = FutureProvider.autoDispose.family<List<ErpCharge>, String>(
    (ref, id) => ref.watch(imobErpRepositoryProvider).charges(contractId: id));
final erpMonthChargesProvider = FutureProvider.autoDispose.family<List<ErpCharge>, String>(
    (ref, month) => ref.watch(imobErpRepositoryProvider).charges(month: month));
final erpPayoutsProvider = FutureProvider.autoDispose.family<List<ErpPayout>, String>(
    (ref, status) => ref.watch(imobErpRepositoryProvider).payouts(status));

// Consultas simples (régua, financeiro, fiscal) sem modelo próprio.

typedef ErpQuery = ({String path, String args});

ErpQuery erpQ(String path, [Map<String, dynamic> args = const {}]) => (path: path, args: jsonEncode(args));

final erpQueryProvider = FutureProvider.autoDispose.family<dynamic, ErpQuery>((ref, q) =>
    ref.watch(imobErpRepositoryProvider).query(q.path, Map<String, dynamic>.from(jsonDecode(q.args) as Map)));

double erpNum(dynamic v) => _num(v);
String erpStr(dynamic v) => _str(v);
String erpId(Map<String, dynamic> j) => _id(j);
List<Map<String, dynamic>> erpRows(dynamic v) => _maps(v);
