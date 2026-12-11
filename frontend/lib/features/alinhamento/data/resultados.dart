// Ciclos de Revisão & Ciclo de Resultados 🎯 — pilha de revisões, feedbacks e refinamento dos processos.

List<Map<String, dynamic>> _maps(dynamic v) =>
    ((v as List?) ?? const []).map((e) => Map<String, dynamic>.from(e as Map)).toList();

Map<String, dynamic> _map(dynamic v) => Map<String, dynamic>.from((v as Map?) ?? const {});

List<String> _strs(dynamic v) => ((v as List?) ?? const []).map((e) => e.toString()).toList();

class NivelRevisao {
  final String nivel;
  final String emoji;
  final String titulo;
  final String foco;
  final String periodo;
  final bool revisado;
  final bool pendente;
  final num? nota;
  final String rota;
  final List<String> resumo;
  final int? execucao;
  final int? anterior;

  const NivelRevisao({
    required this.nivel,
    required this.emoji,
    required this.titulo,
    required this.foco,
    required this.periodo,
    required this.revisado,
    required this.pendente,
    this.nota,
    required this.rota,
    required this.resumo,
    this.execucao,
    this.anterior,
  });

  factory NivelRevisao.fromJson(Map<String, dynamic> j) => NivelRevisao(
    nivel: (j['nivel'] as String?) ?? '',
    emoji: (j['emoji'] as String?) ?? '•',
    titulo: (j['titulo'] as String?) ?? '',
    foco: (j['foco'] as String?) ?? 'execucao',
    periodo: (j['periodo'] as String?) ?? '',
    revisado: j['revisado'] == true,
    pendente: j['pendente'] == true,
    nota: j['nota'] as num?,
    rota: (j['rota'] as String?) ?? '/alinhamento/resultados',
    resumo: _strs(j['resumo']),
    execucao: (j['execucao'] as num?)?.toInt(),
    anterior: (j['anterior'] as num?)?.toInt(),
  );

  int? get tendencia => execucao == null || anterior == null ? null : execucao! - anterior!;
}

class EtapaResultado {
  final int n;
  final String chave;
  final String emoji;
  final String titulo;
  final bool ok;
  final String detalhe;
  final String rota;
  const EtapaResultado(this.n, this.chave, this.emoji, this.titulo, this.ok, this.detalhe, this.rota);

  factory EtapaResultado.fromJson(Map<String, dynamic> j) => EtapaResultado(
    (j['n'] as num?)?.toInt() ?? 0,
    (j['chave'] as String?) ?? '',
    (j['emoji'] as String?) ?? '•',
    (j['titulo'] as String?) ?? '',
    j['ok'] == true,
    (j['detalhe'] as String?) ?? '',
    (j['rota'] as String?) ?? '/alinhamento/resultados',
  );
}

class CiclosResultados {
  final List<NivelRevisao> pilha;
  final List<({String nivel, String emoji, String titulo, List<String> itens})> cascata;
  final List<String> alertas;
  final List<EtapaResultado> etapas;
  final String etapaAtual;
  final List<({String emoji, String texto, String? rota})> lembretes;
  final Map<String, dynamic> refinamentos;

  const CiclosResultados(
    this.pilha,
    this.cascata,
    this.alertas,
    this.etapas,
    this.etapaAtual,
    this.lembretes,
    this.refinamentos,
  );

  factory CiclosResultados.fromJson(Map<String, dynamic> j) => CiclosResultados(
    _maps(j['pilha']).map(NivelRevisao.fromJson).toList(),
    [
      for (final c in _maps(j['cascata']))
        (
          nivel: (c['nivel'] as String?) ?? '',
          emoji: (c['emoji'] as String?) ?? '•',
          titulo: (c['titulo'] as String?) ?? '',
          itens: _strs(c['itens']),
        ),
    ],
    _strs(j['alertas']),
    _maps(j['etapas']).map(EtapaResultado.fromJson).toList(),
    (j['etapaAtual'] as String?) ?? 'execucao',
    [
      for (final l in _maps(j['lembretes']))
        (emoji: (l['emoji'] as String?) ?? '•', texto: (l['texto'] as String?) ?? '', rota: l['rota'] as String?),
    ],
    _map(j['refinamentos']),
  );
}

class RevisaoMensal {
  final Map<String, dynamic> j;
  const RevisaoMensal(this.j);

  String get mes => (j['mes'] as String?) ?? '';
  String get titulo => (j['titulo'] as String?) ?? '';
  String get proximo => (j['proximo'] as String?) ?? '';
  String get anterior => (j['anterior'] as String?) ?? '';
  List<Map<String, dynamic>> get semanas => _maps(j['semanas']);
  Map<String, dynamic> m(String k) => _map(j[k]);
  num? n(String k) => j[k] as num?;
  List<Map<String, dynamic>> get vitorias => _maps(j['vitorias']);
  List<Map<String, dynamic>> get metas => _maps(j['metas']);
  Map<String, dynamic>? get revisao => j['revisao'] is Map ? _map(j['revisao']) : null;
  List<({String id, String titulo})> get opcoesMetas => [
    for (final o in _maps(j['opcoesMetas'])) (id: o['_id'] as String, titulo: (o['titulo'] as String?) ?? ''),
  ];
  int get diasCompletos => (j['diasCompletos'] as num?)?.toInt() ?? 0;
}

class Refinamento {
  final String id;
  final String origem;
  final String origemLabel;
  final String texto;
  final String? tipo;
  final String status;
  final String? dia;
  const Refinamento(this.id, this.origem, this.origemLabel, this.texto, this.tipo, this.status, this.dia);

  factory Refinamento.fromJson(Map<String, dynamic> j) => Refinamento(
    j['_id'] as String,
    (j['origem'] as String?) ?? '',
    (j['origemLabel'] as String?) ?? '',
    (j['texto'] as String?) ?? '',
    j['tipo'] as String?,
    (j['status'] as String?) ?? 'novo',
    j['dia'] as String?,
  );
}

const kTiposRefinamento = <(String, String)>[
  ('kaizen', '🏭 Kaizen'),
  ('habito', '🔁 Ajuste de hábito'),
  ('regra', '📏 Nova regra'),
  ('padrao', '📐 Padrão'),
];
