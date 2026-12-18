/// Zona de Alinhamento: Crie o Plano → Siga o Plano → Revise o Plano → Reforço.
/// Microciclos (fechamento do dia, revisão semanal) e macrociclos (reforço do ciclo, revisão anual).
/// Calculado em `alinhamento_zona_routes.js`.
library;

int _int(dynamic v) => v == null ? 0 : (v as num).toInt();
int? _intN(dynamic v) => v == null ? null : (v as num).toInt();
double? _dblN(dynamic v) => v == null ? null : (v as num).toDouble();
Map<String, dynamic> _map(dynamic v) => Map<String, dynamic>.from((v as Map?) ?? const {});
List<Map<String, dynamic>> _lista(dynamic v) => [for (final e in (v as List?) ?? const []) _map(e)];
List<String> _strs(dynamic v) => [for (final e in (v as List?) ?? const []) e.toString()];
DateTime? _date(dynamic v) => v is String && v.isNotEmpty ? DateTime.tryParse(v) : null;

/// crie | siga | revise
enum EtapaZona {
  crie('crie', 'Crie o Plano', '📝', 'Planejar', '/alinhamento/planejar'),
  siga('siga', 'Siga o Plano', '✅', 'Executar', '/alinhamento/executar'),
  revise('revise', 'Revise o Plano', '🔍', 'Revisar', '/alinhamento/revisar');

  final String api;
  final String titulo;
  final String emoji;
  final String aba;
  final String rota;
  const EtapaZona(this.api, this.titulo, this.emoji, this.aba, this.rota);

  static EtapaZona fromApi(String? v) => values.firstWhere((e) => e.api == v, orElse: () => EtapaZona.crie);
}

class BlocoZona {
  final EtapaZona etapa;
  final String chave;
  final String emoji;
  final String titulo;
  final String pergunta;
  final String rota;

  /// ok | atencao | vazio
  final String status;
  final String resumo;

  const BlocoZona(this.etapa, this.chave, this.emoji, this.titulo, this.pergunta, this.rota, this.status, this.resumo);

  factory BlocoZona.fromJson(Map<String, dynamic> j) => BlocoZona(
    EtapaZona.fromApi(j['etapa'] as String?),
    (j['chave'] as String?) ?? '',
    (j['emoji'] as String?) ?? '',
    (j['titulo'] as String?) ?? '',
    (j['pergunta'] as String?) ?? '',
    (j['rota'] as String?) ?? '/alinhamento/hoje',
    (j['status'] as String?) ?? 'ok',
    (j['resumo'] as String?) ?? '',
  );
}

class ProximoPasso {
  final String titulo;
  final String emoji;
  final String rota;
  final String resumo;
  const ProximoPasso(this.titulo, this.emoji, this.rota, this.resumo);

  static ProximoPasso? fromJson(dynamic v) {
    if (v is! Map) return null;
    final j = _map(v);
    return ProximoPasso(
      (j['titulo'] as String?) ?? '',
      (j['emoji'] as String?) ?? '',
      (j['rota'] as String?) ?? '/alinhamento/hoje',
      (j['resumo'] as String?) ?? '',
    );
  }
}

class Zona {
  final List<BlocoZona> blocos;
  final ProximoPasso? proximo;
  final ({String id, String titulo, int semanaAtual})? cicloAtivo;
  final bool revisaoCicloPendente;
  final bool revisaoAnoSugerida;
  final bool fechamentoFeito;
  final bool revisaoSemanaFeita;

  const Zona({
    required this.blocos,
    required this.proximo,
    required this.cicloAtivo,
    required this.revisaoCicloPendente,
    required this.revisaoAnoSugerida,
    required this.fechamentoFeito,
    required this.revisaoSemanaFeita,
  });

  List<BlocoZona> da(EtapaZona e) => blocos.where((b) => b.etapa == e).toList();

  factory Zona.fromJson(Map<String, dynamic> j) {
    final ciclos = _map(j['ciclos']);
    final macro = _map(ciclos['macro']);
    final micro = _map(ciclos['micro']);
    final c = macro['ciclo'] is Map ? _map(macro['ciclo']) : null;
    return Zona(
      blocos: _lista(j['blocos']).map(BlocoZona.fromJson).toList(),
      proximo: ProximoPasso.fromJson(j['proximo']),
      cicloAtivo: c == null
          ? null
          : (id: c['_id'] as String, titulo: (c['titulo'] as String?) ?? '', semanaAtual: _int(c['semanaAtual'])),
      revisaoCicloPendente: macro['revisaoCicloPendente'] == true,
      revisaoAnoSugerida: macro['revisaoAnoSugerida'] == true,
      fechamentoFeito: micro['fechamentoFeito'] == true,
      revisaoSemanaFeita: micro['revisaoSemanaFeita'] == true,
    );
  }
}

// ── Revisão semanal ──

class MelhoriaAberta {
  final String id;
  final String titulo;
  final String? texto;
  final String projectId;
  final String projeto;
  const MelhoriaAberta(this.id, this.titulo, this.texto, this.projectId, this.projeto);

