/// Horizonte 7 · As 3 Visões Infinitas: 🏛️ Legado · 🌍 Experiências de vida · 🦋 Transformação pessoal.
/// Calculado em `alinhamento_vi_routes.js`.
library;

int _int(dynamic v) => v == null ? 0 : (v as num).toInt();
int? _intN(dynamic v) => v == null ? null : (v as num).toInt();
Map<String, dynamic> _map(dynamic v) => Map<String, dynamic>.from((v as Map?) ?? const {});
List<Map<String, dynamic>> _lista(dynamic v) => [for (final e in (v as List?) ?? const []) _map(e)];
List<String> _strs(dynamic v) => [for (final e in (v as List?) ?? const []) e.toString()];

/// sim | parcial | nao
enum RespostaPilar {
  sim('sim', 'Sim', '✅'),
  parcial('parcial', 'Em parte', '🟡'),
  nao('nao', 'Não', '❌');

  final String api;
  final String label;
  final String emoji;
  const RespostaPilar(this.api, this.label, this.emoji);

  static RespostaPilar? fromApi(String? v) {
    for (final r in values) {
      if (r.api == v) return r;
    }
    return null;
  }
}

typedef InfoPilarVi = ({String chave, String titulo, String emoji, String dica});
typedef SonhoVi = ({String id, String titulo, String? icone, bool ativa, bool conquistado});

class VisaoInfinita {
  final String id;
  final String tipo;
  final String titulo;
  final String emoji;
  final String pergunta;
  final String? declaracao;
  final String? intrinseca;
  final String? contribuintes;
  final String? beneficiarios;
  final Map<String, RespostaPilar> pilares;
  final int? sentimento;
  final int score;
  final List<String> alertas;
  final List<String> valores;
  final List<String> identidades;
  final List<String> pessoas;
  final List<SonhoVi> sonhos;
  final Map<String, int> movimento;

  const VisaoInfinita({
    required this.id,
    required this.tipo,
    required this.titulo,
    required this.emoji,
    required this.pergunta,
    required this.declaracao,
    required this.intrinseca,
    required this.contribuintes,
    required this.beneficiarios,
    required this.pilares,
    required this.sentimento,
    required this.score,
    required this.alertas,
    required this.valores,
    required this.identidades,
    required this.pessoas,
    required this.sonhos,
    required this.movimento,
  });

  factory VisaoInfinita.fromJson(Map<String, dynamic> j) {
    final l = _map(j['links']);
    return VisaoInfinita(
      id: j['_id'] as String,
      tipo: (j['tipo'] as String?) ?? '',
      titulo: (j['titulo'] as String?) ?? '',
      emoji: (j['emoji'] as String?) ?? '👁️',
      pergunta: (j['pergunta'] as String?) ?? '',
      declaracao: j['declaracao'] as String?,
      intrinseca: j['intrinseca'] as String?,
      contribuintes: j['contribuintes'] as String?,
      beneficiarios: j['beneficiarios'] as String?,
      pilares: {for (final e in _map(j['pilares']).entries) e.key: ?RespostaPilar.fromApi(e.value as String?)},
      sentimento: _intN(j['sentimento']),
      score: _int(j['score']),
      alertas: _strs(j['alertas']),
      valores: _strs(l['valores']),
      identidades: _strs(l['identidades']),
      pessoas: _strs(l['pessoas']),
      sonhos: [
        for (final s in _lista(j['sonhos']))
          (
            id: s['_id'] as String,
            titulo: (s['titulo'] as String?) ?? '',
            icone: s['icone'] as String?,
            ativa: s['ativa'] != false,
            conquistado: s['conquistado'] == true,
          ),
      ],
      movimento: {for (final e in _map(j['movimento']).entries) e.key: _int(e.value)},
    );
  }
}

typedef OpcaoVi = ({String id, String titulo, String? emoji, bool destaque, String? visaoInfinitaId});

class VisoesInfinitasDados {
  final List<VisaoInfinita> visoes;
  final int score;
  final int definidas;
  final int sonhosSemVisao;
  final List<InfoPilarVi> pilaresInfo;
  final List<InfoPilarVi> testesInfo;
  final List<OpcaoVi> valores;
  final List<OpcaoVi> identidades;
  final List<OpcaoVi> pessoas;
  final List<OpcaoVi> sonhos;

  const VisoesInfinitasDados({
    required this.visoes,
    required this.score,
    required this.definidas,
    required this.sonhosSemVisao,
    required this.pilaresInfo,
    required this.testesInfo,
    required this.valores,
    required this.identidades,
    required this.pessoas,
    required this.sonhos,
  });

  VisaoInfinita? visao(String id) {
    for (final v in visoes) {
      if (v.id == id) return v;
    }
    return null;
  }

  factory VisoesInfinitasDados.fromJson(Map<String, dynamic> j) {
    final op = _map(j['opcoes']);
    List<InfoPilarVi> info(dynamic v) => [
      for (final p in _lista(v))
        (
          chave: (p['chave'] as String?) ?? '',
          titulo: (p['titulo'] as String?) ?? '',
          emoji: (p['emoji'] as String?) ?? '🧪',
          dica: (p['dica'] as String?) ?? '',
        ),
    ];
    List<OpcaoVi> opcoes(String k, String campo, String flag) => [
      for (final o in _lista(op[k]))
        (
          id: o['_id'] as String,
          titulo: (o[campo] as String?) ?? '',
          emoji: (o['emoji'] ?? o['icone']) as String?,
          destaque: o[flag] == true,
          visaoInfinitaId: o['visaoInfinitaId'] as String?,
        ),
    ];
    return VisoesInfinitasDados(
      visoes: _lista(j['visoes']).map(VisaoInfinita.fromJson).toList(),
      score: _int(j['score']),
      definidas: _int(j['definidas']),
      sonhosSemVisao: _int(j['sonhosSemVisao']),
      pilaresInfo: info(j['pilaresInfo']),
      testesInfo: info(j['testesInfo']),
      valores: opcoes('valores', 'nome', 'topo'),
      identidades: opcoes('identidades', 'titulo', '_'),
      pessoas: opcoes('pessoas', 'nome', 'trueFan'),
      sonhos: opcoes('sonhos', 'titulo', '_'),
    );
  }
}
