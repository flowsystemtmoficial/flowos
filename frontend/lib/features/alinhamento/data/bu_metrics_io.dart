import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:flow_os/core/network/convex_client.dart';

/// Um mês do DRE (caixa realizado) de uma BU.
class BuDreMonth {
  final String mes; // 'YYYY-MM'
  final double receita;
  final double custo;
  final double resultado;
  const BuDreMonth({required this.mes, required this.receita, required this.custo, required this.resultado});
}

/// Meta de uma BU e o quanto já foi realizado.
class BuTarget {
  final String id;
  final String metric;
  final double alvo;
  final double? realizado;
  final double? progressoPct;
  final String dueOn;
  final bool atingida;
  final bool atrasada;
  const BuTarget({
    required this.id,
    required this.metric,
    required this.alvo,
    required this.realizado,
    required this.progressoPct,
    required this.dueOn,
    required this.atingida,
    required this.atrasada,
  });
}

/// Métricas que aceitam meta (chave do servidor, rótulo, é dinheiro).
const kBuTargetMetrics = <(String, String, bool)>[
  ('mrr', 'MRR', true),
  ('clientesAtivos', 'Clientes ativos', false),
  ('margemMensal', 'Margem mensal', true),
  ('leads30d', 'Leads (30 dias)', false),
];

/// Estágios da BU (chave do servidor, rótulo).
const kBuStages = <(String, String)>[
  ('ideia', 'Ideia'),
  ('validacao', 'Validação'),
  ('tracao', 'Tração'),
  ('escala', 'Escala'),
];

/// KPIs padrão de uma BU (infraestrutura de IA). Campos nulos = a BU não tem esse dado.
class BuMetrics {
  final double mrr;
  final int clientesAtivos;
  final int clientesTotal;
  final int? emTeste;
  final int inadimplentes;
  final int? leads30d;
  final double custoMensal;
  final double margemMensal;
  final double? margemPct;
  final int tarefasAbertas;
  final int tarefasAtrasadas;
  final bool temOperacao;
  final List<BuDreMonth> dre;
  final String observacao;
  final String key;
  final String nome;
  final String responsavel;
  final String estagio;
  final List<BuTarget> metas;

  const BuMetrics({
    required this.key,
    required this.nome,
    required this.responsavel,
    required this.estagio,
    required this.metas,
    required this.mrr,
    required this.clientesAtivos,
    required this.clientesTotal,
    required this.emTeste,
    required this.inadimplentes,
    required this.leads30d,
    required this.custoMensal,
    required this.margemMensal,
    required this.margemPct,
    required this.tarefasAbertas,
    required this.tarefasAtrasadas,
    required this.temOperacao,
    required this.dre,
    required this.observacao,
  });

  factory BuMetrics.fromJson(Map<String, dynamic> j) {
    final k = Map<String, dynamic>.from((j['kpis'] as Map?) ?? const {});
    double d(Object? v) => (v is num) ? v.toDouble() : double.tryParse('$v') ?? 0;
    int i(Object? v) => (v is num) ? v.toInt() : int.tryParse('$v') ?? 0;
    int? iN(Object? v) => v == null ? null : i(v);
    final perfil = Map<String, dynamic>.from((j['perfil'] as Map?) ?? const {});
    return BuMetrics(
      key: '${j['key'] ?? ''}',
      nome: '${j['nome'] ?? ''}',
      responsavel: '${perfil['responsavel'] ?? ''}',
      estagio: '${perfil['estagio'] ?? 'ideia'}',
      metas: [
        for (final t in (j['metas'] as List? ?? const []))
          if (t is Map)
            BuTarget(
              id: '${t['id']}',
              metric: '${t['metric']}',
              alvo: d(t['alvo']),
              realizado: t['realizado'] == null ? null : d(t['realizado']),
              progressoPct: t['progressoPct'] == null ? null : d(t['progressoPct']),
              dueOn: '${t['dueOn']}',
              atingida: t['atingida'] == true,
              atrasada: t['atrasada'] == true,
            ),
      ],
      mrr: d(k['mrr']),
      clientesAtivos: i(k['clientesAtivos']),
      clientesTotal: i(k['clientesTotal']),
      emTeste: iN(k['emTeste']),
      inadimplentes: i(k['inadimplentes']),
      leads30d: iN(k['leads30d']),
      custoMensal: d(k['custoMensal']),
      margemMensal: d(k['margemMensal']),
      margemPct: k['margemPct'] == null ? null : d(k['margemPct']),
      tarefasAbertas: i(k['tarefasAbertas']),
      tarefasAtrasadas: i(k['tarefasAtrasadas']),
      temOperacao: j['temOperacao'] == true,
      dre: [
        for (final m in (j['dre'] as List? ?? const []))
          if (m is Map)
            BuDreMonth(
              mes: '${m['mes']}',
              receita: d(m['receita']),
              custo: d(m['custo']),
              resultado: d(m['resultado']),
            ),
      ],
      observacao: '${j['observacao'] ?? ''}',
    );
  }
}

