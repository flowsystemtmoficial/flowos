/// Segundo Cérebro: Pesquisas, Tópicos e Fontes de inspiração (com conexões ao Triforce).
/// Backend: `cerebro_conhecimento_routes.js`.
library;

int? _intN(dynamic v) => v == null ? null : (v as num).toInt();
int _int(dynamic v) => v == null ? 0 : (v as num).toInt();
double? _dblN(dynamic v) => v == null ? null : (v as num).toDouble();
Map<String, dynamic> _map(dynamic v) => Map<String, dynamic>.from((v as Map?) ?? const {});
List<Map<String, dynamic>> _lista(dynamic v) => [for (final e in (v as List?) ?? const []) _map(e)];
List<String> _strs(dynamic v) => [for (final e in (v as List?) ?? const []) e.toString()];
DateTime? _date(dynamic v) => v == null ? null : DateTime.tryParse(v.toString())?.toLocal();

const kStatusPesquisa = [
  ('a_pesquisar', 'A pesquisar', '🔖'),
  ('pesquisando', 'Pesquisando', '🔎'),
  ('consumida', 'Consumida', '✅'),
  ('aplicada', 'Aplicada', '🚀'),
  ('arquivada', 'Arquivada', '🗄️'),
];

const kTiposPesquisa = [
  ('artigo', 'Artigo', '📰'),
  ('estudo', 'Estudo científico', '🔬'),
  ('video', 'Vídeo', '🎬'),
  ('podcast', 'Podcast', '🎧'),
  ('thread', 'Thread', '🧵'),
  ('site', 'Site', '🌐'),
  ('documentario', 'Documentário', '🎞️'),
  ('relatorio', 'Relatório', '📊'),
  ('aula', 'Aula', '🎓'),
  ('outro', 'Outro', '📎'),
];

const kRedes = [
  ('instagram', 'Instagram', '📸'),
  ('youtube', 'YouTube', '▶️'),
  ('tiktok', 'TikTok', '🎵'),
  ('x', 'X / Twitter', '𝕏'),
  ('linkedin', 'LinkedIn', '💼'),
  ('podcast', 'Podcast', '🎧'),
  ('blog', 'Blog / site', '🌐'),
  ('livro', 'Livro / autor', '📚'),
  ('pessoa', 'Pessoa próxima', '🤝'),
  ('outro', 'Outro', '✨'),
];

String rotulo(List<(String, String, String)> l, String? api) {
  for (final x in l) {
    if (x.$1 == api) return '${x.$3} ${x.$2}';
  }
  return api ?? '—';
}

typedef HabRef = ({String id, String nome, String? tipo});
typedef PilarRef = ({String id, String titulo, String? icone});
typedef ItemRef = ({String id, String titulo, String? sub, String? status});

List<HabRef> _habs(dynamic v) => [
  for (final h in _lista(v)) (id: h['_id'] as String, nome: (h['nome'] as String?) ?? '', tipo: h['tipo'] as String?),
];
List<PilarRef> _pilares(dynamic v) => [
  for (final p in _lista(v))
    (id: p['_id'] as String, titulo: (p['titulo'] as String?) ?? '', icone: p['icone'] as String?),
];
List<ItemRef> _itens(dynamic v, String sub) => [
  for (final x in _lista(v))
    (
      id: x['_id'] as String,
      titulo: (x['titulo'] as String?) ?? '',
      sub: x[sub] as String?,
      status: x['status'] as String?,
    ),
];
List<String> _frases(dynamic v) => [
  for (final f in _lista(v))
    if ((f['texto'] as String?)?.isNotEmpty == true) f['texto'] as String,
];

// ── Pesquisas ──

class Pesquisa {
  final String id;
  final String titulo;
  final String status;
  final String? tipo;
  final String? link;
  final bool consumido;
  final int? valor;
  final List<String> frases;
  final ({String id, String nome, String? redeSocial})? fonte;
  final List<HabRef> habilidades;
  final List<String> topicos;
  final String? notas;
  final DateTime? ultimaEdicao;

