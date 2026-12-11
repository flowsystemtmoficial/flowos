// Planejamento Semanal com Camadas de Priorização 🎯 (prioridade singular por camadas).

List<Map<String, dynamic>> _maps(dynamic v) =>
    ((v as List?) ?? const []).map((e) => Map<String, dynamic>.from(e as Map)).toList();

Map<String, dynamic> _map(dynamic v) => Map<String, dynamic>.from((v as Map?) ?? const {});

int _int(dynamic v) => (v as num?)?.toInt() ?? 0;

/// Cores das camadas (0 → 4), como no alvo.
const kCoresCamadaSemana = {
  'urgente': 0xFFE11D48,
  'nao_negociavel': 0xFFEA580C,
  'central': 0xFF1F7A68,
  'vital': 0xFF14B8A6,
  'secundaria': 0xFFEAB308,
  'livre': 0xFFEAB308,
};

class CamadaSemana {
  final int n;
  final String chave;
  final String emoji;
  final String titulo;
  final String regra;
  const CamadaSemana(this.n, this.chave, this.emoji, this.titulo, this.regra);

  factory CamadaSemana.fromJson(Map<String, dynamic> j) => CamadaSemana(
    _int(j['n']),
    (j['chave'] as String?) ?? '',
    (j['emoji'] as String?) ?? '•',
    (j['titulo'] as String?) ?? '',
    (j['regra'] as String?) ?? '',
  );
}

class TarefaSemana {
  final String id;
  final String titulo;
  final bool vital;
  final String? prazo;
  final String? dataPrevista;
  final String? horario;
  final int? minutos;
  final bool feita;
  final String? contexto;
  final int adiamentos;

  const TarefaSemana({
    required this.id,
    required this.titulo,
    required this.vital,
    this.prazo,
    this.dataPrevista,
    this.horario,
    this.minutos,
    required this.feita,
    this.contexto,
    required this.adiamentos,
  });

  factory TarefaSemana.fromJson(Map<String, dynamic> j) => TarefaSemana(
    id: j['_id'] as String,
    titulo: (j['titulo'] as String?) ?? '',
    vital: j['vital'] == true,
    prazo: j['prazo'] as String?,
    dataPrevista: j['dataPrevista'] as String?,
    horario: j['horario'] as String?,
    minutos: (j['minutos'] as num?)?.toInt(),
    feita: j['feita'] == true,
    contexto: j['contexto'] as String?,
    adiamentos: _int(j['adiamentos']),
  );
}

class NaoNegociavel {
  final String id;
  final String titulo;
  final String? horario;
  final String? diasFixos;
  final int esperados;
  final int feitos;
  final int ateHoje;
  final int feitosAteHoje;
  const NaoNegociavel(
    this.id,
    this.titulo,
    this.horario,
    this.diasFixos,
    this.esperados,
    this.feitos,
    this.ateHoje,
    this.feitosAteHoje,
  );

  factory NaoNegociavel.fromJson(Map<String, dynamic> j) => NaoNegociavel(
    j['_id'] as String,
    (j['titulo'] as String?) ?? '',
    j['horario'] as String?,
    j['diasFixos'] as String?,
    _int(j['esperados']),
    _int(j['feitos']),
    _int(j['ateHoje']),
    _int(j['feitosAteHoje']),
  );
}

class BlocoSemana {
  final String id;
  final String dia;
  final String? horario;
  final int minutos;
  final bool feito;
  const BlocoSemana(this.id, this.dia, this.horario, this.minutos, this.feito);

  factory BlocoSemana.fromJson(Map<String, dynamic> j) => BlocoSemana(
    j['_id'] as String,
    (j['dia'] as String?) ?? '',
    j['horario'] as String?,
    _int(j['minutos']),
    j['feito'] == true,
  );
}

class ItemGrade {
  final String camada;
  final String id;
  final String? blocoId;
  final String titulo;
  final String? horario;
  final int? minutos;
  final bool feito;
  const ItemGrade(this.camada, this.id, this.blocoId, this.titulo, this.horario, this.minutos, this.feito);

  factory ItemGrade.fromJson(Map<String, dynamic> j) => ItemGrade(
    (j['camada'] as String?) ?? '',
    '${j['id'] ?? ''}',
    j['blocoId'] as String?,
    (j['titulo'] as String?) ?? '',
    j['horario'] as String?,
    (j['minutos'] as num?)?.toInt(),
    j['feito'] == true,
  );
}