/// Totais das BUs no painel consolidado.
class BuTotals {
  final double mrr;
  final double custoMensal;
  final double margemMensal;
  final int clientesAtivos;
  final int inadimplentes;
  final int tarefasAtrasadas;
  final int metasAtrasadas;
  const BuTotals({
    required this.mrr,
    required this.custoMensal,
    required this.margemMensal,
    required this.clientesAtivos,
    required this.inadimplentes,
    required this.tarefasAtrasadas,
    required this.metasAtrasadas,
  });

  factory BuTotals.fromJson(Map<String, dynamic> j) {
    double d(Object? v) => (v is num) ? v.toDouble() : double.tryParse('$v') ?? 0;
    int i(Object? v) => (v is num) ? v.toInt() : int.tryParse('$v') ?? 0;
    return BuTotals(
      mrr: d(j['mrr']),
      custoMensal: d(j['custoMensal']),
      margemMensal: d(j['margemMensal']),
      clientesAtivos: i(j['clientesAtivos']),
      inadimplentes: i(j['inadimplentes']),
      tarefasAtrasadas: i(j['tarefasAtrasadas']),
      metasAtrasadas: i(j['metasAtrasadas']),
    );
  }
}

class BuOverview {
  final List<BuMetrics> bus;
  final BuTotals total;
  /// Percentual do lucro da empresa pago ao dono (0 a 100).
  final double ownerSharePct;
  const BuOverview({required this.bus, required this.total, this.ownerSharePct = 0});
}

class BuMetricsApi {
  final ConvexClient _c;
  BuMetricsApi(this._c);

  Future<BuMetrics> load(String infraKey) async {
    final res = await _c.query('alinhamento:getBuMetrics', {'key': infraKey});
    return BuMetrics.fromJson(Map<String, dynamic>.from(res as Map));
  }

  Future<BuOverview> overview() async {
    final m = Map<String, dynamic>.from(await _c.query('alinhamento:getBuOverview', {}) as Map);
    return BuOverview(
      bus: [for (final b in (m['bus'] as List? ?? const [])) BuMetrics.fromJson(Map<String, dynamic>.from(b as Map))],
      total: BuTotals.fromJson(Map<String, dynamic>.from((m['total'] as Map?) ?? const {})),
      ownerSharePct: (m['ownerSharePct'] as num?)?.toDouble() ?? 0,
    );
  }

  Future<void> saveOwnerShare(double pct) => _c.mutation('alinhamento:saveOwnerShare', {'pct': pct});

  Future<void> saveTarget(String key, {required String metric, required double target, required String dueOn, String note = ''}) =>
      _c.mutation('alinhamento:saveBuTarget', {'key': key, 'metric': metric, 'target': target, 'dueOn': dueOn, 'note': note});

  Future<void> removeTarget(String key, String id) => _c.mutation('alinhamento:removeBuTarget', {'key': key, 'id': id});

  Future<void> saveProfile(String key, {required String responsible, required String stage}) =>
      _c.mutation('alinhamento:saveBuProfile', {'key': key, 'responsible': responsible, 'stage': stage});
}

final buMetricsApiProvider = Provider<BuMetricsApi>((ref) => BuMetricsApi(ref.watch(convexClientProvider)));