  const Pesquisa({
    required this.id,
    required this.titulo,
    required this.status,
    this.tipo,
    this.link,
    this.consumido = false,
    this.valor,
    this.frases = const [],
    this.fonte,
    this.habilidades = const [],
    this.topicos = const [],
    this.notas,
    this.ultimaEdicao,
  });

  factory Pesquisa.fromJson(Map<String, dynamic> j) {
    final f = j['fonte'] is Map ? _map(j['fonte']) : null;
    return Pesquisa(
      id: j['_id'] as String,
      titulo: (j['titulo'] as String?) ?? '',
      status: (j['status'] as String?) ?? 'a_pesquisar',
      tipo: j['tipo'] as String?,
      link: j['link'] as String?,
      consumido: j['consumido'] == true,
      valor: _intN(j['valor']),
      frases: _frases(j['frases']),
      fonte: f == null
          ? null
          : (id: f['_id'] as String, nome: (f['nome'] as String?) ?? '', redeSocial: f['redeSocial'] as String?),
      habilidades: _habs(j['habilidades']),
      topicos: _strs(j['topicos']),
      notas: j['notas'] as String?,
      ultimaEdicao: _date(j['ultimaEdicao']),
    );
  }
}

class PesquisasPayload {
  final List<Pesquisa> pesquisas;
  final int total;
  final int consumidas;
  final int aPesquisar;
  final double? valorMedio;
  final List<HabRef> habilidades;
  final List<({String id, String nome, String? redeSocial})> fontes;
  final List<String> topicos;

  const PesquisasPayload(
    this.pesquisas,
    this.total,
    this.consumidas,
    this.aPesquisar,
    this.valorMedio,
    this.habilidades,
    this.fontes,
    this.topicos,
  );

  factory PesquisasPayload.fromJson(Map<String, dynamic> j) {
    final r = _map(j['resumo']);
    final o = _map(j['opcoes']);
    return PesquisasPayload(
      _lista(j['pesquisas']).map(Pesquisa.fromJson).toList(),
      _int(r['total']),
      _int(r['consumidas']),
      _int(r['aPesquisar']),
      _dblN(r['valorMedio']),
      _habs(o['habilidades']),
      [
        for (final f in _lista(o['fontes']))
          (id: f['_id'] as String, nome: (f['nome'] as String?) ?? '', redeSocial: f['redeSocial'] as String?),
      ],
      _strs(o['topicos']),
    );
  }
}

// ── Tópicos ──

class Topico {
  final String? id;
  final String nome;
  final String? descricao;

  /// Síntese completa dos conceitos do tópico.
  final String? sintese;
  final bool cadastrado;
  final List<({String id, String nome})> similares;
  final List<({String nome, int vezes})> sugeridos;
  final List<PilarRef> pilares;
  final List<HabRef> habilidades;
  final List<ItemRef> livros;
  final List<ItemRef> cursos;
  final List<ItemRef> pesquisas;
  final List<({String id, String? titulo, String texto, bool insight})> insights;
  final int total;
  final DateTime? ultimaEdicao;

  const Topico({
    required this.id,
    required this.nome,
    this.descricao,
    this.sintese,
    this.cadastrado = true,
    this.similares = const [],
    this.sugeridos = const [],
    this.pilares = const [],
    this.habilidades = const [],
    this.livros = const [],
    this.cursos = const [],
    this.pesquisas = const [],
    this.insights = const [],
    this.total = 0,
    this.ultimaEdicao,
  });

