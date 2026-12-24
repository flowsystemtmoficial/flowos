import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:flow_os/core/network/convex_client.dart';
import 'package:flow_os/features/imobgrowth/data/imobgrowth_repository.dart';

// Propostas, proprietário do imóvel e indicadores (servidor/src/imobgrowth/deals.js).

double _num(dynamic v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}') ?? 0;
String _str(dynamic v) => v == null ? '' : '$v';
DateTime? _date(dynamic v) =>
    v is num ? DateTime.fromMillisecondsSinceEpoch(v.toInt()) : DateTime.tryParse('${v ?? ''}')?.toLocal();
List<Map<String, dynamic>> _maps(dynamic v) => [for (final e in (v as List? ?? const [])) Map<String, dynamic>.from(e as Map)];

class ImobProposal {
  final String id;
  final String kind; // offer | counter
  final double amount;
  final String conditions;
  final String status; // pending | accepted | rejected
  final double commissionPercent;
  final double brokerPercent;
  final String propertyTitle;
  final DateTime? createdAt;
  final DateTime? validUntil;

  ImobProposal.fromJson(Map<String, dynamic> j)
      : id = _str(j['_id'] ?? j['id']),
        kind = _str(j['kind']),
        amount = _num(j['amount']),
        conditions = _str(j['conditions']),
        status = _str(j['status']),
        commissionPercent = _num(j['commissionPercent']),
        brokerPercent = _num(j['brokerPercent']),
        propertyTitle = _str(j['propertyTitle']),
        createdAt = _date(j['createdAt']),
        validUntil = DateTime.tryParse(_str(j['validUntil']));

  bool get isPending => status == 'pending';
  String get kindLabel => kind == 'counter' ? 'Contraproposta' : 'Proposta';
  String get statusLabel => switch (status) { 'accepted' => 'Aceita', 'rejected' => 'Recusada', _ => 'Em análise' };
}

class ImobOwner {
  final String name;
  final String phone;
  final String email;
  final String captorId;
  final String commissionPercent;
  final String notes;

  ImobOwner.fromJson(Map<String, dynamic> j)
      : name = _str(j['ownerName']),
        phone = _str(j['ownerPhone']),
        email = _str(j['ownerEmail']),
        captorId = _str(j['captorId']),
        commissionPercent = _str(j['commissionPercent']),
        notes = _str(j['notes']);
}

class ImobDashboard {
  final int leads;
  final List<({String stage, String name, int count})> funnel;
  final List<({String source, int leads, int closed})> sources;
  final List<({String name, int leads, int closed, double volume, double brokerCommission, int? responseMinutes})> brokers;
  final int? medianResponseMinutes;
  final int unanswered;
  final List<({String reason, int count})> lostReasons;
  final int sales;
  final double volume;
  final double commission;
  /// Null enquanto a API ainda não conta visualizações.
  final int? visits;
  final List<({String title, int views, int leads})> topProperties;
  final List<({String name, int views, int leads})> campaigns;

  ImobDashboard.fromJson(Map<String, dynamic> j)
      : leads = _num(j['leads']).toInt(),
        funnel = [for (final e in _maps(j['funnel'])) (stage: _str(e['stage']), name: _str(e['name']), count: _num(e['count']).toInt())],
        sources = [
          for (final e in _maps(j['sources']))
            (source: _str(e['source']), leads: _num(e['leads']).toInt(), closed: _num(e['closed']).toInt()),
        ],
        brokers = [
          for (final e in _maps(j['brokers']))
            (
              name: _str(e['name']),
              leads: _num(e['leads']).toInt(),
              closed: _num(e['closed']).toInt(),
              volume: _num(e['volume']),
              brokerCommission: _num(e['brokerCommission']),
              responseMinutes: e['responseMinutes'] == null ? null : _num(e['responseMinutes']).toInt(),
            ),
        ],
        medianResponseMinutes = (j['response'] as Map?)?['medianMinutes'] == null
            ? null
            : _num((j['response'] as Map?)?['medianMinutes']).toInt(),
        unanswered = _num((j['response'] as Map?)?['unanswered']).toInt(),
        lostReasons = [
          for (final e in _maps(j['lostReasons'])) (reason: _str(e['reason']), count: _num(e['count']).toInt()),
        ],
        sales = _num((j['totals'] as Map?)?['sales']).toInt(),
        volume = _num((j['totals'] as Map?)?['volume']),
        commission = _num((j['totals'] as Map?)?['commission']),
        visits = j['visits'] == null ? null : _num(j['visits']).toInt(),
        topProperties = [
          for (final e in _maps(j['topProperties']))
            (title: _str(e['title']), views: _num(e['views']).toInt(), leads: _num(e['leads']).toInt()),
        ],
        campaigns = [
          for (final e in _maps(j['campaigns']))
            (name: _str(e['name']), views: _num(e['views']).toInt(), leads: _num(e['leads']).toInt()),
        ];
}

