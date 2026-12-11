/// Segundo Cérebro: Frases, Insights e Sementes do Conhecimento. Backend: `cerebro_acervo_routes.js`.
library;

import 'livro.dart' show ArquivoLivro;

int _int(dynamic v) => v == null ? 0 : (v as num).toInt();
int? _intN(dynamic v) => v == null ? null : (v as num).toInt();
Map<String, dynamic> _map(dynamic v) => Map<String, dynamic>.from((v as Map?) ?? const {});
List<Map<String, dynamic>> _lista(dynamic v) => [for (final e in (v as List?) ?? const []) _map(e)];
List<String> _strs(dynamic v) => [for (final e in (v as List?) ?? const []) e.toString()];
DateTime? _date(dynamic v) => v == null ? null : DateTime.tryParse(v.toString())?.toLocal();

typedef Opcao = ({String id, String titulo, String? sub});

List<Opcao> _opcoes(dynamic v) => [
  for (final o in _lista(v)) (id: o['_id'] as String, titulo: (o['titulo'] as String?) ?? '', sub: o['sub'] as String?),
];

// ── Frases ──

class Frase {
  final String id;
  final int numero;
  final String texto;
  final String? autor;
  final String? categoria;
  final bool mostrar;
  final int? diaDoAno;
  final bool fixo;
  final String? livroId;
  final String? livro;
  final String? fonteId;
  final String? fonte;
  final String? pesquisaId;
  final String? pesquisa;
  final DateTime? dataCriacao;

  const Frase({
    required this.id,
    required this.numero,
    required this.texto,
    this.autor,
    this.categoria,
    this.mostrar = true,
    this.diaDoAno,
    this.fixo = false,
    this.livroId,
    this.livro,
    this.fonteId,
    this.fonte,
    this.pesquisaId,
    this.pesquisa,
    this.dataCriacao,
  });

  factory Frase.fromJson(Map<String, dynamic> j) => Frase(
    id: j['_id'] as String,
    numero: _int(j['numero']),
    texto: (j['texto'] as String?) ?? '',
    autor: j['autor'] as String?,
    categoria: j['categoria'] as String?,
    mostrar: j['mostrar'] != false,
    diaDoAno: _intN(j['diaDoAno']),
    fixo: j['fixo'] == true,
    livroId: j['livroId'] as String?,
    livro: j['livro'] as String?,
    fonteId: j['fonteId'] as String?,
    fonte: j['fonte'] as String?,
    pesquisaId: j['pesquisaId'] as String?,
    pesquisa: j['pesquisa'] as String?,
    dataCriacao: _date(j['dataCriacao'] ?? j['createdAt']),
  );
}

class FrasesPayload {
  final List<Frase> frases;
  final Frase? fraseDoDia;
  final int diaDoAno;
  final List<String> categorias;
  final int paraImportar;
  final List<Opcao> livros;
  final List<Opcao> fontes;
  final List<Opcao> pesquisas;

  const FrasesPayload(
    this.frases,
    this.fraseDoDia,
    this.diaDoAno,
    this.categorias,
    this.paraImportar,
    this.livros,
    this.fontes,
    this.pesquisas,
  );

  factory FrasesPayload.fromJson(Map<String, dynamic> j) {
    final o = _map(j['opcoes']);
    return FrasesPayload(
      _lista(j['frases']).map(Frase.fromJson).toList(),
      j['fraseDoDia'] is Map ? Frase.fromJson(_map(j['fraseDoDia'])) : null,
      _int(j['diaDoAno']),
      _strs(j['categorias']),
      _int(j['paraImportar']),
      _opcoes(o['livros']),
      _opcoes(o['fontes']),
      _opcoes(o['pesquisas']),
    );
  }
}

// ── Insights ──

const kStatusInsight = [
  ('novo', 'Novo', '🆕'),
  ('em_analise', 'Em análise', '🔍'),
  ('testando', 'Testando', '🧪'),
  ('aplicado', 'Aplicado', '🚀'),
  ('medido', 'Medido', '📊'),
  ('validado', 'Validado', '✅'),
  ('descartado', 'Descartado', '🗑️'),
];

const kTiposInsight = [
  ('ideia', 'Ideia', '💡'),
  ('aprendizado', 'Aprendizado', '🧠'),
  ('oportunidade', 'Oportunidade', '🎯'),
  ('problema', 'Problema', '⚠️'),
  ('melhoria', 'Melhoria', '🔧'),
  ('feedback', 'Feedback', '💬'),
  ('tendencia', 'Tendência', '📈'),
];

class Insight {
  final String id;
  final String? titulo;
  final String texto;
  final String? categoria;
  final DateTime? dataInsight;
  final String status;
  final String? tipo;
  final String? kpi;
  final ({String id, String titulo, String? icone})? planoAcao;
  final List<Opcao> produtos;
  final List<Opcao> reunioes;
  final List<Opcao> conteudos;
  final List<String> topicos;
  final DateTime? ultimaEdicao;

  const Insight({
    required this.id,
    this.titulo,
    required this.texto,
    this.categoria,
    this.dataInsight,
    this.status = 'novo',
    this.tipo,
    this.kpi,
    this.planoAcao,
    this.produtos = const [],
    this.reunioes = const [],
    this.conteudos = const [],
    this.topicos = const [],
    this.ultimaEdicao,
  });