  factory Topico.fromJson(Map<String, dynamic> j) => Topico(
    id: j['_id'] as String?,
    nome: (j['nome'] as String?) ?? '',
    descricao: j['descricao'] as String?,
    sintese: j['sintese'] as String?,
    cadastrado: j['cadastrado'] != false,
    similares: [
      for (final s in _lista(j['similaresRefs'])) (id: s['_id'] as String, nome: (s['nome'] as String?) ?? ''),
    ],
    sugeridos: [for (final s in _lista(j['sugeridos'])) (nome: (s['nome'] as String?) ?? '', vezes: _int(s['vezes']))],
    pilares: _pilares(j['pilares']),
    habilidades: _habs(j['habilidades']),
    livros: _itens(j['livros'], 'autor'),
    cursos: _itens(j['cursos'], 'criador'),
    pesquisas: _itens(j['pesquisas'], 'status'),
    insights: [
      for (final n in _lista(j['insights']))
        (
          id: n['_id'] as String,
          titulo: n['titulo'] as String?,
          texto: (n['texto'] as String?) ?? '',
          insight: n['insight'] == true,
        ),
    ],
    total: _int(j['total']),
    ultimaEdicao: _date(j['ultimaEdicao']),
  );
}

class TopicosPayload {
  final List<Topico> topicos;
  final List<({String nome, int vezes})> soltos;
  const TopicosPayload(this.topicos, this.soltos);

  factory TopicosPayload.fromJson(Map<String, dynamic> j) => TopicosPayload(
    _lista(j['topicos']).map(Topico.fromJson).toList(),
    [for (final s in _lista(j['soltos'])) (nome: (s['nome'] as String?) ?? '', vezes: _int(s['vezes']))],
  );
}

class TopicoDetalhe {
  final Topico topico;
  final List<HabRef> habilidades;
  final List<PilarRef> pilares;
  final List<({String id, String nome})> todos;
  const TopicoDetalhe(this.topico, this.habilidades, this.pilares, this.todos);

  factory TopicoDetalhe.fromJson(Map<String, dynamic> j) {
    final o = _map(j['opcoes']);
    return TopicoDetalhe(Topico.fromJson(_map(j['topico'])), _habs(o['habilidades']), _pilares(o['pilares']), [
      for (final t in _lista(o['topicos'])) (id: t['_id'] as String, nome: (t['nome'] as String?) ?? ''),
    ]);
  }
}

// ── Fontes de inspiração ──

class Fonte {
  final String id;
  final String nome;
  final String? redeSocial;
  final String? link;
  final String? categoria;
  final int? inspiracao;
  final List<String> frases;
  final List<HabRef> habilidades;
  final List<ItemRef> livros;
  final List<ItemRef> pesquisas;
  final int novosVideosYoutube;
  final String? ytAvatarUrl;
  final String? notas;
  final DateTime? ultimaRevisao;
  final int? diasDesdeRevisao;
  final String statusRevisao;

  const Fonte({
    required this.id,
    required this.nome,
    this.redeSocial,
    this.link,
    this.categoria,
    this.inspiracao,
    this.frases = const [],
    this.habilidades = const [],
    this.livros = const [],
    this.pesquisas = const [],
    this.novosVideosYoutube = 0,
    this.ytAvatarUrl,
    this.notas,
    this.ultimaRevisao,
    this.diasDesdeRevisao,
    this.statusRevisao = '⚪',
  });

  factory Fonte.fromJson(Map<String, dynamic> j) => Fonte(
    id: j['_id'] as String,
    nome: (j['nome'] as String?) ?? '',
    redeSocial: j['redeSocial'] as String?,
    link: j['link'] as String?,
    categoria: j['categoria'] as String?,
    inspiracao: _intN(j['inspiracao']),
    frases: _frases(j['frases']),
    habilidades: _habs(j['habilidades']),
    livros: _itens(j['livros'], 'autor'),
    pesquisas: _itens(j['pesquisas'], 'status'),
    novosVideosYoutube: _intN(j['novosVideosYoutube']) ?? 0,
    ytAvatarUrl: j['ytAvatarUrl'] as String?,
    notas: j['notas'] as String?,
    ultimaRevisao: _date(j['ultimaRevisao']),
    diasDesdeRevisao: _intN(j['diasDesdeRevisao']),
    statusRevisao: (j['statusRevisao'] as String?) ?? '⚪',
  );
}

class YoutubePrint {
  final String storageId;
  final String url;
  const YoutubePrint({required this.storageId, required this.url});

