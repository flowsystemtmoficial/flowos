/// Segundo Cérebro · Cursos: progresso por aulas, valor, tópicos e conexões com o Triforce
/// (Habilidades Valiosas e Tarefas). Backend: `cerebro_cursos_routes.js`.
library;

int _int(dynamic v) => v == null ? 0 : (v as num).toInt();
int? _intN(dynamic v) => v == null ? null : (v as num).toInt();
double? _dblN(dynamic v) => v == null ? null : (v as num).toDouble();
Map<String, dynamic> _map(dynamic v) => Map<String, dynamic>.from((v as Map?) ?? const {});
List<Map<String, dynamic>> _lista(dynamic v) => [for (final e in (v as List?) ?? const []) _map(e)];
List<String> _strs(dynamic v) => [for (final e in (v as List?) ?? const []) e.toString()];
DateTime? _date(dynamic v) => v == null ? null : DateTime.tryParse(v.toString())?.toLocal();

enum StatusCurso {
  queroFazer('quero_fazer', 'Quero fazer', '🔖'),
  fazendo('fazendo', 'Fazendo', '📖'),
  pausado('pausado', 'Pausado', '⏸️'),
  concluido('concluido', 'Concluído', '✅'),
  abandonado('abandonado', 'Abandonado', '🚫');

  final String api;
  final String label;
  final String emoji;
  const StatusCurso(this.api, this.label, this.emoji);

  static StatusCurso fromApi(String? v) => values.firstWhere((s) => s.api == v, orElse: () => StatusCurso.queroFazer);
}

typedef HabilidadeRef = ({String id, String nome, String? tipo, String? status});
typedef TarefaRef = ({String id, String titulo, bool vital, bool feita});
typedef ComunidadeRef = ({String id, String nome, String? emailId});
typedef EmailRef = ({String id, String endereco, String? nomeRotulo, String? senha, String? plataformas});

class Curso {
  final String id;
  final String titulo;
  final String? criador;
  final String? plataforma;
  final String? link;
  final StatusCurso status;
  final bool feito;
  final int aulasAssistidas;
  final int? totalAulas;
  final int progressoPct;
  final int? aulasRestantes;
  final String statusProgresso;
  final double? valor;
  final List<String> topicos;
  final String? notas;
  final DateTime? dataInicio;
  final DateTime? dataConclusao;
  final DateTime? ultimaEdicao;
  final List<HabilidadeRef> habilidades;
  final List<TarefaRef> tarefas;
  final int tarefasAbertas;
  final String? emailId;
  final String? emailEndereco;
  final EmailRef? emailConta;
  final bool emailHerdado;
  final String? comunidadeId;
  final String? comunidadeNome;

  const Curso({
    required this.id,
    required this.titulo,
    this.criador,
    this.plataforma,
    this.link,
    this.status = StatusCurso.queroFazer,
    this.feito = false,
    this.aulasAssistidas = 0,
    this.totalAulas,
    this.progressoPct = 0,
    this.aulasRestantes,
    this.statusProgresso = '⚪',
    this.valor,
    this.topicos = const [],
    this.notas,
    this.dataInicio,
    this.dataConclusao,
    this.ultimaEdicao,
    this.habilidades = const [],
    this.tarefas = const [],
    this.tarefasAbertas = 0,
    this.emailId,
    this.emailEndereco,
    this.emailConta,
    this.emailHerdado = false,
    this.comunidadeId,
    this.comunidadeNome,
  });

