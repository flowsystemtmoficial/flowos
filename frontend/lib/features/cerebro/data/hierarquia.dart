/// Hierarquia do Aprendizado: 📋 Conceitos ⊂ 💬 Tópicos ⊂ 🧠 Skills. Backend: `cerebro_hierarquia_routes.js`.
library;

int _int(dynamic v) => v == null ? 0 : (v as num).toInt();
Map<String, dynamic> _map(dynamic v) => Map<String, dynamic>.from((v as Map?) ?? const {});
List<Map<String, dynamic>> _lista(dynamic v) => [for (final e in (v as List?) ?? const []) _map(e)];
List<String> _strs(dynamic v) => [for (final e in (v as List?) ?? const []) e.toString()];
DateTime? _date(dynamic v) => v == null ? null : DateTime.tryParse(v.toString())?.toLocal();

const kImportancias = [
  ('mais_valioso', '🔴 Mais valioso', 0xFFEF4444),
  ('importante', '🟠 Importante', 0xFFF97316),
  ('exemplo', '🟡 Exemplo ou dado', 0xFFEAB308),
];

const kOrigensConceito = {
  'manual': '✍️',
  'livro': '📚',
  'curso': '🎓',
  'pesquisa': '🔎',
  'semente': '🌱',
  'habilidade': '🧠',
  'frase': '💬',
};

class Conceito {
  final String id;
  final String nome;
  final String? definicao;
  final String? exemplo;
  final String? comoAplico;
  final String? importancia;
  final String? topico;
  final String? origemTipo;
  final String? origemId;
  final String? origemTitulo;

  /// Glossário mental & Anotações Estratégicas:
  /// por que importa, onde aparece, quando usar, quando NÃO usar e benefícios/vantagens.
  final String? porque;
  final String? onde;
  final String? quando;
  final String? quandoNaoUsar;
  final String? beneficios;
  final DateTime? ultimaEdicao;

  const Conceito({
    required this.id,
    required this.nome,
    this.definicao,
    this.exemplo,
    this.comoAplico,
    this.importancia,
    this.topico,
    this.origemTipo,
    this.origemId,
    this.origemTitulo,
    this.porque,
    this.onde,
    this.quando,
    this.quandoNaoUsar,
    this.beneficios,
    this.ultimaEdicao,
  });

  factory Conceito.fromJson(Map<String, dynamic> j) => Conceito(
    id: j['_id'] as String,
    nome: (j['nome'] as String?) ?? '',
    definicao: j['definicao'] as String?,
    exemplo: j['exemplo'] as String?,
    comoAplico: j['comoAplico'] as String?,
    importancia: j['importancia'] as String?,
    topico: j['topico'] as String?,
    origemTipo: j['origemTipo'] as String?,
    origemId: j['origemId'] as String?,
    origemTitulo: j['origemTitulo'] as String?,
    porque: j['porque'] as String?,
    onde: j['onde'] as String?,
    quando: j['quando'] as String?,
    quandoNaoUsar: j['quandoNaoUsar'] as String?,
    beneficios: j['beneficios'] as String?,
    ultimaEdicao: _date(j['ultimaEdicao']),
  );
}

class ConceitosPayload {
  final List<Conceito> conceitos;
  final List<String> topicos;
  const ConceitosPayload(this.conceitos, this.topicos);

  factory ConceitosPayload.fromJson(Map<String, dynamic> j) =>
      ConceitosPayload(_lista(j['conceitos']).map(Conceito.fromJson).toList(), _strs(j['topicos']));
}

typedef TopicoRefH = ({String nome, String? id, int conceitos});

class SkillArvore {
  final String id;
  final String nome;
  final String? tipo;
  final List<({String nome, String? id, int conceitos, bool sintese})> topicos;
  final List<Conceito> conceitosDiretos;
  final int totalConceitos;
  const SkillArvore(this.id, this.nome, this.tipo, this.topicos, this.conceitosDiretos, this.totalConceitos);