  factory MelhoriaAberta.fromJson(Map<String, dynamic> j) => MelhoriaAberta(
    j['_id'] as String,
    (j['titulo'] as String?) ?? '',
    j['texto'] as String?,
    (j['projectId'] as String?) ?? '',
    (j['projeto'] as String?) ?? '',
  );
}

class RevisaoSemanaCtx {
  final DateTime semana;
  final DateTime fim;
  final Map<String, dynamic> resumo;
  final List<String> vitorias;
  final Map<String, dynamic>? revisao;
  final List<MelhoriaAberta> melhorias;
  final List<String> insights;
  final List<Map<String, dynamic>> fechamentos;
  final List<({String id, String titulo, String? icone})> identidades;

  /// Desejos de reconhecimento de todos os IDs, com a nota desta semana.
  final List<({String id, String texto, String? identidade, String? icone, int? nota})> reconhecimentos;

  const RevisaoSemanaCtx({
    required this.semana,
    required this.fim,
    required this.resumo,
    required this.vitorias,
    required this.revisao,
    required this.melhorias,
    required this.insights,
    required this.fechamentos,
    required this.identidades,
    this.reconhecimentos = const [],
  });

  int n(String k) => _int(resumo[k]);
  int? get habitosPct => _intN(_map(resumo['habitos'])['pct']);

  factory RevisaoSemanaCtx.fromJson(Map<String, dynamic> j) => RevisaoSemanaCtx(
    semana: _date(j['semana']) ?? DateTime.now(),
    fim: _date(j['fim']) ?? DateTime.now(),
    resumo: _map(j['resumo']),
    vitorias: _strs(j['vitorias']),
    revisao: j['revisao'] is Map ? _map(j['revisao']) : null,
    melhorias: _lista(j['melhorias']).map(MelhoriaAberta.fromJson).toList(),
    insights: [for (final i in _lista(j['insights'])) (i['texto'] as String?) ?? ''],
    fechamentos: _lista(j['fechamentos']),
    identidades: [
      for (final i in _lista(j['identidades']))
        (id: i['_id'] as String, titulo: (i['titulo'] as String?) ?? '', icone: i['icone'] as String?),
    ],
    reconhecimentos: [
      for (final r in _lista(j['reconhecimentos']))
        (
          id: r['_id'] as String,
          texto: (r['texto'] as String?) ?? '',
          identidade: r['identidade'] as String?,
          icone: r['identidadeIcone'] as String?,
          nota: _intN(r['nota']),
        ),
    ],
  );
}

/// Melhoria planejada na revisão: vira tarefa, projeto ou melhoria de um projeto.
enum DestinoMelhoria {
  tarefa('tarefa', 'Tarefa', '✅'),
  projeto('projeto', 'Novo projeto', '📁'),
  melhoria('melhoria', 'Melhoria do projeto', '🔨');

  final String api;
  final String label;
  final String emoji;
  const DestinoMelhoria(this.api, this.label, this.emoji);
}

// ── Fechamento do dia ──

class CandidataVital {
  final String id;
  final String titulo;
  final bool top3;
  final bool vital;
  final DateTime? prazo;
  const CandidataVital(this.id, this.titulo, this.top3, this.vital, this.prazo);

  factory CandidataVital.fromJson(Map<String, dynamic> j) => CandidataVital(
    j['_id'] as String,
    (j['titulo'] as String?) ?? '',
    j['top3'] == true,
    j['vital'] == true,
    _date(j['prazo']),
  );
}

/// Hábito do dia exibido no fechamento (para marcar o que foi seguido).
class HabitoDia {
  final String id;
  final String titulo;
  final String? horario;
  final bool feito;
  const HabitoDia(this.id, this.titulo, this.horario, this.feito);

  factory HabitoDia.fromJson(Map<String, dynamic> j) => HabitoDia(
    '${j['id'] ?? j['_id']}',
    (j['titulo'] as String?) ?? '',
    j['horario'] as String?,
    j['feito'] == true,
  );
}

class FechamentoCtx {
  final DateTime amanha;
  final Map<String, dynamic>? fechamento;
  final List<String> feitasHoje;
  final int habitosProgramados;
  final int habitosFeitos;
  final List<HabitoDia> habitosLista;
  final List<CandidataVital> candidatas;

  const FechamentoCtx({
    required this.amanha,
    required this.fechamento,
    required this.feitasHoje,
    required this.habitosProgramados,
    required this.habitosFeitos,
    this.habitosLista = const [],
    required this.candidatas,
  });

  factory FechamentoCtx.fromJson(Map<String, dynamic> j) {
    final h = _map(j['habitos']);
    return FechamentoCtx(
      amanha: _date(j['amanha']) ?? DateTime.now().add(const Duration(days: 1)),
      fechamento: j['fechamento'] is Map ? _map(j['fechamento']) : null,
      feitasHoje: _strs(j['feitasHoje']),
      habitosProgramados: _int(h['programados']),
      habitosFeitos: _int(h['feitos']),
      habitosLista: _lista(j['habitosLista']).map(HabitoDia.fromJson).toList(),
      candidatas: _lista(j['candidatas']).map(CandidataVital.fromJson).toList(),
    );
  }
}