class ImobDealsRepository {
  final ConvexClient _client;
  final String? tenantSlug;
  ImobDealsRepository(this._client, this.tenantSlug);

  Map<String, dynamic> _args(Map<String, dynamic> data) => {...data, 'tenantSlug': ?tenantSlug};

  Future<List<ImobProposal>> listProposals(String leadId) async =>
      _maps(await _client.query('imob:listProposals', _args({'leadId': leadId}))).map(ImobProposal.fromJson).toList();

  Future<void> createProposal(Map<String, dynamic> data) => _client.mutation('imob:createProposal', _args(data));

  Future<void> decideProposal(String id, String status, {String? brokerPercent, String? commissionPercent}) =>
      _client.mutation('imob:decideProposal', _args({
        'id': id,
        'status': status,
        'brokerPercent': ?brokerPercent,
        'commissionPercent': ?commissionPercent,
      }));

  Future<ImobOwner> getOwner(String propertyId) async => ImobOwner.fromJson(
      Map<String, dynamic>.from(await _client.query('imob:getPropertyOwner', _args({'propertyId': propertyId})) as Map));

  Future<void> saveOwner(Map<String, dynamic> data) => _client.mutation('imob:savePropertyOwner', _args(data));

  Future<ImobDashboard> dashboard(int days) async => ImobDashboard.fromJson(
      Map<String, dynamic>.from(await _client.query('imob:getDashboard', _args({'days': days})) as Map));
}

final imobDealsRepositoryProvider = Provider<ImobDealsRepository>(
    (ref) => ImobDealsRepository(ref.watch(convexClientProvider), ref.watch(imobActingTenantSlugProvider)));

final imobProposalsProvider = FutureProvider.autoDispose.family<List<ImobProposal>, String>(
    (ref, leadId) => ref.watch(imobDealsRepositoryProvider).listProposals(leadId));

final imobDashboardProvider = FutureProvider.autoDispose.family<ImobDashboard, int>(
    (ref, days) => ref.watch(imobDealsRepositoryProvider).dashboard(days));

/// Itens das metas do mês: (chave da meta, chave do realizado, nome).
const kImobGoalItems = <(String, String, String)>[
  ('captures', 'captured', 'Captação'),
  ('clients', 'newClients', 'Novos clientes'),
  ('visits', 'visited', 'Visitas'),
  ('proposals', 'proposed', 'Propostas'),
  ('sales', 'sold', 'Fechamentos'),
];

/// Meta e realizado por chave de [kImobGoalItems].
typedef ImobGoals = Map<String, int>;

/// Falha (ex.: API ainda sem metas) faz o painel esconder o bloco.
final imobGoalsProvider = FutureProvider.autoDispose<ImobGoals>((ref) async {
  final repo = ref.watch(imobDealsRepositoryProvider);
  final j = Map<String, dynamic>.from(await repo._client.query('imob:getGoals', repo._args({})) as Map);
  return {for (final e in j.entries) e.key: _num(e.value).toInt()};
});

Future<void> imobSaveGoals(ImobDealsRepository repo, Map<String, int> targets) =>
    repo._client.mutation('imob:saveGoals', repo._args(targets));
