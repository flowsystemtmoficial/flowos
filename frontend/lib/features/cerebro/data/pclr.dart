// Fluxograma PCLR 🔁 — metas anuais → pesquisa → captura → lapidação → repetição espaçada → aplicação.

List<Map<String, dynamic>> _maps(dynamic v) =>
    ((v as List?) ?? const []).map((e) => Map<String, dynamic>.from(e as Map)).toList();

int _int(dynamic v) => (v as num?)?.toInt() ?? 0;

class EtapaPclr {
  final String chave;
  final String titulo;
  final String emoji;
  final String rota;
  final int total;
  final String detalhe;
  final String? gargalo;

  const EtapaPclr({
    required this.chave,
    required this.titulo,
    required this.emoji,
    required this.rota,
    required this.total,
    required this.detalhe,
    this.gargalo,
  });

  factory EtapaPclr.fromJson(Map<String, dynamic> j) => EtapaPclr(
    chave: (j['chave'] as String?) ?? '',
    titulo: (j['titulo'] as String?) ?? '',
    emoji: (j['emoji'] as String?) ?? '•',
    rota: (j['rota'] as String?) ?? '/cerebro/mais',
    total: _int(j['total']),
    detalhe: (j['detalhe'] as String?) ?? '',
    gargalo: j['gargalo'] as String?,
  );
}

class CamadaPclr {
  final int n;
  final String titulo;
  final int total;
  final String rota;
  const CamadaPclr(this.n, this.titulo, this.total, this.rota);

  factory CamadaPclr.fromJson(Map<String, dynamic> j) => CamadaPclr(
    _int(j['n']),
    (j['titulo'] as String?) ?? '',
    _int(j['total']),
    (j['rota'] as String?) ?? '/cerebro/mais',
  );
}

class PainelPclr {
  final List<EtapaPclr> etapas;
  final List<CamadaPclr> camadas;
  final int pesquisasGeradas;
  final int disciplinas;
  final int avaliacoesProximas;

  const PainelPclr(this.etapas, this.camadas, this.pesquisasGeradas, this.disciplinas, this.avaliacoesProximas);

  factory PainelPclr.fromJson(Map<String, dynamic> j) {
    final ciclo = Map<String, dynamic>.from((j['ciclo'] as Map?) ?? const {});
    final acad = Map<String, dynamic>.from((j['academico'] as Map?) ?? const {});
    return PainelPclr(
      _maps(j['etapas']).map(EtapaPclr.fromJson).toList(),
      _maps(j['camadas']).map(CamadaPclr.fromJson).toList(),
      _int(ciclo['pesquisasGeradas']),
      _int(acad['disciplinas']),
      _int(acad['avaliacoesProximas']),
    );
  }

  int get gargalos => etapas.where((e) => e.gargalo != null).length;
}

// ── Metas anuais (Triforce) ──

class ItemMeta {
  final String tipo;
  final String id;
  final String titulo;
  final String metaId;
  const ItemMeta(this.tipo, this.id, this.titulo, this.metaId);

  factory ItemMeta.fromJson(Map<String, dynamic> j) => ItemMeta(
    (j['tipo'] as String?) ?? '',
    (j['id'] as String?) ?? '',
    (j['titulo'] as String?) ?? '',
    (j['metaId'] as String?) ?? '',
  );
}

class MetaAnual {
  final String id;
  final String titulo;
  final int progresso;
  final bool foco;
  final List<ItemMeta> itens;
  const MetaAnual(this.id, this.titulo, this.progresso, this.foco, this.itens);

  factory MetaAnual.fromJson(Map<String, dynamic> j) => MetaAnual(
    j['_id'] as String,
    (j['titulo'] as String?) ?? '',
    _int(j['progresso']),
    j['foco'] == true,
    _maps(j['itens']).map(ItemMeta.fromJson).toList(),
  );
}

class MetasAnuaisPayload {
  final List<MetaAnual> metas;
  final List<ItemMeta> vinculos;
  const MetasAnuaisPayload(this.metas, this.vinculos);

  factory MetasAnuaisPayload.fromJson(Map<String, dynamic> j) => MetasAnuaisPayload(
    _maps(j['metas']).map(MetaAnual.fromJson).toList(),
    _maps(j['vinculos']).map(ItemMeta.fromJson).toList(),
  );

  String? metaDe(String tipo, String id) {
    for (final v in vinculos) {
      if (v.tipo == tipo && v.id == id) return v.metaId;
    }
    return null;
  }
}

class EstudosDaMeta {
  final List<Map<String, dynamic>> mestres;
  final List<Map<String, dynamic>> materiais;
  final List<Map<String, dynamic>> glossario;
  final List<String> topicos;
  final List<Map<String, dynamic>> habilidades;
  const EstudosDaMeta(this.mestres, this.materiais, this.glossario, this.topicos, this.habilidades);

