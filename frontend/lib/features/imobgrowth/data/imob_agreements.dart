import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:flow_os/core/network/convex_client.dart';
import 'package:flow_os/features/imobgrowth/data/imobgrowth_repository.dart';

// Termo de adesão (servidor/src/imobgrowth/terms.js) e contratos digitais (agreements.js).

const kAgreementKinds = {
  'custom': 'Modelo livre',
  'rent': 'Aluguel',
  'intermediation': 'Captação',
  'sale': 'Proposta de compra',
};

const kAgreementStatuses = {
  'draft': 'Rascunho',
  'sent': 'Aguardando confirmação',
  'accepted': 'Confirmado',
  'canceled': 'Cancelado',
};

String _str(dynamic v) => v == null ? '' : '$v';
DateTime? _date(dynamic v) =>
    v is num ? DateTime.fromMillisecondsSinceEpoch(v.toInt()) : DateTime.tryParse(_str(v))?.toLocal();
Map<String, dynamic> _map(dynamic v) => Map<String, dynamic>.from(v as Map);
List<Map<String, dynamic>> _maps(dynamic v) => [for (final e in (v as List? ?? const [])) _map(e)];

/// dd/mm/aaaa hh:mm.
String imobWhen(DateTime? d) {
  if (d == null) return '';
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(d.day)}/${two(d.month)}/${d.year} ${two(d.hour)}:${two(d.minute)}';
}

class ImobTerms {
  final String version, title, text, hash;
  final bool canAccept;
  final String acceptedName, acceptedDocument;
  final DateTime? acceptedAt;

  ImobTerms.fromJson(Map<String, dynamic> j)
      : version = _str(j['version']),
        title = _str(j['title']),
        text = _str(j['text']),
        hash = _str(j['hash']),
        canAccept = j['canAccept'] == true,
        acceptedName = _str((j['acceptance'] as Map?)?['name']),
        acceptedDocument = _str((j['acceptance'] as Map?)?['document']),
        acceptedAt = _date((j['acceptance'] as Map?)?['acceptedAt']);

  bool get pending => canAccept && acceptedAt == null;
}

class AgreementSigner {
  String role, name, document, phone, email;
  final String token, acceptedName, acceptedDocument, ip;
  final DateTime? viewedAt, acceptedAt;

  AgreementSigner({this.role = '', this.name = '', this.document = '', this.phone = '', this.email = ''})
      : token = '',
        acceptedName = '',
        acceptedDocument = '',
        ip = '',
        viewedAt = null,
        acceptedAt = null;

  AgreementSigner.fromJson(Map<String, dynamic> j)
      : role = _str(j['role']),
        name = _str(j['name']),
        document = _str(j['document']),
        phone = _str(j['phone']),
        email = _str(j['email']),
        token = _str(j['token']),
        acceptedName = _str(j['acceptedName']),
        acceptedDocument = _str(j['acceptedDocument']),
        ip = _str(j['ip']),
        viewedAt = _date(j['viewedAt']),
        acceptedAt = _date(j['acceptedAt']);

  Map<String, dynamic> toJson() => {'role': role, 'name': name, 'document': document, 'phone': phone, 'email': email};
}

class Agreement {
  final String id, kind, title, body, status, bodyHash, leadId;
  final int signerCount, acceptedCount;
  final DateTime? createdAt, completedAt;
  final List<AgreementSigner> signers;

  Agreement.fromJson(Map<String, dynamic> j)
      : id = _str(j['_id'] ?? j['id']),
        kind = _str(j['kind']),
        title = _str(j['title']),
        body = _str(j['body']),
        status = _str(j['status']),
        bodyHash = _str(j['bodyHash']),
        leadId = _str(j['leadId']),
        signerCount = int.tryParse(_str(j['signerCount'])) ?? (j['signers'] as List?)?.length ?? 0,
        acceptedCount = int.tryParse(_str(j['acceptedCount'])) ?? 0,
        createdAt = _date(j['createdAt']),
        completedAt = _date(j['completedAt']),
        signers = [for (final s in _maps(j['signers'])) AgreementSigner.fromJson(s)];
}

/// De onde o contrato nasce (tela de origem). Os ids viajam na URL da tela de criação.
typedef AgreementSource = ({String kind, String? rentContractId, String? propertyId, String? proposalId});

