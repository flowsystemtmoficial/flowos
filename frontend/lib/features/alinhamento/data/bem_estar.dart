/// Bem-estar: tríade da maestria humana (corpo · mente · espírito), KPIs do sono, diário de sonhos,
/// diário de gratidão e fitness. Backend: `alinhamento_bemestar_routes.js`.
library;

import 'gratidao.dart';

int _int(dynamic v) => v == null ? 0 : (v as num).toInt();
int? _intN(dynamic v) => v == null ? null : (v as num).toInt();
double? _dblN(dynamic v) => v == null ? null : (v as num).toDouble();
Map<String, dynamic> _map(dynamic v) => Map<String, dynamic>.from((v as Map?) ?? const {});
List<Map<String, dynamic>> _lista(dynamic v) => [for (final e in (v as List?) ?? const []) _map(e)];
List<String> _strs(dynamic v) => [for (final e in (v as List?) ?? const []) e.toString()];
DateTime? _date(dynamic v) => v == null ? null : DateTime.tryParse(v as String);

typedef ComponenteTriade = ({String label, int? valor});

List<ComponenteTriade> _comps(dynamic v) => [
  for (final c in _lista(v)) (label: (c['label'] as String?) ?? '', valor: _intN(c['valor'])),
];

typedef PilarTriade = ({
  String chave,
  String titulo,
  String subtitulo,
  String emoji,
  int? score,
  String dica,
  List<ComponenteTriade> componentes,
});

/// Conexão entre dois vértices (Alta Performance, Inteligência Infinita, Intuição).
typedef ConexaoTriade = ({
  String chave,
  String de,
  String ate,
  String titulo,
  String emoji,
  int? score,
  int? pratica,
  String dica,
  List<ComponenteTriade> componentes,
});

typedef NoiteSono = ({
  DateTime? dia,
  String diaSemana,
  double? horas,
  double? ciclos,
  String status,
  String? dormi,
  String? acordei,
  String? observacoes,
});

class KpisSono {
  final double metaHoras;
  final double? media7;
  final double? media30;
  final double? ciclosMedio;
  final int? pctNaMeta;
  final String? horaDormirMedia;
  final String? horaAcordarMedia;
  final int? regularidadeMin;
  final String regularidade;
  final int noitesRegistradas;
  final List<NoiteSono> noites;
  final List<String> alertas;

  const KpisSono({
    required this.metaHoras,
    required this.media7,
    required this.media30,
    required this.ciclosMedio,
    required this.pctNaMeta,
    required this.horaDormirMedia,
    required this.horaAcordarMedia,
    required this.regularidadeMin,
    required this.regularidade,
    required this.noitesRegistradas,
    required this.noites,
    required this.alertas,
  });

  factory KpisSono.fromJson(Map<String, dynamic> j) => KpisSono(
    metaHoras: _dblN(j['metaHoras']) ?? 8,
    media7: _dblN(j['media7']),
    media30: _dblN(j['media30']),
    ciclosMedio: _dblN(j['ciclosMedio']),
    pctNaMeta: _intN(j['pctNaMeta']),
    horaDormirMedia: j['horaDormirMedia'] as String?,
    horaAcordarMedia: j['horaAcordarMedia'] as String?,
    regularidadeMin: _intN(j['regularidadeMin']),
    regularidade: (j['regularidade'] as String?) ?? '⚪',
    noitesRegistradas: _int(j['noitesRegistradas']),
    noites: [
      for (final n in _lista(j['noites']))
        (
          dia: _date(n['dia']),
          diaSemana: (n['diaSemana'] as String?) ?? '',
          horas: _dblN(n['horas']),
          ciclos: _dblN(n['ciclos']),
          status: (n['status'] as String?) ?? '⚪',
          dormi: n['dormi'] as String?,
          acordei: n['acordei'] as String?,
          observacoes: n['observacoes'] as String?,
        ),
    ],
    alertas: _strs(j['alertas']),
  );
}

