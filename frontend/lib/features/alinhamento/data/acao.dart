// Zona de Ação ⚔️ — execução do plano: priorização em 5 camadas + 6 passos da execução diária.

List<Map<String, dynamic>> _maps(dynamic v) =>
    ((v as List?) ?? const []).map((e) => Map<String, dynamic>.from(e as Map)).toList();

Map<String, dynamic> _map(dynamic v) => Map<String, dynamic>.from((v as Map?) ?? const {});

int _int(dynamic v) => (v as num?)?.toInt() ?? 0;
int? _intN(dynamic v) => (v as num?)?.toInt();

class PassoExecucao {
  final String chave;
  final int n;
  final String grupo;
  final String emoji;
  final String titulo;
  final String dica;
  final bool feito;
  const PassoExecucao(this.chave, this.n, this.grupo, this.emoji, this.titulo, this.dica, this.feito);

  factory PassoExecucao.fromJson(Map<String, dynamic> j) => PassoExecucao(
    (j['chave'] as String?) ?? '',
    _int(j['n']),
    (j['grupo'] as String?) ?? 'acao',
    (j['emoji'] as String?) ?? '•',
    (j['titulo'] as String?) ?? '',
    (j['dica'] as String?) ?? '',
    j['feito'] == true,
  );
}

class CamadaPrioridade {
  final int n;
  final String chave;
  final String emoji;
  final String titulo;
  final String pergunta;
  final int max;
  const CamadaPrioridade(this.n, this.chave, this.emoji, this.titulo, this.pergunta, this.max);

  factory CamadaPrioridade.fromJson(Map<String, dynamic> j) => CamadaPrioridade(
    _int(j['n']),
    (j['chave'] as String?) ?? '',
    (j['emoji'] as String?) ?? '•',
    (j['titulo'] as String?) ?? '',
    (j['pergunta'] as String?) ?? '',
    _int(j['max']),
  );
}

class BatalhaPriorizada {
  final String id;
  final String titulo;
  final bool vital;
  final bool top3;
  final String? prazo;
  final bool atrasada;
  final String? horario;
  final int? minutos;
  final String energia;
  final int adiamentos;
  final String? primeiroPasso;
  final String? projeto;
  final String? meta;
  final String quadrante;
  final int camada;
  final String camadaEmoji;
  final String camadaTitulo;
  final String quadranteEmoji;
  final String quadranteTitulo;
  final Map<String, int> camadas;
  final int score;
  final bool sapo;
  final List<String> motivos;

  const BatalhaPriorizada({
    required this.id,
    required this.titulo,
    required this.vital,
    required this.top3,
    this.prazo,
    required this.atrasada,
    this.horario,
    this.minutos,
    required this.energia,
    required this.adiamentos,
    this.primeiroPasso,
    this.projeto,
    this.meta,
    required this.quadrante,
    this.camada = 4,
    this.camadaEmoji = '',
    this.camadaTitulo = '',
    required this.quadranteEmoji,
    required this.quadranteTitulo,
    required this.camadas,
    required this.score,
    required this.sapo,
    required this.motivos,
  });

  factory BatalhaPriorizada.fromJson(Map<String, dynamic> j) {
    final qi = _map(j['quadranteInfo']);
    final ci = _map(j['camadaInfo']);
    return BatalhaPriorizada(
      id: j['_id'] as String,
      titulo: (j['titulo'] as String?) ?? '',
      vital: j['vital'] == true,
      top3: j['top3'] == true,
      prazo: j['prazo'] as String?,
      atrasada: j['atrasada'] == true,
      horario: j['horario'] as String?,
      minutos: _intN(j['minutos']),
      energia: (j['energia'] as String?) ?? 'media',
      adiamentos: _int(j['adiamentos']),
      primeiroPasso: j['primeiroPasso'] as String?,
      projeto: j['projeto'] as String?,
      meta: j['meta'] as String?,
      quadrante: (j['quadrante'] as String?) ?? 'q4',
      camada: _intN(j['camada']) ?? 4,
      camadaEmoji: (ci['emoji'] as String?) ?? '',
      camadaTitulo: (ci['titulo'] as String?) ?? '',
      quadranteEmoji: (qi['emoji'] as String?) ?? '',
      quadranteTitulo: (qi['titulo'] as String?) ?? '',
      camadas: {for (final e in _map(j['camadas']).entries) e.key: _int(e.value)},
      score: _int(j['score']),
      sapo: j['sapo'] == true,
      motivos: ((j['motivos'] as List?) ?? const []).map((e) => e.toString()).toList(),
    );
  }

  String get contexto => [?projeto, ?meta].join(' · ');
}

class IndicadorAcao {
  final String chave;
  final String emoji;
  final String titulo;
  final num? valor;
  final String unidade;
  final bool menorMelhor;
  final String detalhe;
  const IndicadorAcao(this.chave, this.emoji, this.titulo, this.valor, this.unidade, this.menorMelhor, this.detalhe);

