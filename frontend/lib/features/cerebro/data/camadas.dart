/// As 5 Camadas do Segundo Cérebro: estudos autorais (3), ideias de aplicação (4) e mensuração (5).
/// Backend: `cerebro_camadas_routes.js`.
library;

int _int(dynamic v) => v == null ? 0 : (v as num).toInt();
int? _intN(dynamic v) => v == null ? null : (v as num).toInt();
double? _dblN(dynamic v) => v == null ? null : (v as num).toDouble();
Map<String, dynamic> _map(dynamic v) => Map<String, dynamic>.from((v as Map?) ?? const {});
List<Map<String, dynamic>> _lista(dynamic v) => [for (final e in (v as List?) ?? const []) _map(e)];
List<String> _strs(dynamic v) => [for (final e in (v as List?) ?? const []) e.toString()];
DateTime? _date(dynamic v) => v == null ? null : DateTime.tryParse(v.toString())?.toLocal();

/// (n, cor ARGB, emoji)
const kCoresCamada = {
  1: (0xFFFFFFFF, '⚪'),
  2: (0xFFE8833A, '🟠'),
  3: (0xFFF4C02A, '🟡'),
  4: (0xFF2B88D8, '🔵'),
  5: (0xFF1AAE9F, '🟢'),
};

const kStatusEstudo = [
  ('rascunho', 'Rascunho', '📝'),
  ('em_construcao', 'Em construção', '🧪'),
  ('concluido', 'Concluído', '✅'),
];

const kFasesIdeia = [
  ('novo', 'Ideia', '💡'),
  ('em_analise', 'Em análise', '🔍'),
  ('testando', 'Testando', '🧪'),
  ('aplicado', 'Aplicada', '🚀'),
  ('medido', 'Medida', '📊'),
  ('validado', 'Validada', '✅'),
  ('descartado', 'Descartada', '❌'),
];

const kQuadrantes = {
  'ganho_rapido': ('⚡ Ganhos rápidos', 'Alto impacto, pouco esforço — faça já.'),
  'grande_aposta': ('🎯 Grandes apostas', 'Alto impacto, muito esforço — planeje.'),
  'tarefa_simples': ('🧹 Tarefas simples', 'Pouco impacto, pouco esforço — se sobrar tempo.'),
  'evitar': ('🚫 Evitar', 'Pouco impacto, muito esforço.'),
};

class Camada {
  final int n;
  final String titulo;
  final String sub;
  final int total;
  final String detalhe;
  const Camada(this.n, this.titulo, this.sub, this.total, this.detalhe);

  factory Camada.fromJson(Map<String, dynamic> j) => Camada(
    _int(j['n']),
    (j['titulo'] as String?) ?? '',
    (j['sub'] as String?) ?? '',
    _int(j['total']),
    (j['detalhe'] as String?) ?? '',
  );
}

class PainelCamadas {
  final List<Camada> camadas;
  final int expansao;
  final int? retencao;
  final int respostasRevisao;
  final int? clareza;
  final int? aplicacao;
  const PainelCamadas(this.camadas, this.expansao, this.retencao, this.respostasRevisao, this.clareza, this.aplicacao);

  factory PainelCamadas.fromJson(Map<String, dynamic> j) {
    final p = _map(j['placar']);
    return PainelCamadas(
      _lista(j['camadas']).map(Camada.fromJson).toList(),
      _int(p['expansao']),
      _intN(p['retencao']),
      _int(p['respostasRevisao']),
      _intN(p['clareza']),
      _intN(p['aplicacao']),
    );
  }
}

class Estudo {
  final String id;
  final String titulo;
  final List<String> topicos;
  final List<String> skillIds;
  final List<({String id, String nome, String? tipo})> habilidades;
  final List<String> conceitoIds;
  final String? tese;
  final String? conexoes;
  final String? ninguemDiz;
  final String? desenvolvimento;
  final String status;
  final int ideias;
  final DateTime? ultimaEdicao;

  const Estudo({
    required this.id,
    required this.titulo,
    this.topicos = const [],
    this.skillIds = const [],
    this.habilidades = const [],
    this.conceitoIds = const [],
    this.tese,
    this.conexoes,
    this.ninguemDiz,
    this.desenvolvimento,
    this.status = 'rascunho',
    this.ideias = 0,
    this.ultimaEdicao,
  });

