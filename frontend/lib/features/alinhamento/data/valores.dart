/// Direcionamento — Horizonte 8 · Valores & ID: Ideias Governantes, hierarquia de valores,
/// Motivações Centrais, Dharma Code e alinhamento (valores declarados × vividos).
/// Calculado em `alinhamento_valores_routes.js`.
library;

int _int(dynamic v) => v == null ? 0 : (v as num).toInt();
int? _intN(dynamic v) => v == null ? null : (v as num).toInt();
Map<String, dynamic> _map(dynamic v) => Map<String, dynamic>.from((v as Map?) ?? const {});
List<Map<String, dynamic>> _lista(dynamic v) => [for (final e in (v as List?) ?? const []) _map(e)];
List<String> _strs(dynamic v) => [for (final e in (v as List?) ?? const []) e.toString()];
DateTime? _date(dynamic v) {
  if (v is String && v.isNotEmpty) return DateTime.tryParse(v);
  if (v is num) return DateTime.fromMillisecondsSinceEpoch(v.toInt());
  return null;
}

/// Categorias da hierarquia = as 3 forças internas da Motivação Autônoma.
enum CategoriaValor {
  bemEstar('bem_estar', 'Bem-estar', 'Autonomia', '💗'),
  maestria('maestria', 'Maestria', 'Competência', '🧠'),
  legado('legado', 'Legado (Giving Back)', 'Pertencimento', '🧭');

  final String api;
  final String label;
  final String forca;
  final String emoji;
  const CategoriaValor(this.api, this.label, this.forca, this.emoji);

  static CategoriaValor? fromApi(String? v) {
    for (final c in values) {
      if (c.api == v) return c;
    }
    return null;
  }
}

enum TipoValor {
  fim('fim', 'Fim', 'Estado emocional que você busca (ex.: amor, liberdade)'),
  meio('meio', 'Meio', 'Caminho para os estados emocionais (ex.: dinheiro, família)');

  final String api;
  final String label;
  final String dica;
  const TipoValor(this.api, this.label, this.dica);

  static TipoValor? fromApi(String? v) {
    for (final t in values) {
      if (t.api == v) return t;
    }
    return null;
  }
}

/// O que um valor honra: ID, visão/sonho, meta, projeto ou pilar.
enum RefValor {
  identidade('identidade', 'ID Pessoal', '🧬'),
  visao('visao', 'Visão / Sonho', '✨'),
  meta('meta', 'Meta', '🎯'),
  projeto('projeto', 'Projeto', '📁'),
  pilar('pilar', 'Pilar', '🏛️');

  final String api;
  final String label;
  final String emoji;
  const RefValor(this.api, this.label, this.emoji);

  static RefValor? fromApi(String? v) {
    for (final r in values) {
      if (r.api == v) return r;
    }
    return null;
  }
}

typedef LinkValor = ({RefValor tipo, String refId, String titulo, String? icone});

class Valor {
  final String id;
  final String nome;
  final String? emoji;
  final String? declaracao;
  final String? porque;
  final CategoriaValor? categoria;
  final TipoValor? tipo;
  final int ordem;
  final String? origem;
  final String? diaMudanca;
  final bool topo;
  final List<LinkValor> links;
  final int minutos28d;
  final int execucoes28d;
  final int? pctTempo;

  const Valor({
    required this.id,
    required this.nome,
    required this.emoji,
    required this.declaracao,
    required this.porque,
    required this.categoria,
    required this.tipo,
    required this.ordem,
    required this.origem,
    required this.diaMudanca,
    required this.topo,
    required this.links,
    required this.minutos28d,
    required this.execucoes28d,
    required this.pctTempo,
  });

  /// "Eu valorizo X porque …" (a frase original ou montada).
  String get frase => declaracao ?? 'Eu valorizo $nome${porque != null ? ' porque $porque' : ''}';

  factory Valor.fromJson(Map<String, dynamic> j) => Valor(
    id: j['_id'] as String,
    nome: (j['nome'] as String?) ?? '',
    emoji: j['emoji'] as String?,
    declaracao: j['declaracao'] as String?,
    porque: j['porque'] as String?,
    categoria: CategoriaValor.fromApi(j['categoria'] as String?),
    tipo: TipoValor.fromApi(j['tipo'] as String?),
    ordem: _int(j['ordem']),
    origem: j['origem'] as String?,
    diaMudanca: j['diaMudanca'] as String?,
    topo: j['topo'] == true,
    links: [
      for (final l in _lista(j['links']))
        if (RefValor.fromApi(l['refTipo'] as String?) case final t?)
          (tipo: t, refId: l['refId'] as String, titulo: (l['titulo'] as String?) ?? '', icone: l['icone'] as String?),
    ],
    minutos28d: _int(j['minutos28d']),
    execucoes28d: _int(j['execucoes28d']),
    pctTempo: _intN(j['pctTempo']),
  );
}