  factory SkillArvore.fromJson(Map<String, dynamic> j) => SkillArvore(
    j['_id'] as String,
    (j['nome'] as String?) ?? '',
    j['tipo'] as String?,
    [
      for (final t in _lista(j['topicos']))
        (
          nome: (t['nome'] as String?) ?? '',
          id: t['id'] as String?,
          conceitos: _int(t['conceitos']),
          sintese: t['sintese'] == true,
        ),
    ],
    _lista(j['conceitosDiretos']).map(Conceito.fromJson).toList(),
    _int(j['totalConceitos']),
  );
}

class Hierarquia {
  final int skills;
  final int topicos;
  final int conceitos;
  final List<SkillArvore> arvore;
  final List<({String nome, String? id, int conceitos, String? alerta, bool cadastrado})> listaTopicos;
  final List<Conceito> conceitosSoltos;
  final List<TopicoRefH> topicosSemSkill;
  final List<({String id, String nome})> skillsSemTopico;
  final List<({String nome, String? id})> topicosSemConceito;
  final List<TopicoRefH> semSintese;
  final int importarHabilidades;

  const Hierarquia({
    required this.skills,
    required this.topicos,
    required this.conceitos,
    required this.arvore,
    required this.listaTopicos,
    required this.conceitosSoltos,
    required this.topicosSemSkill,
    required this.skillsSemTopico,
    required this.topicosSemConceito,
    required this.semSintese,
    required this.importarHabilidades,
  });

  factory Hierarquia.fromJson(Map<String, dynamic> j) {
    final c = _map(j['contagem']);
    final s = _map(j['soltos']);
    List<TopicoRefH> refs(dynamic v) => [
      for (final t in _lista(v))
        (nome: (t['nome'] as String?) ?? '', id: t['id'] as String?, conceitos: _int(t['conceitos'])),
    ];
    return Hierarquia(
      skills: _int(c['skills']),
      topicos: _int(c['topicos']),
      conceitos: _int(c['conceitos']),
      arvore: _lista(j['arvore']).map(SkillArvore.fromJson).toList(),
      listaTopicos: [
        for (final t in _lista(j['topicos']))
          (
            nome: (t['nome'] as String?) ?? '',
            id: t['id'] as String?,
            conceitos: _int(t['conceitos']),
            alerta: t['alerta'] as String?,
            cadastrado: t['cadastrado'] == true,
          ),
      ],
      conceitosSoltos: _lista(s['conceitos']).map(Conceito.fromJson).toList(),
      topicosSemSkill: refs(s['topicosSemSkill']),
      skillsSemTopico: [
        for (final x in _lista(s['skillsSemTopico'])) (id: x['_id'] as String, nome: (x['nome'] as String?) ?? ''),
      ],
      topicosSemConceito: [
        for (final x in _lista(s['topicosSemConceito'])) (nome: (x['nome'] as String?) ?? '', id: x['id'] as String?),
      ],
      semSintese: refs(s['semSintese']),
      importarHabilidades: _int(j['importarHabilidades']),
    );
  }
}

class ArvoreSkill {
  final List<({String nome, String? id, String? sintese, List<Conceito> conceitos})> topicos;
  final List<Conceito> conceitosDiretos;
  final int totalConceitos;
  const ArvoreSkill(this.topicos, this.conceitosDiretos, this.totalConceitos);

  factory ArvoreSkill.fromJson(Map<String, dynamic> j) => ArvoreSkill(
    [
      for (final t in _lista(j['topicos']))
        (
          nome: (t['nome'] as String?) ?? '',
          id: t['id'] as String?,
          sintese: t['sintese'] as String?,
          conceitos: _lista(t['conceitos']).map(Conceito.fromJson).toList(),
        ),
    ],
    _lista(j['conceitosDiretos']).map(Conceito.fromJson).toList(),
    _int(j['totalConceitos']),
  );
}
