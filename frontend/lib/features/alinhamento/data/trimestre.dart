// Planejamento Trimestral (12 semanas) 📅 — prioridade, expectativa e foco semanal por projeto.

List<Map<String, dynamic>> _maps(dynamic v) =>
    ((v as List?) ?? const []).map((e) => Map<String, dynamic>.from(e as Map)).toList();

Map<String, dynamic> _map(dynamic v) => Map<String, dynamic>.from((v as Map?) ?? const {});

int _int(dynamic v) => (v as num?)?.toInt() ?? 0;

class SemanaTrimestre {
  final int n;
  final String inicio;
  final String fim;
  final bool passada;
  final bool atual;
  const SemanaTrimestre(this.n, this.inicio, this.fim, this.passada, this.atual);

  factory SemanaTrimestre.fromJson(Map<String, dynamic> j) => SemanaTrimestre(
    _int(j['n']),
    (j['inicio'] as String?) ?? '',
    (j['fim'] as String?) ?? '',
    j['passada'] == true,
    j['atual'] == true,
  );
}

class CelulaFoco {
  final int semana;
  final bool planejada;

  /// feito · parcial · nada · null (semana futura)
  final String? execucao;
  const CelulaFoco(this.semana, this.planejada, this.execucao);

  factory CelulaFoco.fromJson(Map<String, dynamic> j) =>
      CelulaFoco(_int(j['semana']), j['planejada'] == true, j['execucao'] as String?);
}

class ProjetoTrimestre {
  final String id;
  final String titulo;
  final String? icone;
  final int ordem;
  final int? expectativaMin;
  final int? expectativaMax;
  final int? expectativa;
  final String tipo;
  final List<int> semanasFoco;
  final List<CelulaFoco> celulas;
  final int? faltamSemanas;
  final int cumpridas;
  final bool atrasado;

  const ProjetoTrimestre({
    required this.id,
    required this.titulo,
    this.icone,
    required this.ordem,
    this.expectativaMin,
    this.expectativaMax,
    this.expectativa,
    required this.tipo,
    required this.semanasFoco,
    required this.celulas,
    this.faltamSemanas,
    required this.cumpridas,
    required this.atrasado,
  });

  factory ProjetoTrimestre.fromJson(Map<String, dynamic> j) => ProjetoTrimestre(
    id: j['_id'] as String,
    titulo: (j['titulo'] as String?) ?? '',
    icone: j['icone'] as String?,
    ordem: _int(j['ordem']),
    expectativaMin: (j['expectativaMin'] as num?)?.toInt(),
    expectativaMax: (j['expectativaMax'] as num?)?.toInt(),
    expectativa: (j['expectativa'] as num?)?.toInt(),
    tipo: (j['tipo'] as String?) ?? 'curto',
    semanasFoco: ((j['semanasFoco'] as List?) ?? const []).map((e) => (e as num).toInt()).toList(),
    celulas: _maps(j['celulas']).map(CelulaFoco.fromJson).toList(),
    faltamSemanas: (j['faltamSemanas'] as num?)?.toInt(),
    cumpridas: _int(j['cumpridas']),
    atrasado: j['atrasado'] == true,
  );

  String get expectativaLabel {
    if (expectativaMin == null && expectativaMax == null) return 'definir';
    if (expectativaMin != null && expectativaMax != null && expectativaMin != expectativaMax) {
      return '$expectativaMin–$expectativaMax sem';
    }
    return '${expectativaMax ?? expectativaMin} sem';
  }
}

class PlanejamentoTrimestral {
  final Map<String, dynamic>? ciclo;
  final int semanaAtual;
  final List<SemanaTrimestre> semanas;
  final List<ProjetoTrimestre> projetos;
  final List<({String id, String titulo, String? icone})> candidatos;
  final List<Map<String, dynamic>> metas;
  final Map<String, dynamic> carga;
  final List<String> alertas;
  final List<String> adiar;
  final Map<String, dynamic> aderencia;
  final List<String> atrasados;
  final List<({String id, String titulo, String status})> ciclos;

  const PlanejamentoTrimestral({
    this.ciclo,
    required this.semanaAtual,
    required this.semanas,
    required this.projetos,
    required this.candidatos,
    required this.metas,
    required this.carga,
    required this.alertas,
    required this.adiar,
    required this.aderencia,
    required this.atrasados,
    required this.ciclos,
  });

  factory PlanejamentoTrimestral.fromJson(Map<String, dynamic> j) => PlanejamentoTrimestral(
    ciclo: j['ciclo'] is Map ? _map(j['ciclo']) : null,
    semanaAtual: _int(j['semanaAtual']),
    semanas: _maps(j['semanas']).map(SemanaTrimestre.fromJson).toList(),
    projetos: _maps(j['projetos']).map(ProjetoTrimestre.fromJson).toList(),
    candidatos: [
      for (final c in _maps(j['candidatos']))
        (id: c['_id'] as String, titulo: (c['titulo'] as String?) ?? '', icone: c['icone'] as String?),
    ],
    metas: _maps(j['metas']),
    carga: _map(j['carga']),
    alertas: ((j['alertas'] as List?) ?? const []).map((e) => e.toString()).toList(),
    adiar: ((j['adiar'] as List?) ?? const []).map((e) => e.toString()).toList(),
    aderencia: _map(j['aderencia']),
    atrasados: ((j['atrasados'] as List?) ?? const []).map((e) => e.toString()).toList(),
    ciclos: [
      for (final c in _maps(j['ciclos']))
        (id: c['_id'] as String, titulo: (c['titulo'] as String?) ?? '', status: (c['status'] as String?) ?? ''),
    ],
  );

  String? get cicloId => ciclo?['_id'] as String?;
  List<int> get focoPorSemana =>
      ((carga['focoPorSemana'] as List?) ?? const []).map((e) => (e as num).toInt()).toList();
  int get maxFocoSemana => _int(carga['maxFocoSemana']) == 0 ? 3 : _int(carga['maxFocoSemana']);
}