  factory Estudo.fromJson(Map<String, dynamic> j) => Estudo(
    id: j['_id'] as String,
    titulo: (j['titulo'] as String?) ?? '',
    topicos: _strs(j['topicos']),
    skillIds: _strs(j['skillIds']),
    habilidades: [
      for (final h in _lista(j['habilidades']))
        (id: h['_id'] as String, nome: (h['nome'] as String?) ?? '', tipo: h['tipo'] as String?),
    ],
    conceitoIds: _strs(j['conceitoIds']),
    tese: j['tese'] as String?,
    conexoes: j['conexoes'] as String?,
    ninguemDiz: j['ninguemDiz'] as String?,
    desenvolvimento: j['desenvolvimento'] as String?,
    status: (j['status'] as String?) ?? 'rascunho',
    ideias: _int(j['ideias']),
    ultimaEdicao: _date(j['ultimaEdicao']),
  );
}

class EstudosPayload {
  final List<Estudo> estudos;
  final List<({List<String> topicos, int forca})> sugestoes;
  const EstudosPayload(this.estudos, this.sugestoes);

  factory EstudosPayload.fromJson(Map<String, dynamic> j) => EstudosPayload(
    _lista(j['estudos']).map(Estudo.fromJson).toList(),
    [for (final s in _lista(j['sugestoes'])) (topicos: _strs(s['topicos']), forca: _int(s['forca']))],
  );
}

typedef ConceitoMini = ({String id, String nome, String? definicao, String? topico});

ConceitoMini _conceito(Map<String, dynamic> c) => (
  id: c['_id'] as String,
  nome: (c['nome'] as String?) ?? '',
  definicao: c['definicao'] as String?,
  topico: c['topico'] as String?,
);

class EstudoDetalhe {
  final Estudo? estudo;
  final List<String> topicos;
  final List<({String id, String nome, String? tipo})> habilidades;
  final List<({String topico, String? sintese, List<ConceitoMini> conceitos})> materia;
  final List<ConceitoMini> conceitos;
  final List<({String id, String? titulo, String texto, String status})> ideias;
  const EstudoDetalhe(this.estudo, this.topicos, this.habilidades, this.materia, this.conceitos, this.ideias);

  factory EstudoDetalhe.fromJson(Map<String, dynamic> j) => EstudoDetalhe(
    j['estudo'] is Map ? Estudo.fromJson(_map(j['estudo'])) : null,
    _strs(j['topicos']),
    [
      for (final h in _lista(j['habilidades']))
        (id: h['_id'] as String, nome: (h['nome'] as String?) ?? '', tipo: h['tipo'] as String?),
    ],
    [
      for (final m in _lista(j['materia']))
        (
          topico: (m['topico'] as String?) ?? '',
          sintese: m['sintese'] as String?,
          conceitos: _lista(m['conceitos']).map(_conceito).toList(),
        ),
    ],
    _lista(j['conceitos']).map(_conceito).toList(),
    [
      for (final i in _lista(j['ideias']))
        (
          id: i['_id'] as String,
          titulo: i['titulo'] as String?,
          texto: (i['texto'] as String?) ?? '',
          status: (i['status'] as String?) ?? 'novo',
        ),
    ],
  );
}

class Ideia {
  final String id;
  final String? titulo;
  final String texto;
  final String status;
  final String? hipotese;
  final int? impacto;
  final int? confianca;
  final int? esforco;
  final int? ice;
  final String? quadrante;
  final List<String> topicos;
  final ({String id, String titulo, String? icone})? projeto;
  final ({String id, String titulo, double? alvo, double? atual, String? unidade})? meta;
  final ({String id, String titulo})? estudo;

  /// Destino Vida Acadêmica (disciplina).
  final String? disciplinaId;
  final String? kpi;
  final double? kpiAntes;
  final double? kpiMeta;
  final double? kpiDepois;
  final String? kpiUnidade;
  final bool kpiMaiorMelhor;
  final DateTime? dataMedicao;
  final String? aprendizado;
  final ({double? variacao, String status, String emoji, bool? metaAtingida})? resultado;
  final DateTime? ultimaEdicao;

  const Ideia({
    required this.id,
    this.titulo,
    required this.texto,
    this.status = 'novo',
    this.hipotese,
    this.impacto,
    this.confianca,
    this.esforco,
    this.ice,
    this.quadrante,
    this.topicos = const [],
    this.projeto,
    this.meta,
    this.estudo,
    this.disciplinaId,
    this.kpi,
    this.kpiAntes,
    this.kpiMeta,
    this.kpiDepois,
    this.kpiUnidade,
    this.kpiMaiorMelhor = true,
    this.dataMedicao,
    this.aprendizado,
    this.resultado,
    this.ultimaEdicao,
  });