  factory EstudosDaMeta.fromJson(Map<String, dynamic> j) => EstudosDaMeta(
    _maps(j['mestres']),
    _maps(j['materiais']),
    _maps(j['glossario']),
    ((j['topicos'] as List?) ?? const []).map((e) => e.toString()).toList(),
    _maps(j['habilidades']),
  );

  bool get vazio => materiais.isEmpty && mestres.isEmpty;
}

// ── Vida Acadêmica ──

const kTiposDisciplina = <(String, String)>[
  ('faculdade', '🎓 Faculdade'),
  ('pos', '📜 Pós'),
  ('mestrado', '🔬 Mestrado'),
  ('certificacao', '🏅 Certificação'),
  ('idioma', '🌎 Idioma'),
  ('curso_livre', '📘 Curso livre'),
  ('outro', '• Outro'),
];

const kStatusDisciplina = <(String, String)>[
  ('planejada', '🗓 Planejada'),
  ('cursando', '📖 Cursando'),
  ('concluida', '✅ Concluída'),
  ('trancada', '⏸ Trancada'),
];

const kTiposAvaliacao = <(String, String)>[
  ('prova', '📝 Prova'),
  ('trabalho', '📄 Trabalho'),
  ('seminario', '🎤 Seminário'),
  ('projeto', '🛠 Projeto'),
  ('exercicio', '✏️ Exercício'),
  ('outro', '• Outro'),
];

String rotuloDe(List<(String, String)> lista, String? api) {
  for (final (a, l) in lista) {
    if (a == api) return l;
  }
  return api ?? '';
}

class Avaliacao {
  final String id;
  final String disciplinaId;
  final String titulo;
  final String? tipo;
  final String? data;
  final double? peso;
  final double? nota;
  final double? notaMax;
  final String? disciplina;

  const Avaliacao({
    required this.id,
    required this.disciplinaId,
    required this.titulo,
    this.tipo,
    this.data,
    this.peso,
    this.nota,
    this.notaMax,
    this.disciplina,
  });

  factory Avaliacao.fromJson(Map<String, dynamic> j) => Avaliacao(
    id: j['_id'] as String,
    disciplinaId: (j['disciplinaId'] as String?) ?? '',
    titulo: (j['titulo'] as String?) ?? '',
    tipo: j['tipo'] as String?,
    data: j['data'] as String?,
    peso: (j['peso'] as num?)?.toDouble(),
    nota: (j['nota'] as num?)?.toDouble(),
    notaMax: (j['notaMax'] as num?)?.toDouble(),
    disciplina: j['disciplina'] as String?,
  );
}

class Disciplina {
  final String id;
  final String nome;
  final String? instituicao;
  final String? tipo;
  final String? periodo;
  final String? professor;
  final String status;
  final List<String> topicos;
  final String? notas;
  final List<Avaliacao> avaliacoes;
  final double? media;
  final Avaliacao? proxima;
  final int? diasProxima;

  const Disciplina({
    required this.id,
    required this.nome,
    this.instituicao,
    this.tipo,
    this.periodo,
    this.professor,
    required this.status,
    this.topicos = const [],
    this.notas,
    this.avaliacoes = const [],
    this.media,
    this.proxima,
    this.diasProxima,
  });

  factory Disciplina.fromJson(Map<String, dynamic> j) => Disciplina(
    id: j['_id'] as String,
    nome: (j['nome'] as String?) ?? '',
    instituicao: j['instituicao'] as String?,
    tipo: j['tipo'] as String?,
    periodo: j['periodo'] as String?,
    professor: j['professor'] as String?,
    status: (j['status'] as String?) ?? 'cursando',
    topicos: ((j['topicos'] as List?) ?? const []).map((e) => e.toString()).toList(),
    notas: j['notas'] as String?,
    avaliacoes: _maps(j['avaliacoes']).map(Avaliacao.fromJson).toList(),
    media: (j['media'] as num?)?.toDouble(),
    proxima: j['proxima'] is Map ? Avaliacao.fromJson(Map<String, dynamic>.from(j['proxima'] as Map)) : null,
    diasProxima: (j['diasProxima'] as num?)?.toInt(),
  );

  /// Prova em até 7 dias: os conceitos dos tópicos entram com prioridade na revisão.
  bool get modoProva => diasProxima != null && diasProxima! <= 7;
}

class VidaAcademica {
  final List<Disciplina> disciplinas;
  final List<Avaliacao> proximas;
  const VidaAcademica(this.disciplinas, this.proximas);

  factory VidaAcademica.fromJson(Map<String, dynamic> j) => VidaAcademica(
    _maps(j['disciplinas']).map(Disciplina.fromJson).toList(),
    _maps(j['proximas']).map(Avaliacao.fromJson).toList(),
  );
}