class BemEstar {
  final List<PilarTriade> triade;
  final List<ConexaoTriade> conexoes;
  final int? equilibrio;
  final String zona;
  final int diasRegistrados7;
  final KpisSono sono;
  final StatsGratidao gratidaoGeral;
  final List<Gratidao> maioresAlegrias;
  final List<({DateTime? dia, String id, String titulo, String? icone, String? nota})> gratidaoRecentes;
  final List<({DateTime? dia, String texto})> gratidaoTextos;
  final List<({DateTime? dia, String sonho, String? observacoes})> sonhos;
  final ({
    int corridas,
    double km,
    int diasTreino,
    int minutosTreino,
    double? aguaMedia,
    double? metaAgua,
    int? kcalMedia,
    int? metaKcal,
    int? pctRefeicoesSaudaveis,
  })
  fitness;

  const BemEstar({
    required this.triade,
    this.conexoes = const [],
    required this.equilibrio,
    required this.zona,
    required this.diasRegistrados7,
    required this.sono,
    required this.gratidaoGeral,
    required this.maioresAlegrias,
    required this.gratidaoRecentes,
    required this.gratidaoTextos,
    required this.sonhos,
    required this.fitness,
  });

  factory BemEstar.fromJson(Map<String, dynamic> j) {
    final g = _map(j['gratidao']);
    final f = _map(j['fitness']);
    return BemEstar(
      triade: [
        for (final t in _lista(j['triade']))
          (
            chave: (t['chave'] as String?) ?? '',
            titulo: (t['titulo'] as String?) ?? '',
            subtitulo: (t['subtitulo'] as String?) ?? '',
            emoji: (t['emoji'] as String?) ?? '',
            score: _intN(t['score']),
            dica: (t['dica'] as String?) ?? '',
            componentes: _comps(t['componentes']),
          ),
      ],
      conexoes: [
        for (final c in _lista(j['conexoes']))
          (
            chave: (c['chave'] as String?) ?? '',
            de: (c['de'] as String?) ?? '',
            ate: (c['ate'] as String?) ?? '',
            titulo: (c['titulo'] as String?) ?? '',
            emoji: (c['emoji'] as String?) ?? '',
            score: _intN(c['score']),
            pratica: _intN(c['pratica']),
            dica: (c['dica'] as String?) ?? '',
            componentes: _comps(c['componentes']),
          ),
      ],
      equilibrio: _intN(j['equilibrio']),
      zona: (j['zona'] as String?) ?? '',
      diasRegistrados7: _int(j['diasRegistrados7']),
      sono: KpisSono.fromJson(_map(j['sono'])),
      gratidaoGeral: StatsGratidao.fromJson(_map(g['geral'])),
      maioresAlegrias: _lista(g['maioresAlegrias']).map(Gratidao.fromJson).toList(),
      gratidaoRecentes: [
        for (final r in _lista(g['recentes']))
          (
            dia: _date(r['dia']),
            id: (r['_id'] as String?) ?? '',
            titulo: (r['titulo'] as String?) ?? '',
            icone: r['icone'] as String?,
            nota: r['nota'] as String?,
          ),
      ],
      gratidaoTextos: [
        for (final t in _lista(g['textos'])) (dia: _date(t['dia']), texto: (t['texto'] as String?) ?? ''),
      ],
      sonhos: [
        for (final s in _lista(j['sonhos']))
          (dia: _date(s['dia']), sonho: (s['sonho'] as String?) ?? '', observacoes: s['observacoes'] as String?),
      ],
      fitness: (
        corridas: _int(f['corridas']),
        km: _dblN(f['km']) ?? 0,
        diasTreino: _int(f['diasTreino']),
        minutosTreino: _int(f['minutosTreino']),
        aguaMedia: _dblN(f['aguaMedia']),
        metaAgua: _dblN(f['metaAgua']),
        kcalMedia: _intN(f['kcalMedia']),
        metaKcal: _intN(f['metaKcal']),
        pctRefeicoesSaudaveis: _intN(f['pctRefeicoesSaudaveis']),
      ),
    );
  }
}