  factory Ideia.fromJson(Map<String, dynamic> j) {
    final p = j['projeto'] is Map ? _map(j['projeto']) : null;
    final m = j['meta'] is Map ? _map(j['meta']) : null;
    final e = j['estudo'] is Map ? _map(j['estudo']) : null;
    final r = j['resultado'] is Map ? _map(j['resultado']) : null;
    return Ideia(
      id: j['_id'] as String,
      titulo: j['titulo'] as String?,
      texto: (j['texto'] as String?) ?? '',
      status: (j['status'] as String?) ?? 'novo',
      hipotese: j['hipotese'] as String?,
      impacto: _intN(j['impacto']),
      confianca: _intN(j['confianca']),
      esforco: _intN(j['esforco']),
      ice: _intN(j['ice']),
      quadrante: j['quadrante'] as String?,
      topicos: _strs(j['topicos']),
      projeto: p == null
          ? null
          : (id: p['_id'] as String, titulo: (p['titulo'] as String?) ?? '', icone: p['icone'] as String?),
      meta: m == null
          ? null
          : (
              id: m['_id'] as String,
              titulo: (m['titulo'] as String?) ?? '',
              alvo: _dblN(m['alvo']),
              atual: _dblN(m['atual']),
              unidade: m['unidade'] as String?,
            ),
      estudo: e == null ? null : (id: e['_id'] as String, titulo: (e['titulo'] as String?) ?? ''),
      disciplinaId: j['disciplinaId'] as String?,
      kpi: j['kpi'] as String?,
      kpiAntes: _dblN(j['kpiAntes']),
      kpiMeta: _dblN(j['kpiMeta']),
      kpiDepois: _dblN(j['kpiDepois']),
      kpiUnidade: j['kpiUnidade'] as String?,
      kpiMaiorMelhor: j['kpiMaiorMelhor'] != false,
      dataMedicao: _date(j['dataMedicao']),
      aprendizado: j['aprendizado'] as String?,
      resultado: r == null
          ? null
          : (
              variacao: _dblN(r['variacao']),
              status: (r['status'] as String?) ?? 'neutro',
              emoji: (r['emoji'] as String?) ?? '➖',
              metaAtingida: r['metaAtingida'] as bool?,
            ),
      ultimaEdicao: _date(j['ultimaEdicao']),
    );
  }
}

class IdeiasPayload {
  final List<Ideia> ideias;
  final Map<String, int> porFase;
  final List<({String topico, int ideias, int melhorou, double? variacaoMedia})> conhecimento;
  final List<({String id, String titulo, String? icone})> projetos;
  final List<({String id, String titulo, double? alvo, double? atual, String? unidade})> metas;
  final List<({String id, String titulo})> estudos;
  final List<({String id, String titulo})> disciplinas;
  const IdeiasPayload(
    this.ideias,
    this.porFase,
    this.conhecimento,
    this.projetos,
    this.metas,
    this.estudos, {
    this.disciplinas = const [],
  });

  factory IdeiasPayload.fromJson(Map<String, dynamic> j) {
    final o = _map(j['opcoes']);
    return IdeiasPayload(
      _lista(j['ideias']).map(Ideia.fromJson).toList(),
      {for (final e in _map(j['porFase']).entries) e.key: _int(e.value)},
      [
        for (final c in _lista(j['conhecimento']))
          (
            topico: (c['topico'] as String?) ?? '',
            ideias: _int(c['ideias']),
            melhorou: _int(c['melhorou']),
            variacaoMedia: _dblN(c['variacaoMedia']),
          ),
      ],
      [
        for (final p in _lista(o['projetos']))
          (id: p['_id'] as String, titulo: (p['titulo'] as String?) ?? '', icone: p['icone'] as String?),
      ],
      [
        for (final m in _lista(o['metas']))
          (
            id: m['_id'] as String,
            titulo: (m['titulo'] as String?) ?? '',
            alvo: _dblN(m['alvo']),
            atual: _dblN(m['atual']),
            unidade: m['unidade'] as String?,
          ),
      ],
      [for (final e in _lista(o['estudos'])) (id: e['_id'] as String, titulo: (e['titulo'] as String?) ?? '')],
      disciplinas: [
        for (final e in _lista(o['disciplinas'])) (id: e['_id'] as String, titulo: (e['titulo'] as String?) ?? ''),
      ],
    );
  }
}