  factory Insight.fromJson(Map<String, dynamic> j) {
    final p = j['planoAcao'] is Map ? _map(j['planoAcao']) : null;
    return Insight(
      id: j['_id'] as String,
      titulo: j['titulo'] as String?,
      texto: (j['texto'] as String?) ?? '',
      categoria: j['categoria'] as String?,
      dataInsight: _date(j['dataInsight']),
      status: (j['status'] as String?) ?? 'novo',
      tipo: j['tipo'] as String?,
      kpi: j['kpi'] as String?,
      planoAcao: p == null
          ? null
          : (id: p['_id'] as String, titulo: (p['titulo'] as String?) ?? '', icone: p['icone'] as String?),
      produtos: _opcoes(j['produtos']),
      reunioes: _opcoes(j['reunioes']),
      conteudos: _opcoes(j['conteudos']),
      topicos: _strs(j['topicos']),
      ultimaEdicao: _date(j['ultimaEdicao']),
    );
  }
}

class InsightsPayload {
  final List<Insight> insights;
  final Map<String, int> resumo;
  final List<String> categorias;
  final List<String> topicos;
  final List<({String id, String titulo, String? icone})> projetos;
  final List<Opcao> produtos;
  final List<Opcao> reunioes;
  final List<Opcao> conteudos;

  const InsightsPayload(
    this.insights,
    this.resumo,
    this.categorias,
    this.topicos,
    this.projetos,
    this.produtos,
    this.reunioes,
    this.conteudos,
  );

  factory InsightsPayload.fromJson(Map<String, dynamic> j) {
    final o = _map(j['opcoes']);
    return InsightsPayload(
      _lista(j['insights']).map(Insight.fromJson).toList(),
      {for (final e in _map(j['resumo']).entries) e.key: _int(e.value)},
      _strs(j['categorias']),
      _strs(j['topicos']),
      [
        for (final p in _lista(o['projetos']))
          (id: p['_id'] as String, titulo: (p['titulo'] as String?) ?? '', icone: p['icone'] as String?),
      ],
      _opcoes(o['produtos']),
      _opcoes(o['reunioes']),
      _opcoes(o['conteudos']),
    );
  }
}

// ── Sementes do Conhecimento ──

/// Código de cores: 🔴 vermelho = mais valioso, 🟠 laranja = importante, 🟡 amarelo = exemplo/dado.
const kCoresDestaque = [
  ('vermelho', '🔴 Mais valioso', 0xFFEF4444),
  ('laranja', '🟠 Importante', 0xFFF97316),
  ('amarelo', '🟡 Exemplo ou dado', 0xFFEAB308),
];

const kNiveisSemente = {1: 'Grande área', 2: 'Sub-área', 3: 'Estudo'};

class SementeResumo {
  final String id;
  final String? parentId;
  final int nivel;
  final String titulo;
  final String? icone;
  final int ordem;
  final int destaques;
  final int anexos;
  final int tamanho;
  const SementeResumo(
    this.id,
    this.parentId,
    this.nivel,
    this.titulo,
    this.icone,
    this.ordem,
    this.destaques,
    this.anexos,
    this.tamanho,
  );

  factory SementeResumo.fromJson(Map<String, dynamic> j) => SementeResumo(
    j['_id'] as String,
    j['parentId'] as String?,
    _int(j['nivel']),
    (j['titulo'] as String?) ?? '',
    j['icone'] as String?,
    _int(j['ordem']),
    _int(j['nDestaques']),
    _int(j['nAnexos']),
    _int(j['tamanho']),
  );
}

class Semente {
  final String id;
  final String? parentId;
  final int nivel;
  final String titulo;
  final String? icone;
  final String? conteudo;
  final List<({String texto, String cor})> destaques;
  final List<({String? titulo, String url})> links;
  final List<ArquivoLivro> arquivos;
  final DateTime? ultimaEdicao;

  const Semente({
    required this.id,
    this.parentId,
    required this.nivel,
    required this.titulo,
    this.icone,
    this.conteudo,
    this.destaques = const [],
    this.links = const [],
    this.arquivos = const [],
    this.ultimaEdicao,
  });

  factory Semente.fromJson(Map<String, dynamic> j) => Semente(
    id: j['_id'] as String,
    parentId: j['parentId'] as String?,
    nivel: _int(j['nivel']),
    titulo: (j['titulo'] as String?) ?? '',
    icone: j['icone'] as String?,
    conteudo: j['conteudo'] as String?,
    destaques: [
      for (final d in _lista(j['destaques']))
        (texto: (d['texto'] as String?) ?? '', cor: (d['cor'] as String?) ?? 'laranja'),
    ],
    links: [for (final l in _lista(j['links'])) (titulo: l['titulo'] as String?, url: (l['url'] as String?) ?? '')],
    arquivos: _lista(j['arquivos']).map(ArquivoLivro.fromJson).toList(),
    ultimaEdicao: _date(j['updatedAt']),
  );
}

class SementeDetalhe {
  final Semente semente;
  final List<({String id, int nivel, String titulo, String? icone})> filhos;
  final List<({String id, int nivel, String titulo})> trilha;
  const SementeDetalhe(this.semente, this.filhos, this.trilha);

  factory SementeDetalhe.fromJson(Map<String, dynamic> j) => SementeDetalhe(
    Semente.fromJson(_map(j['semente'])),
    [
      for (final f in _lista(j['filhos']))
        (
          id: f['_id'] as String,
          nivel: _int(f['nivel']),
          titulo: (f['titulo'] as String?) ?? '',
          icone: f['icone'] as String?,
        ),
    ],
    [
      for (final t in _lista(j['trilha']))
        (id: t['_id'] as String, nivel: _int(t['nivel']), titulo: (t['titulo'] as String?) ?? ''),
    ],
  );
}