  factory Curso.fromJson(Map<String, dynamic> j) => Curso(
    id: j['_id'] as String,
    titulo: (j['titulo'] as String?) ?? '',
    criador: j['criador'] as String?,
    plataforma: j['plataforma'] as String?,
    link: j['link'] as String?,
    status: StatusCurso.fromApi(j['status'] as String?),
    feito: j['feito'] == true,
    aulasAssistidas: _int(j['aulasAssistidas']),
    totalAulas: _intN(j['totalAulas']),
    progressoPct: _int(j['progressoPct']),
    aulasRestantes: _intN(j['aulasRestantes']),
    statusProgresso: (j['statusProgresso'] as String?) ?? '⚪',
    valor: _dblN(j['valor']),
    topicos: _strs(j['topicos']),
    notas: j['notas'] as String?,
    dataInicio: _date(j['dataInicio']),
    dataConclusao: _date(j['dataConclusao']),
    ultimaEdicao: _date(j['ultimaEdicao'] ?? j['updatedAt']),
    habilidades: [
      for (final h in _lista(j['habilidades']))
        (
          id: h['_id'] as String,
          nome: (h['nome'] as String?) ?? '',
          tipo: h['tipo'] as String?,
          status: h['status'] as String?,
        ),
    ],
    tarefas: [
      for (final t in _lista(j['tarefas']))
        (
          id: t['_id'] as String,
          titulo: (t['titulo'] as String?) ?? '',
          vital: t['vital'] == true,
          feita: t['feita'] == true,
        ),
    ],
    tarefasAbertas: _int(j['tarefasAbertas']),
    emailId: j['emailId'] as String?,
    emailEndereco: j['emailEndereco'] as String?,
    emailHerdado: j['emailHerdado'] == true,
    comunidadeId: j['comunidadeId'] as String?,
    comunidadeNome: j['comunidade'] is Map ? (j['comunidade']['nome'] as String?) : null,
    emailConta: j['emailConta'] is Map
        ? (
            id: (j['emailConta']['_id'] ?? j['emailConta']['id'] ?? '').toString(),
            endereco: (j['emailConta']['endereco'] ?? '').toString(),
            nomeRotulo: j['emailConta']['nomeRotulo'] as String?,
            senha: j['emailConta']['senha'] as String?,
            plataformas: j['emailConta']['plataformas'] as String?,
          )
        : null,
  );
}

class OpcoesCurso {
  final List<HabilidadeRef> habilidades;
  final List<({String id, String titulo, bool vital})> tarefas;
  final List<EmailRef> emails;
  final List<ComunidadeRef> comunidades;
  const OpcoesCurso(this.habilidades, this.tarefas, [this.emails = const [], this.comunidades = const []]);

  factory OpcoesCurso.fromJson(Map<String, dynamic> j) => OpcoesCurso(
    [
      for (final h in _lista(j['habilidades']))
        (
          id: h['_id'] as String,
          nome: (h['nome'] as String?) ?? '',
          tipo: h['tipo'] as String?,
          status: h['status'] as String?,
        ),
    ],
    [
      for (final t in _lista(j['tarefas']))
        (id: t['_id'] as String, titulo: (t['titulo'] as String?) ?? '', vital: t['vital'] == true),
    ],
    [
      for (final e in _lista(j['emails']))
        (
          id: (e['_id'] ?? e['id'] ?? '').toString(),
          endereco: (e['endereco'] ?? '').toString(),
          nomeRotulo: e['nomeRotulo'] as String?,
          senha: e['senha'] as String?,
          plataformas: e['plataformas'] as String?,
        ),
    ],
    [
      for (final c in _lista(j['comunidades']))
        (id: c['_id'] as String, nome: (c['nome'] as String?) ?? '', emailId: c['emailId'] as String?),
    ],
  );
}

class CursosPayload {
  final List<Curso> cursos;
  final int total;
  final int fazendo;
  final int concluidos;
  final int aulasAssistidas;
  final double investido;
  final int? progressoMedio;
  final List<String> topicos;
  final List<String> criadores;
  final OpcoesCurso opcoes;

  const CursosPayload({
    required this.cursos,
    required this.total,
    required this.fazendo,
    required this.concluidos,
    required this.aulasAssistidas,
    required this.investido,
    required this.progressoMedio,
    required this.topicos,
    required this.criadores,
    required this.opcoes,
  });

  factory CursosPayload.fromJson(Map<String, dynamic> j) {
    final r = _map(j['resumo']);
    return CursosPayload(
      cursos: _lista(j['cursos']).map(Curso.fromJson).toList(),
      total: _int(r['total']),
      fazendo: _int(r['fazendo']),
      concluidos: _int(r['concluidos']),
      aulasAssistidas: _int(r['aulasAssistidas']),
      investido: _dblN(r['investido']) ?? 0,
      progressoMedio: _intN(r['progressoMedio']),
      topicos: _strs(j['topicos']),
      criadores: _strs(j['criadores']),
      opcoes: OpcoesCurso.fromJson(_map(j['opcoes'])),
    );
  }
}