  factory YoutubePrint.fromJson(Map<String, dynamic> j) =>
      YoutubePrint(storageId: (j['storageId'] as String?) ?? '', url: (j['url'] as String?) ?? '');
}

class YoutubeVideo {
  final String id;
  final String fonteId;
  final String videoId;
  final String titulo;
  final String link;
  final String? thumbnail;
  final DateTime? publishedAt;
  final bool visto;
  final bool ignorado;
  final String? notas;
  final List<YoutubePrint> prints;

  const YoutubeVideo({
    required this.id,
    required this.fonteId,
    required this.videoId,
    required this.titulo,
    required this.link,
    this.thumbnail,
    this.publishedAt,
    this.visto = false,
    this.ignorado = false,
    this.notas,
    this.prints = const [],
  });

  factory YoutubeVideo.fromJson(Map<String, dynamic> j) => YoutubeVideo(
    id: j['_id'] as String,
    fonteId: (j['fonteId'] as String?) ?? '',
    videoId: (j['videoId'] as String?) ?? '',
    titulo: (j['titulo'] as String?) ?? '',
    link: (j['link'] as String?) ?? '',
    thumbnail: j['thumbnail'] as String?,
    publishedAt: _date(j['publishedAt']),
    visto: j['visto'] == true,
    ignorado: j['ignorado'] == true,
    notas: j['notas'] as String?,
    prints: _lista(j['prints']).map(YoutubePrint.fromJson).where((p) => p.url.isNotEmpty).toList(),
  );
}

class YoutubeVideosPayload {
  final List<YoutubeVideo> videos;
  final String? channelId;
  final DateTime? syncAt;
  const YoutubeVideosPayload({this.videos = const [], this.channelId, this.syncAt});

  factory YoutubeVideosPayload.fromJson(Map<String, dynamic> j) => YoutubeVideosPayload(
    videos: _lista(j['videos']).map(YoutubeVideo.fromJson).toList(),
    channelId: j['channelId'] as String?,
    syncAt: _date(j['syncAt']),
  );
}

/// Resultado da busca de vídeos do YouTube (`cerebro:buscarYoutube`).
class YoutubeSearchResult {
  final String videoId;
  final String titulo;
  final String? thumbnail;
  final String? canalId;
  final String canalNome;
  final DateTime? publishedAt;
  final String? duracao;

  const YoutubeSearchResult({
    required this.videoId,
    required this.titulo,
    this.thumbnail,
    this.canalId,
    this.canalNome = '',
    this.publishedAt,
    this.duracao,
  });

  factory YoutubeSearchResult.fromJson(Map<String, dynamic> j) => YoutubeSearchResult(
    videoId: (j['videoId'] as String?) ?? '',
    titulo: (j['titulo'] as String?) ?? '',
    thumbnail: j['thumbnail'] as String?,
    canalId: j['canalId'] as String?,
    canalNome: (j['canalNome'] as String?) ?? '',
    publishedAt: _date(j['publishedAt']),
    duracao: j['duracao'] as String?,
  );
}

class YoutubeSearchPayload {
  final List<YoutubeSearchResult> resultados;
  final String? nextPageToken;
  const YoutubeSearchPayload({this.resultados = const [], this.nextPageToken});

  factory YoutubeSearchPayload.fromJson(Map<String, dynamic> j) => YoutubeSearchPayload(
    resultados: _lista(j['resultados']).map(YoutubeSearchResult.fromJson).where((r) => r.videoId.isNotEmpty).toList(),
    nextPageToken: j['nextPageToken'] as String?,
  );
}

class FontesPayload {
  final List<Fonte> fontes;
  final List<String> categorias;
  final List<HabRef> habilidades;
  const FontesPayload(this.fontes, this.categorias, this.habilidades);

  factory FontesPayload.fromJson(Map<String, dynamic> j) => FontesPayload(
    _lista(j['fontes']).map(Fonte.fromJson).toList(),
    _strs(j['categorias']),
    _habs(_map(j['opcoes'])['habilidades']),
  );
}