  factory IndicadorAcao.fromJson(Map<String, dynamic> j) => IndicadorAcao(
    (j['chave'] as String?) ?? '',
    (j['emoji'] as String?) ?? '•',
    (j['titulo'] as String?) ?? '',
    j['valor'] as num?,
    (j['unidade'] as String?) ?? '',
    j['menorMelhor'] == true,
    (j['detalhe'] as String?) ?? '',
  );
}

class ZonaAcao {
  final String hoje;
  final String periodo;
  final List<PassoExecucao> passos;
  final Map<String, dynamic> dia;
  final List<CamadaPrioridade> camadas;
  final List<BatalhaPriorizada> ranking;
  final List<String> sugestao;
  final String? sapo;
  final List<String> naoFazer;
  final int? capacidadeMin;
  final int? livreMin;
  final List<BatalhaPriorizada> vital3;
  final List<({String id, String titulo})> vencidasHoje;
  final List<Map<String, dynamic>> calendario;
  final List<Map<String, dynamic>> habitosHoje;
  final List<Map<String, dynamic>> planosFoco;
  final List<Map<String, dynamic>> planosAtivos;
  final Map<String, dynamic>? carga;
  final List<Map<String, dynamic>> metas;
  final List<IndicadorAcao> indicadores;
  final List<String> mensagens;
  final List<Map<String, dynamic>> blocosHoje;
  final Map<String, dynamic>? blocoAberto;
  final Map<String, dynamic>? fechamento;
  final Map<String, dynamic>? diario;
  final List<({String id, String nome})> fatores;
  final Map<String, dynamic>? macro;
  final Map<String, dynamic> semana;

  /// Verdadeiro quando o usuário já realizou o Check-in Matinal de hoje.
  bool get checkinMatinalFeito =>
      dia['estresseManha'] != null ||
      dia['ansiedadeManha'] != null ||
      dia['energia'] != null ||
      dia['motivacao'] != null ||
      ((dia['intencao'] as String?)?.trim().isNotEmpty ?? false) ||
      ((dia['sentir'] as String?)?.trim().isNotEmpty ?? false);

  const ZonaAcao({
    required this.hoje,
    required this.periodo,
    required this.passos,
    required this.dia,
    required this.camadas,
    required this.ranking,
    required this.sugestao,
    this.sapo,
    required this.naoFazer,
    this.capacidadeMin,
    this.livreMin,
    required this.vital3,
    required this.vencidasHoje,
    required this.calendario,
    required this.habitosHoje,
    required this.planosFoco,
    required this.planosAtivos,
    this.carga,
    required this.metas,
    required this.indicadores,
    required this.mensagens,
    this.blocosHoje = const [],
    this.blocoAberto,
    this.fechamento,
    this.diario,
    this.fatores = const [],
    this.macro,
    this.semana = const {},
  });

  factory ZonaAcao.fromJson(Map<String, dynamic> j) {
    final ex = _map(j['execucao']);
    final pr = _map(j['priorizacao']);
    final pl = _map(j['planos']);
    return ZonaAcao(
      hoje: (j['hoje'] as String?) ?? '',
      periodo: (j['periodo'] as String?) ?? 'manha',
      passos: _maps(ex['passos']).map(PassoExecucao.fromJson).toList(),
      dia: _map(ex['dia']),
      camadas: _maps(pr['camadas']).map(CamadaPrioridade.fromJson).toList(),
      ranking: _maps(pr['ranking']).map(BatalhaPriorizada.fromJson).toList(),
      sugestao: ((pr['sugestao'] as List?) ?? const []).map((e) => e.toString()).toList(),
      sapo: pr['sapo'] as String?,
      naoFazer: ((pr['naoFazer'] as List?) ?? const []).map((e) => e.toString()).toList(),
      capacidadeMin: _intN(pr['capacidadeMin']),
      livreMin: _intN(pr['livreMin']),
      vital3: _maps(j['vital3']).map(BatalhaPriorizada.fromJson).toList(),
      vencidasHoje: [
        for (final v in _maps(j['vencidasHoje'])) (id: v['_id'] as String, titulo: (v['titulo'] as String?) ?? ''),
      ],
      calendario: _maps(j['calendario']),
      habitosHoje: _maps(j['habitosHoje']),
      planosFoco: _maps(pl['foco']),
      planosAtivos: _maps(pl['ativos']),
      carga: pl['carga'] is Map ? _map(pl['carga']) : null,
      metas: _maps(j['metas']),
      indicadores: _maps(j['indicadores']).map(IndicadorAcao.fromJson).toList(),
      mensagens: ((j['mensagens'] as List?) ?? const []).map((e) => e.toString()).toList(),
      blocosHoje: _maps(ex['blocosHoje']),
      blocoAberto: ex['blocoAberto'] is Map ? _map(ex['blocoAberto']) : null,
      fechamento: ex['fechamento'] is Map ? _map(ex['fechamento']) : null,
      diario: ex['diario'] is Map ? _map(ex['diario']) : null,
      fatores: [for (final f in _maps(ex['fatores'])) (id: f['_id'] as String, nome: (f['nome'] as String?) ?? '')],
      macro: j['macro'] is Map ? _map(j['macro']) : null,
      semana: _map(j['semana']),
    );
  }

  int get passosFeitos => passos.where((p) => p.feito).length;
}