// ── Reforço do ciclo ──

class MetaReforco {
  final String id;
  final String titulo;
  final int progresso;
  final bool atingida;
  final double? alvo;
  final double? atual;
  final String? unidade;

  /// concluir | proximo | ajustar | descartar
  final String sugestao;

  /// Processos (hábitos/tarefas) da meta e a sugestão: manter (resultado atingido) ou mudar.
  final List<({String id, String titulo, int feitos})> processos;
  final String sugestaoProcesso;
  const MetaReforco(
    this.id,
    this.titulo,
    this.progresso,
    this.atingida,
    this.alvo,
    this.atual,
    this.unidade,
    this.sugestao, [
    this.processos = const [],
    this.sugestaoProcesso = 'manter',
  ]);

  factory MetaReforco.fromJson(Map<String, dynamic> j) => MetaReforco(
    j['_id'] as String,
    (j['titulo'] as String?) ?? '',
    _int(j['progresso']),
    j['atingida'] == true,
    _dblN(j['alvo']),
    _dblN(j['atual']),
    j['unidade'] as String?,
    (j['sugestao'] as String?) ?? 'proximo',
    [
      for (final p in _lista(j['processos']))
        (id: p['_id'] as String, titulo: (p['titulo'] as String?) ?? '', feitos: _int(p['feitos'])),
    ],
    (j['sugestaoProcesso'] as String?) ?? 'manter',
  );
}

typedef RefSimples = ({String id, String titulo, String? icone});
typedef PilarReforco = ({
  String id,
  String titulo,
  String? icone,
  int equilibrio,
  int minutosSemana,
  int? metaSemanalMin,
});

class ReforcoCtx {
  final String cicloId;
  final String cicloTitulo;
  final int? scoreMedio;
  final DateTime fim;
  final List<MetaReforco> metas;
  final List<RefSimples> projetos;
  final List<RefSimples> sonhos;
  final List<PilarReforco> pilares;

  /// Habilidades para a pergunta "qual mais destravou / qual faltou?".
  final List<({String id, String nome, String? tipo})> habilidades;

  const ReforcoCtx({
    required this.cicloId,
    required this.cicloTitulo,
    required this.scoreMedio,
    required this.fim,
    required this.metas,
    required this.projetos,
    required this.sonhos,
    required this.pilares,
    this.habilidades = const [],
  });

  factory ReforcoCtx.fromJson(Map<String, dynamic> j) {
    final c = _map(j['ciclo']);
    List<RefSimples> refs(dynamic v) => [
      for (final e in _lista(v))
        (id: e['_id'] as String, titulo: (e['titulo'] as String?) ?? '', icone: e['icone'] as String?),
    ];
    return ReforcoCtx(
      cicloId: c['_id'] as String,
      cicloTitulo: (c['titulo'] as String?) ?? '',
      scoreMedio: _intN(c['scoreMedio']),
      fim: _date(c['fim']) ?? DateTime.now(),
      metas: _lista(j['metas']).map(MetaReforco.fromJson).toList(),
      projetos: refs(j['projetos']),
      sonhos: refs(j['sonhos']),
      habilidades: [
        for (final h in _lista(j['habilidades']))
          (id: h['_id'] as String, nome: (h['nome'] as String?) ?? '', tipo: h['tipo'] as String?),
      ],
      pilares: [
        for (final p in _lista(j['pilares']))
          (
            id: p['_id'] as String,
            titulo: (p['titulo'] as String?) ?? '',
            icone: p['icone'] as String?,
            equilibrio: _int(p['equilibrio']),
            minutosSemana: _int(p['minutosSemana']),
            metaSemanalMin: _intN(p['metaSemanalMin']),
          ),
      ],
    );
  }
}

// ── Insights e revisão anual ──

class InsightItem {
  final String origem;
  final String emoji;
  final String titulo;
  final String texto;
  final DateTime? data;
  final String? rota;
  const InsightItem(this.origem, this.emoji, this.titulo, this.texto, this.data, this.rota);

  factory InsightItem.fromJson(Map<String, dynamic> j) => InsightItem(
    (j['origem'] as String?) ?? '',
    (j['emoji'] as String?) ?? '💡',
    (j['titulo'] as String?) ?? '',
    (j['texto'] as String?) ?? '',
    _date(j['data']),
    j['rota'] as String?,
  );
}

class RevisaoAnoCtx {
  final int ano;
  final Map<String, dynamic> numeros;
  final List<Map<String, dynamic>> ciclos;
  final List<String> metasAtingidas;
  final List<String> conquistas;
  final Map<String, dynamic>? revisao;

  const RevisaoAnoCtx(this.ano, this.numeros, this.ciclos, this.metasAtingidas, this.conquistas, this.revisao);

  factory RevisaoAnoCtx.fromJson(Map<String, dynamic> j) => RevisaoAnoCtx(
    _int(j['ano']),
    _map(j['numeros']),
    _lista(j['ciclos']),
    _strs(j['metasAtingidas']),
    _strs(j['conquistas']),
    j['revisao'] is Map ? _map(j['revisao']) : null,
  );
}