class PlanejamentoSemanal {
  final String inicio;
  final String fim;
  final String hoje;
  final List<String> dias;
  final List<CamadaSemana> camadas;
  final bool planejado;
  final List<({int n, String chave, bool ok, String resumo})> passos;
  final List<TarefaSemana> urgentes;
  final List<NaoNegociavel> naoNegociaveis;
  final List<({String id, String titulo, String? horario})> habitos;
  final TarefaSemana? central;
  final String? resultadoCentral;
  final List<BlocoSemana> blocosCentral;
  final List<TarefaSemana> vitais;
  final List<TarefaSemana> secundarias;
  final List<BlocoSemana> blocosLivres;
  final List<TarefaSemana> candidatas;
  final List<({String id, String titulo})> metasFoco;
  final List<({String dia, bool hoje, List<ItemGrade> itens})> grade;
  final Map<String, dynamic> indicadores;
  final List<({String id, String texto})> refinamentos;
  final int? semanaTrimestre;
  final List<({String id, String titulo, String? icone})> projetosFocoTrimestre;

  const PlanejamentoSemanal({
    required this.inicio,
    required this.fim,
    required this.hoje,
    required this.dias,
    required this.camadas,
    required this.planejado,
    required this.passos,
    required this.urgentes,
    required this.naoNegociaveis,
    required this.habitos,
    this.central,
    this.resultadoCentral,
    required this.blocosCentral,
    required this.vitais,
    required this.secundarias,
    required this.blocosLivres,
    required this.candidatas,
    required this.metasFoco,
    required this.grade,
    required this.indicadores,
    this.refinamentos = const [],
    this.semanaTrimestre,
    this.projetosFocoTrimestre = const [],
  });

  factory PlanejamentoSemanal.fromJson(Map<String, dynamic> j) {
    final c = j['central'] is Map ? _map(j['central']) : null;
    return PlanejamentoSemanal(
      inicio: (j['inicio'] as String?) ?? '',
      fim: (j['fim'] as String?) ?? '',
      hoje: (j['hoje'] as String?) ?? '',
      dias: ((j['dias'] as List?) ?? const []).map((e) => e.toString()).toList(),
      camadas: _maps(j['camadas']).map(CamadaSemana.fromJson).toList(),
      planejado: j['planejadoEm'] != null,
      passos: [
        for (final p in _maps(j['passos']))
          (
            n: _int(p['n']),
            chave: (p['chave'] as String?) ?? '',
            ok: p['ok'] == true,
            resumo: (p['resumo'] as String?) ?? '',
          ),
      ],
      urgentes: _maps(j['urgentes']).map(TarefaSemana.fromJson).toList(),
      naoNegociaveis: _maps(j['naoNegociaveis']).map(NaoNegociavel.fromJson).toList(),
      habitos: [
        for (final h in _maps(j['habitos']))
          (id: h['_id'] as String, titulo: (h['titulo'] as String?) ?? '', horario: h['horario'] as String?),
      ],
      central: c == null ? null : TarefaSemana.fromJson(c),
      resultadoCentral: c?['resultado'] as String?,
      blocosCentral: _maps(c?['blocos']).map(BlocoSemana.fromJson).toList(),
      vitais: _maps(j['vitais']).map(TarefaSemana.fromJson).toList(),
      secundarias: _maps(j['secundarias']).map(TarefaSemana.fromJson).toList(),
      blocosLivres: _maps(j['blocosLivres']).map(BlocoSemana.fromJson).toList(),
      candidatas: _maps(j['candidatas']).map(TarefaSemana.fromJson).toList(),
      metasFoco: [
        for (final m in _maps(j['metasFoco'])) (id: m['_id'] as String, titulo: (m['titulo'] as String?) ?? ''),
      ],
      grade: [
        for (final g in _maps(j['grade']))
          (
            dia: (g['dia'] as String?) ?? '',
            hoje: g['hoje'] == true,
            itens: _maps(g['itens']).map(ItemGrade.fromJson).toList(),
          ),
      ],
      indicadores: _map(j['indicadores']),
      refinamentos: [
        for (final r in _maps(j['refinamentos'])) (id: r['_id'] as String, texto: (r['texto'] as String?) ?? ''),
      ],
      semanaTrimestre: (_map(j['trimestre'])['semana'] as num?)?.toInt(),
      projetosFocoTrimestre: [
        for (final p in _maps(_map(j['trimestre'])['projetosFoco']))
          (id: p['_id'] as String, titulo: (p['titulo'] as String?) ?? '', icone: p['icone'] as String?),
      ],
    );
  }

  Map<String, dynamic> ind(String k) => _map(indicadores[k]);
}