class Motivacao {
  final String id;
  final String texto;
  final String? destaque;
  final String? detalhe;
  const Motivacao(this.id, this.texto, this.destaque, this.detalhe);

  factory Motivacao.fromJson(Map<String, dynamic> j) =>
      Motivacao(j['_id'] as String, (j['texto'] as String?) ?? '', j['destaque'] as String?, j['detalhe'] as String?);
}

class DharmaEntrada {
  final String id;
  final String decisao;
  final String? reacao;
  final String? sentimento;
  final int? confianca;
  final String? resultado;
  final List<String> valores;
  final Map<String, dynamic>? avaliacao;
  final DateTime? data;

  const DharmaEntrada({
    required this.id,
    required this.decisao,
    required this.reacao,
    required this.sentimento,
    required this.confianca,
    required this.resultado,
    required this.valores,
    required this.avaliacao,
    required this.data,
  });

  factory DharmaEntrada.fromJson(Map<String, dynamic> j) => DharmaEntrada(
    id: j['_id'] as String,
    decisao: (j['decisao'] as String?) ?? '',
    reacao: j['reacao'] as String?,
    sentimento: j['sentimento'] as String?,
    confianca: _intN(j['confianca']),
    resultado: j['resultado'] as String?,
    valores: _strs(j['valores']),
    avaliacao: j['avaliacao'] is Map ? _map(j['avaliacao']) : null,
    data: _date(j['data']),
  );
}

typedef OpcaoValor = ({String id, String titulo, String? icone});

typedef TracoCarater = ({String id, String texto, String? emoji});

class Governantes {
  final String? visao;
  final String? proposito;

  /// Visão Infinita: a causa maior que nunca termina.
  final String? visaoInfinita;
  final List<TracoCarater> tracos;
  final List<Valor> valores;
  final int? score;
  final Map<String, int> componentes;
  final List<String> alertas;
  final List<({String nome, String? emoji, int? pctTempo})> maisVividos;
  final int minutosTotal28d;
  final List<Motivacao> motivacoes;
  final List<DharmaEntrada> dharma;
  final Map<RefValor, List<OpcaoValor>> opcoes;

  const Governantes({
    required this.visao,
    required this.proposito,
    this.visaoInfinita,
    this.tracos = const [],
    required this.valores,
    required this.score,
    required this.componentes,
    required this.alertas,
    required this.maisVividos,
    required this.minutosTotal28d,
    required this.motivacoes,
    required this.dharma,
    required this.opcoes,
  });

  List<Valor> da(CategoriaValor? c) => valores.where((v) => v.categoria == c).toList();

  Valor? valor(String id) {
    for (final v in valores) {
      if (v.id == id) return v;
    }
    return null;
  }

  factory Governantes.fromJson(Map<String, dynamic> j) {
    final g = _map(j['governantes']);
    final op = _map(j['opcoes']);
    return Governantes(
      visao: g['visao'] as String?,
      proposito: g['proposito'] as String?,
      visaoInfinita: g['visaoInfinita'] as String?,
      tracos: [
        for (final t in _lista(j['tracos']))
          (id: t['_id'] as String, texto: (t['texto'] as String?) ?? '', emoji: t['emoji'] as String?),
      ],
      valores: _lista(j['valores']).map(Valor.fromJson).toList(),
      score: _intN(j['score']),
      componentes: {for (final e in _map(j['componentes']).entries) e.key: _int(e.value)},
      alertas: _strs(j['alertas']),
      maisVividos: [
        for (final m in _lista(j['maisVividos']))
          (nome: (m['nome'] as String?) ?? '', emoji: m['emoji'] as String?, pctTempo: _intN(m['pctTempo'])),
      ],
      minutosTotal28d: _int(j['minutosTotal28d']),
      motivacoes: _lista(j['motivacoes']).map(Motivacao.fromJson).toList(),
      dharma: _lista(j['dharma']).map(DharmaEntrada.fromJson).toList(),
      opcoes: {
        for (final r in RefValor.values)
          r: [
            for (final o in _lista(op[r.api]))
              (id: o['_id'] as String, titulo: (o['titulo'] as String?) ?? '', icone: o['icone'] as String?),
          ],
      },
    );
  }
}

/// Prévia da importação de texto.
class PreviaImportacao {
  final List<Map<String, dynamic>> valores;
  final List<Map<String, dynamic>> motivacoes;
  final List<Map<String, dynamic>> dharma;
  final int novos;
  final int repetidos;
  const PreviaImportacao(this.valores, this.motivacoes, this.dharma, this.novos, this.repetidos);

  factory PreviaImportacao.fromJson(Map<String, dynamic> j) => PreviaImportacao(
    _lista(j['valores']),
    _lista(j['motivacoes']),
    _lista(j['dharma']),
    _int(j['novos']),
    _int(j['repetidos']),
  );
}