String agreementNewPath(String kind, {String? rentContractId, String? propertyId, String? proposalId}) => Uri(
      path: '/imobgrowth/contratos-digitais/novo',
      queryParameters: {'tipo': kind, 'aluguel': ?rentContractId, 'imovel': ?propertyId, 'proposta': ?proposalId},
    ).toString();

class AgreementDraft {
  String title, body;
  List<AgreementSigner> signers;
  String? propertyId, leadId, rentContractId, proposalId;

  AgreementDraft.fromJson(Map<String, dynamic> j)
      : title = _str(j['title']),
        body = _str(j['body']),
        signers = [for (final s in _maps(j['signers'])) AgreementSigner.fromJson(s)],
        propertyId = j['propertyId'] as String?,
        leadId = j['leadId'] as String?,
        rentContractId = j['rentContractId'] as String?,
        proposalId = j['proposalId'] as String?;
}

class AgreementTemplate {
  final String title, body;
  final bool custom;

  AgreementTemplate.fromJson(Map<String, dynamic> j)
      : title = _str(j['title']),
        body = _str(j['body']),
        custom = j['custom'] == true;
}

class ImobAgreementRepository {
  final ConvexClient _client;
  final String? tenantSlug;
  ImobAgreementRepository(this._client, this.tenantSlug);

  Map<String, dynamic> _args([Map<String, dynamic> data = const {}]) => {...data, 'tenantSlug': ?tenantSlug};

  Future<ImobTerms> terms() async => ImobTerms.fromJson(_map(await _client.query('imob:getTerms', _args())));

  /// Sem `tenantSlug`: ninguém confirma o termo em nome de outra conta.
  Future<void> acceptTerms(String version, String name, String document) =>
      _client.mutation('imob:acceptTerms', {'version': version, 'name': name, 'document': document, 'accepted': true});

  Future<List<Agreement>> list() async =>
      [for (final j in _maps(await _client.query('imob:listAgreements', _args()))) Agreement.fromJson(j)];

  Future<Agreement> get(String id) async => Agreement.fromJson(_map(await _client.query('imob:getAgreement', _args({'id': id}))));

  Future<AgreementDraft> draft(AgreementSource source) async => AgreementDraft.fromJson(_map(await _client.query(
        'imob:agreementDraft',
        _args({
          'kind': source.kind,
          'rentContractId': ?source.rentContractId,
          'propertyId': ?source.propertyId,
          'proposalId': ?source.proposalId,
        }),
      )));

  Future<String> save(Map<String, dynamic> data) async =>
      '${_map(await _client.mutation('imob:saveAgreement', _args(data)))['id']}';

  Future<void> send(String id) => _client.mutation('imob:sendAgreement', _args({'id': id}));
  Future<void> cancel(String id) => _client.mutation('imob:cancelAgreement', _args({'id': id}));
  Future<void> delete(String id) => _client.mutation('imob:deleteAgreement', _args({'id': id}));

  Future<AgreementTemplate> template(String kind) async =>
      AgreementTemplate.fromJson(_map(await _client.query('imob:getAgreementTemplate', _args({'kind': kind}))));

  Future<void> saveTemplate(String kind, String title, String body) =>
      _client.mutation('imob:saveAgreementTemplate', _args({'kind': kind, 'title': title, 'body': body}));

  Future<void> resetTemplate(String kind) => _client.mutation('imob:resetAgreementTemplate', _args({'kind': kind}));
}

final imobAgreementRepositoryProvider = Provider<ImobAgreementRepository>(
    (ref) => ImobAgreementRepository(ref.watch(convexClientProvider), ref.watch(imobActingTenantSlugProvider)));

final imobTermsProvider =
    FutureProvider.autoDispose<ImobTerms>((ref) => ref.watch(imobAgreementRepositoryProvider).terms());

final imobAgreementsProvider =
    FutureProvider.autoDispose<List<Agreement>>((ref) => ref.watch(imobAgreementRepositoryProvider).list());

final imobAgreementProvider = FutureProvider.autoDispose
    .family<Agreement, String>((ref, id) => ref.watch(imobAgreementRepositoryProvider).get(id));
