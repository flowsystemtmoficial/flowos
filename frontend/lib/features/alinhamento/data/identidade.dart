/// Modelos do ID Pessoal (Alinhamento APP). Estatísticas, XP e nível vêm
/// calculados do backend (`alinhamento_identidade_routes.js`).
library;

import 'visao.dart';

DateTime? _date(dynamic v) => v is String && v.isNotEmpty ? DateTime.tryParse(v) : null;
int _int(dynamic v) => v == null ? 0 : (v as num).toInt();
int? _intOrNull(dynamic v) => v == null ? null : (v as num).toInt();
double _double(dynamic v) => v == null ? 0 : (v as num).toDouble();
Map<String, dynamic> _map(dynamic v) => Map<String, dynamic>.from((v as Map?) ?? const {});

class Identidade {
  final String id;
  final String titulo;
  final String? descricao;
  final String? icone;
  final String? capaStorageId;
  final String? capaUrl;

  const Identidade({
    required this.id,
    required this.titulo,
    required this.descricao,
    required this.icone,
    required this.capaStorageId,
    required this.capaUrl,
  });

  factory Identidade.fromJson(Map<String, dynamic> j) => Identidade(
    id: j['_id'] as String,
    titulo: (j['titulo'] as String?) ?? '',
    descricao: j['descricao'] as String?,
    icone: j['icone'] as String?,
    capaStorageId: j['capaStorageId'] as String?,
    capaUrl: j['capaUrl'] as String?,
  );
}

class StatsIdentidade {
  final int totalMetas;
  final int metasAtingidas;
  final int? mediaProgressoMetas;
  final int totalConquistas;
  final int totalMarcos;
  final int tempoGastoMin;
  final double tempoGastoHoras;
  final int totalTarefas;
  final int tarefasFeitas;
  final int tarefasAtrasadas;
  final int totalHabilidades;
  final int habilidadesAtivas;
  final String? ultimaTarefaTitulo;
  final DateTime? ultimaTarefaData;
  final String statusMetas;
  final String statusConquistas;
  final String statusConhecimento;
  final String statusTarefas;
  final int xpConhecimento;
  final int xpTarefas;
  final int xpTarefasVitais;
  final int xpTempo;
  final int xpMetas;
  final int xpConquistas;
  final int xpMarcos;
  final int xpSequencia;
  final int xpAlinhamento;
  final int xpTotal;
  final int nivel;
  final int xpNoNivel;
  final int xpProximoNivel;
  final int xpRestante;
  final String statusAvatar;

  const StatsIdentidade({
    required this.totalMetas,
    required this.metasAtingidas,
    required this.mediaProgressoMetas,
    required this.totalConquistas,
    required this.totalMarcos,
    required this.tempoGastoMin,
    required this.tempoGastoHoras,
    required this.totalTarefas,
    required this.tarefasFeitas,
    required this.tarefasAtrasadas,
    required this.totalHabilidades,
    required this.habilidadesAtivas,
    required this.ultimaTarefaTitulo,
    required this.ultimaTarefaData,
    required this.statusMetas,
    required this.statusConquistas,
    required this.statusConhecimento,
    required this.statusTarefas,
    required this.xpConhecimento,
    required this.xpTarefas,
    required this.xpTarefasVitais,
    required this.xpTempo,
    required this.xpMetas,
    required this.xpConquistas,
    required this.xpMarcos,
    required this.xpSequencia,
    required this.xpAlinhamento,
    required this.xpTotal,
    required this.nivel,
    required this.xpNoNivel,
    required this.xpProximoNivel,
    required this.xpRestante,
    required this.statusAvatar,
  });

  double get progressoNivel => xpProximoNivel == 0 ? 0 : xpNoNivel / xpProximoNivel;

  factory StatsIdentidade.fromJson(Map<String, dynamic> j) {
    final ultima = j['ultimaTarefaVencida'] is Map ? _map(j['ultimaTarefaVencida']) : null;
    return StatsIdentidade(
      totalMetas: _int(j['totalMetas']),
      metasAtingidas: _int(j['metasAtingidas']),
      mediaProgressoMetas: _intOrNull(j['mediaProgressoMetas']),
      totalConquistas: _int(j['totalConquistas']),
      totalMarcos: _int(j['totalMarcos']),
      tempoGastoMin: _int(j['tempoGastoMin']),
      tempoGastoHoras: _double(j['tempoGastoHoras']),
      totalTarefas: _int(j['totalTarefas']),
      tarefasFeitas: _int(j['tarefasFeitas']),
      tarefasAtrasadas: _int(j['tarefasAtrasadas']),
      totalHabilidades: _int(j['totalHabilidades']),
      habilidadesAtivas: _int(j['habilidadesAtivas']),
      ultimaTarefaTitulo: ultima?['titulo'] as String?,
      ultimaTarefaData: _date(ultima?['feitaEm']),
      statusMetas: (j['statusMetas'] as String?) ?? '',
      statusConquistas: (j['statusConquistas'] as String?) ?? '',
      statusConhecimento: (j['statusConhecimento'] as String?) ?? '',
      statusTarefas: (j['statusTarefas'] as String?) ?? '',
      xpConhecimento: _int(j['xpConhecimento']),
      xpTarefas: _int(j['xpTarefas']),
      xpTarefasVitais: _int(j['xpTarefasVitais']),
      xpTempo: _int(j['xpTempo']),
      xpMetas: _int(j['xpMetas']),
      xpConquistas: _int(j['xpConquistas']),
      xpMarcos: _int(j['xpMarcos']),
      xpSequencia: _int(j['xpSequencia']),
      xpAlinhamento: _int(j['xpAlinhamento']),
      xpTotal: _int(j['xpTotal']),
      nivel: _int(j['nivel']),
      xpNoNivel: _int(j['xpNoNivel']),
      xpProximoNivel: _int(j['xpProximoNivel']),
      xpRestante: _int(j['xpRestante']),
      statusAvatar: (j['statusAvatar'] as String?) ?? '',
    );
  }
}

/// Item da lista de IDs (card): identidade + estatísticas resumidas.
// ── Índice de Coerência ───────────────────────────────────────────────────────

enum SeveridadeAlerta { alta, media, baixa }

class AlertaCoerencia {
  final SeveridadeAlerta severidade;
  final String mensagem;
  const AlertaCoerencia(this.severidade, this.mensagem);

  factory AlertaCoerencia.fromJson(Map<String, dynamic> j) => AlertaCoerencia(
    SeveridadeAlerta.values.firstWhere((s) => s.name == j['severidade'], orElse: () => SeveridadeAlerta.baixa),
    (j['mensagem'] as String?) ?? '',
  );
}

class ComponenteCoerencia {
  final String chave;
  final String label;
  final int pontos;
  final int max;
  final String detalhe;
  const ComponenteCoerencia(this.chave, this.label, this.pontos, this.max, this.detalhe);

  factory ComponenteCoerencia.fromJson(Map<String, dynamic> j) => ComponenteCoerencia(
    (j['chave'] as String?) ?? '',
    (j['label'] as String?) ?? '',
    _int(j['pontos']),
    _int(j['max']),
    (j['detalhe'] as String?) ?? '',
  );
}

/// Quanto a execução do ID está ligada à direção (visões) e acontecendo de fato (0–100).
class Coerencia {
  final int indice;
  final String nivel;
  final List<ComponenteCoerencia> componentes;
  final List<AlertaCoerencia> alertas;
  const Coerencia(this.indice, this.nivel, this.componentes, this.alertas);

  factory Coerencia.fromJson(Map<String, dynamic> j) => Coerencia(
    _int(j['indice']),
    (j['nivel'] as String?) ?? '',
    ((j['componentes'] as List?) ?? const []).map((e) => ComponenteCoerencia.fromJson(_map(e))).toList(),
    ((j['alertas'] as List?) ?? const []).map((e) => AlertaCoerencia.fromJson(_map(e))).toList(),
  );
}

class IdentidadeResumo {
  final Identidade identidade;
  final StatsIdentidade stats;
  final Coerencia coerencia;
  final int totalVisoes;
  final int totalGrandesSonhos;
  const IdentidadeResumo(this.identidade, this.stats, this.coerencia, this.totalVisoes, this.totalGrandesSonhos);

  factory IdentidadeResumo.fromJson(Map<String, dynamic> j) => IdentidadeResumo(
    Identidade.fromJson(j),
    StatsIdentidade.fromJson(_map(j['stats'])),
    Coerencia.fromJson(_map(j['coerencia'])),
    _int(j['totalVisoes']),
    _int(j['totalGrandesSonhos']),
  );
}

/// Lista de IDs + visões ativas que ainda não servem a nenhum ID.
class ListaIdentidades {
  final List<IdentidadeResumo> identidades;
  final List<({String id, String titulo})> visoesSemId;
  const ListaIdentidades(this.identidades, this.visoesSemId);

  factory ListaIdentidades.fromJson(Map<String, dynamic> j) => ListaIdentidades(
    ((j['identidades'] as List?) ?? const []).map((e) => IdentidadeResumo.fromJson(_map(e))).toList(),
    [
      for (final e in (j['visoesSemId'] as List?) ?? const [])
        (id: _map(e)['_id'] as String, titulo: (_map(e)['titulo'] as String?) ?? ''),
    ],
  );
}

class Meta {
  final String id;
  final String titulo;

  /// Progresso salvo (sincronizado com o cálculo de ciclos/alvo no backend).
  final int progresso;
  final DateTime? dataAlvo;
  final DateTime? atingidaEm;
  final String? visionId;
  final String? pillarId;

  // Meta completa
  final String? identityId;
  final String? parentId;
  final double? alvo;
  final double atual;
  final String? unidade;
  final PrioridadeSonho? prioridade;
  final CicloMeta? ciclo;
  final String? revisao;

  /// Meta crucialmente importante (no máximo 3 em foco).
  final bool foco;

  /// 🚀 Meta audaciosa (BHAG / 10x).
  final bool audaciosa;

  /// Indicadores calculados (só nas telas de metas).
  final MetaCalc? calc;

  const Meta(
    this.id,
    this.titulo,
    this.progresso,
    this.dataAlvo,
    this.atingidaEm,
    this.visionId,
    this.pillarId, {
    this.identityId,
    this.parentId,
    this.alvo,
    this.atual = 0,
    this.unidade,
    this.prioridade,
    this.ciclo,
    this.revisao,
    this.foco = false,
    this.audaciosa = false,
    this.calc,
  });

  bool get atingida => calc?.atingida ?? (atingidaEm != null || progresso >= 100);
  int get progressoAtual => calc?.progresso ?? progresso;

  factory Meta.fromJson(Map<String, dynamic> j) => Meta(
    j['_id'] as String,
    (j['titulo'] as String?) ?? '',
    _int(j['progresso']),
    _date(j['dataAlvo']),
    _date(j['atingidaEm']),
    j['visionId'] as String?,
    j['pillarId'] as String?,
    identityId: j['identityId'] as String?,
    parentId: j['parentId'] as String?,
    alvo: j['alvo'] == null ? null : _double(j['alvo']),
    atual: _double(j['atual']),
    unidade: j['unidade'] as String?,
    prioridade: PrioridadeSonho.fromApi(j['prioridade'] as String?),
    ciclo: CicloMeta.fromApi(j['ciclo'] as String?),
    revisao: j['revisao'] as String?,
    foco: j['foco'] == true,
    audaciosa: j['audaciosa'] == true,
    calc: j['calc'] is Map ? MetaCalc.fromJson(_map(j['calc'])) : null,
  );
}

/// Ciclo da meta, do maior para o menor.
enum CicloMeta {
  anual('anual', 'Anual'),
  semestral('semestral', 'Semestral'),
  trimestral('trimestral', 'Trimestral'),
  mensal('mensal', 'Mensal'),
  semanal('semanal', 'Semanal');

  final String api;
  final String label;
  const CicloMeta(this.api, this.label);

  static CicloMeta? fromApi(String? v) {
    for (final c in CicloMeta.values) {
      if (c.api == v) return c;
    }
    return null;
  }

  /// Ciclo sugerido para as metas menores (anual → trimestral → mensal → semanal).
  CicloMeta? get menor => switch (this) {
    CicloMeta.anual => CicloMeta.trimestral,
    CicloMeta.semestral => CicloMeta.trimestral,
    CicloMeta.trimestral => CicloMeta.mensal,
    CicloMeta.mensal => CicloMeta.semanal,
    CicloMeta.semanal => null,
  };
}

/// Indicadores de uma meta calculados no backend.
class MetaCalc {
  final int progresso;
  final double valorTotal;
  final double somaCiclosMenores;
  final int? mediaCiclosMenores;
  final int ciclosMenores;
  final int? progressoCicloMaior;
  final String? cicloMaiorTitulo;
  final bool atingida;
  final int? diasRestantes;
  final double? falta;
  final double? metaDiaria;
  final String deadline;
  final String status;
  final int ano;
  final int planos;
  final int planosFeitos;
  final String? pilarTitulo;
  final String? pilarIcone;
  final String? identidadeTitulo;
  final String? identidadeIcone;
  final String? sonhoTitulo;
  final String? sonhoIcone;

  // Processos vitais → resultado
  final List<ProcessoMeta> processos;
  final int? aderenciaProcessos;
  final String statusProcessos;
  final double? ritmoDiario;
  final DateTime? dataPrevista;
  final int? atrasoPrevistoDias;
  final String? statusRitmo;
  final String? diagnostico;
  final String? proximoPasso;
  final bool conquistaRegistrada;

  const MetaCalc({
    this.processos = const [],
    this.aderenciaProcessos,
    this.statusProcessos = '',
    this.ritmoDiario,
    this.dataPrevista,
    this.atrasoPrevistoDias,
    this.statusRitmo,
    this.diagnostico,
    this.proximoPasso,
    this.conquistaRegistrada = false,
    required this.progresso,
    required this.valorTotal,
    required this.somaCiclosMenores,
    required this.mediaCiclosMenores,
    required this.ciclosMenores,
    required this.progressoCicloMaior,
    required this.cicloMaiorTitulo,
    required this.atingida,
    required this.diasRestantes,
    required this.falta,
    required this.metaDiaria,
    required this.deadline,
    required this.status,
    required this.ano,
    required this.planos,
    required this.planosFeitos,
    required this.pilarTitulo,
    required this.pilarIcone,
    required this.identidadeTitulo,
    required this.identidadeIcone,
    required this.sonhoTitulo,
    required this.sonhoIcone,
  });

  factory MetaCalc.fromJson(Map<String, dynamic> j) => MetaCalc(
    processos: ((j['processos'] as List?) ?? const []).map((e) => ProcessoMeta.fromJson(_map(e))).toList(),
    aderenciaProcessos: _intOrNull(j['aderenciaProcessos']),
    statusProcessos: (j['statusProcessos'] as String?) ?? '',
    ritmoDiario: j['ritmoDiario'] == null ? null : _double(j['ritmoDiario']),
    dataPrevista: _date(j['dataPrevista']),
    atrasoPrevistoDias: _intOrNull(j['atrasoPrevistoDias']),
    statusRitmo: j['statusRitmo'] as String?,
    diagnostico: j['diagnostico'] as String?,
    proximoPasso: j['proximoPasso'] as String?,
    conquistaRegistrada: j['conquistaRegistrada'] == true,
    progresso: _int(j['progresso']),
    valorTotal: _double(j['valorTotal']),
    somaCiclosMenores: _double(j['somaCiclosMenores']),
    mediaCiclosMenores: _intOrNull(j['mediaCiclosMenores']),
    ciclosMenores: _int(j['ciclosMenores']),
    progressoCicloMaior: _intOrNull(j['progressoCicloMaior']),
    cicloMaiorTitulo: j['cicloMaiorTitulo'] as String?,
    atingida: j['atingida'] == true,
    diasRestantes: _intOrNull(j['diasRestantes']),
    falta: j['falta'] == null ? null : _double(j['falta']),
    metaDiaria: j['metaDiaria'] == null ? null : _double(j['metaDiaria']),
    deadline: (j['deadline'] as String?) ?? '',
    status: (j['status'] as String?) ?? '',
    ano: _int(j['ano']),
    planos: _int(j['planos']),
    planosFeitos: _int(j['planosFeitos']),
    pilarTitulo: j['pilarTitulo'] as String?,
    pilarIcone: j['pilarIcone'] as String?,
    identidadeTitulo: j['identidadeTitulo'] as String?,
    identidadeIcone: j['identidadeIcone'] as String?,
    sonhoTitulo: j['sonhoTitulo'] as String?,
    sonhoIcone: j['sonhoIcone'] as String?,
  );
}

class MetasDados {
  final List<Meta> metas;
  final List<OpcaoRef> pilares;
  final List<OpcaoRef> identidades;
  final List<OpcaoRef> sonhos;
  final int total;
  final int atingidas;
  final int ativas;
  final int atrasadas;
  final int? progressoMedio;
  final List<int> anos;

  const MetasDados({
    required this.metas,
    required this.pilares,
    required this.identidades,
    required this.sonhos,
    required this.total,
    required this.atingidas,
    required this.ativas,
    required this.atrasadas,
    required this.progressoMedio,
    required this.anos,
  });

  factory MetasDados.fromJson(Map<String, dynamic> j) {
    final o = _map(j['opcoes']);
    final r = _map(j['resumo']);
    List<OpcaoRef> refs(String k) => [
      for (final e in (o[k] as List?) ?? const [])
        (
          id: _map(e)['_id'] as String,
          titulo: (_map(e)['titulo'] as String?) ?? '',
          icone: _map(e)['icone'] as String?,
        ),
    ];
    return MetasDados(
      metas: ((j['metas'] as List?) ?? const []).map((e) => Meta.fromJson(_map(e))).toList(),
      pilares: refs('pilares'),
      identidades: refs('identidades'),
      sonhos: refs('sonhos'),
      total: _int(r['total']),
      atingidas: _int(r['atingidas']),
      ativas: _int(r['ativas']),
      atrasadas: _int(r['atrasadas']),
      progressoMedio: _intOrNull(r['progressoMedio']),
      anos: ((r['anos'] as List?) ?? const []).map((e) => _int(e)).toList(),
    );
  }
}

class MetaDetalhe {
  final Meta meta;
  final Meta? cicloMaior;
  final List<Meta> ciclosMenores;
  final List<Tarefa> planos;

  /// Processos vitais: hábitos (diárias) e habilidades que movem a meta.
  final List<Tarefa> habitos;
  final List<Habilidade> habilidades;
  const MetaDetalhe(this.meta, this.cicloMaior, this.ciclosMenores, this.planos, this.habitos, this.habilidades);

  factory MetaDetalhe.fromJson(Map<String, dynamic> j) => MetaDetalhe(
    Meta.fromJson(_map(j['meta'])),
    j['cicloMaior'] is Map ? Meta.fromJson(_map(j['cicloMaior'])) : null,
    ((j['ciclosMenores'] as List?) ?? const []).map((e) => Meta.fromJson(_map(e))).toList(),
    ((j['planos'] as List?) ?? const []).map((e) => Tarefa.fromJson(_map(e))).toList(),
    ((j['habitos'] as List?) ?? const []).map((e) => Tarefa.fromJson(_map(e))).toList(),
    ((j['habilidades'] as List?) ?? const []).map((e) => Habilidade.fromJson(_map(e))).toList(),
  );
}

/// Processo vital ligado a uma meta (resumo para cards, Hoje e Mapa do Sonho).
class ProcessoMeta {
  final String id;
  final bool habito; // false = habilidade
  final String titulo;
  final bool vital;
  final int? pct; // aderência do hábito (7 dias)
  final int? consumo; // consumo de materiais da habilidade
  final bool programadoHoje;
  final bool feitoHoje;
  const ProcessoMeta(
    this.id,
    this.habito,
    this.titulo,
    this.vital,
    this.pct,
    this.consumo,
    this.programadoHoje,
    this.feitoHoje,
  );

  factory ProcessoMeta.fromJson(Map<String, dynamic> j) => ProcessoMeta(
    j['id'] as String,
    j['tipo'] == 'habito',
    (j['titulo'] as String?) ?? '',
    j['vital'] == true,
    _intOrNull(j['pct']),
    _intOrNull(j['consumo']),
    j['programadoHoje'] == true,
    j['feitoHoje'] == true,
  );
}

/// "300", "12,5".
String numeroCurto(double v) => v == v.roundToDouble()
    ? v.toInt().toString()
    : v.toStringAsFixed(2).replaceAll(RegExp(r'0+$'), '').replaceAll('.', ',');

class Conquista {
  final String id;
  final String titulo;
  final bool marco;
  final DateTime? data;
  final String? visionId;

  // Conquista da Jornada completa
  final String? identityId;
  final String? oQueFuncionou;
  final String? categoria;
  final DificuldadeConquista? dificuldade;
  final String? goalId;
  final String? link;
  final DateTime? inicio;

  // Só na tela de conquistas (calculado no backend)
  final int? xp;
  final int? diasJornada;
  final int? diasDesde;
  final String? identidadeTitulo;
  final String? identidadeIcone;
  final String? visaoTitulo;
  final String? visaoIcone;
  final String? metaTitulo;

  const Conquista(
    this.id,
    this.titulo,
    this.marco,
    this.data,
    this.visionId, {
    this.identityId,
    this.oQueFuncionou,
    this.categoria,
    this.dificuldade,
    this.goalId,
    this.link,
    this.inicio,
    this.xp,
    this.diasJornada,
    this.diasDesde,
    this.identidadeTitulo,
    this.identidadeIcone,
    this.visaoTitulo,
    this.visaoIcone,
    this.metaTitulo,
  });

  factory Conquista.fromJson(Map<String, dynamic> j) => Conquista(
    j['_id'] as String,
    (j['titulo'] as String?) ?? '',
    j['tipo'] == 'marco',
    _date(j['data']),
    j['visionId'] as String?,
    identityId: j['identityId'] as String?,
    oQueFuncionou: j['oQueFuncionou'] as String?,
    categoria: j['categoria'] as String?,
    dificuldade: DificuldadeConquista.fromApi(j['dificuldade'] as String?),
    goalId: j['goalId'] as String?,
    link: j['link'] as String?,
    inicio: _date(j['inicio']),
    xp: _intOrNull(j['xp']),
    diasJornada: _intOrNull(j['diasJornada']),
    diasDesde: _intOrNull(j['diasDesde']),
    identidadeTitulo: j['identidadeTitulo'] as String?,
    identidadeIcone: j['identidadeIcone'] as String?,
    visaoTitulo: j['visaoTitulo'] as String?,
    visaoIcone: j['visaoIcone'] as String?,
    metaTitulo: j['metaTitulo'] as String?,
  );
}

enum DificuldadeConquista {
  facil('facil', 'Fácil', '🟢'),
  media('media', 'Média', '🟡'),
  dificil('dificil', 'Difícil', '🟠'),
  epica('epica', 'Épica', '🔴');

  final String api;
  final String label;
  final String emoji;
  const DificuldadeConquista(this.api, this.label, this.emoji);

  static DificuldadeConquista? fromApi(String? v) {
    for (final d in DificuldadeConquista.values) {
      if (d.api == v) return d;
    }
    return null;
  }
}

/// Categorias sugeridas para conquistas (o campo aceita qualquer texto).
const kCategoriasConquista = [
  'Pessoal',
  'Profissional',
  'Saúde',
  'Financeiro',
  'Aprendizado',
  'Relacionamentos',
  'Criativo',
  'Espiritual',
];

class ConquistasDados {
  final List<Conquista> conquistas;
  final int total;
  final int totalConquistas;
  final int marcos;
  final int noAno;
  final int xpTotal;
  final int? mediaDiasJornada;
  final List<({String chave, int total})> porCategoria;
  final List<({String chave, int total})> porDificuldade;
  final List<OpcaoRef> identidades;
  final List<OpcaoRef> visoes;
  final List<OpcaoRef> metas;

  const ConquistasDados({
    required this.conquistas,
    required this.total,
    required this.totalConquistas,
    required this.marcos,
    required this.noAno,
    required this.xpTotal,
    required this.mediaDiasJornada,
    required this.porCategoria,
    required this.porDificuldade,
    required this.identidades,
    required this.visoes,
    required this.metas,
  });

  factory ConquistasDados.fromJson(Map<String, dynamic> j) {
    final r = _map(j['resumo']);
    final o = _map(j['opcoes']);
    List<OpcaoRef> refs(String k) => [
      for (final e in (o[k] as List?) ?? const [])
        (
          id: _map(e)['_id'] as String,
          titulo: (_map(e)['titulo'] as String?) ?? '',
          icone: _map(e)['icone'] as String?,
        ),
    ];
    List<({String chave, int total})> cont(String k) => [
      for (final e in (r[k] as List?) ?? const [])
        (chave: (_map(e)['chave'] as String?) ?? '', total: _int(_map(e)['total'])),
    ];
    return ConquistasDados(
      conquistas: ((j['conquistas'] as List?) ?? const []).map((e) => Conquista.fromJson(_map(e))).toList(),
      total: _int(r['total']),
      totalConquistas: _int(r['conquistas']),
      marcos: _int(r['marcos']),
      noAno: _int(r['noAno']),
      xpTotal: _int(r['xpTotal']),
      mediaDiasJornada: _intOrNull(r['mediaDiasJornada']),
      porCategoria: cont('porCategoria'),
      porDificuldade: cont('porDificuldade'),
      identidades: refs('identidades'),
      visoes: refs('visoes'),
      metas: refs('metas'),
    );
  }
}

enum StatusHabilidade {
  ativa('ativa', 'Ativa'),
  pausada('pausada', 'Pausada'),
  dominada('dominada', 'Dominada');

  final String api;
  final String label;
  const StatusHabilidade(this.api, this.label);

  static StatusHabilidade fromApi(String? v) =>
      StatusHabilidade.values.firstWhere((s) => s.api == v, orElse: () => StatusHabilidade.ativa);
}

/// 🛠️ Hard skill (técnica, ligada à profissão) × 💛 Soft skill (comportamental, o modo de executar).
enum TipoSkill {
  hard('hard', 'Hard skill', '🛠️', 'Técnica: campo do conhecimento ligado à sua profissão.'),
  soft('soft', 'Soft skill', '💛', 'Comportamental: dita o modo como você executa as tarefas vitais.');

  final String api;
  final String label;
  final String emoji;
  final String descricao;
  const TipoSkill(this.api, this.label, this.emoji, this.descricao);

  static TipoSkill? fromApi(String? v) {
    for (final t in values) {
      if (t.api == v) return t;
    }
    return null;
  }
}

class Habilidade {
  final String id;
  final String nome;
  final StatusHabilidade status;
  final double horas;
  final String? visionId;
  final String? pillarId;

  // Habilidade Valiosa completa
  final String? identityId;
  final String? proposito;
  final PrioridadeSonho? importancia;
  final DateTime? inicio;
  final HabilidadeStats? stats;
  final String? pilarTitulo;
  final String? pilarIcone;
  final String? identidadeTitulo;
  final String? identidadeIcone;
  final String? visaoTitulo;
  final String? visaoIcone;

  /// Meta que esta habilidade capacita (processo vital).
  final String? goalId;

  final TipoSkill? tipo;

  /// Projeto que exige esta habilidade.
  final String? projectId;

  const Habilidade(
    this.id,
    this.nome,
    this.status,
    this.horas,
    this.visionId,
    this.pillarId, {
    this.identityId,
    this.proposito,
    this.importancia,
    this.inicio,
    this.stats,
    this.pilarTitulo,
    this.pilarIcone,
    this.identidadeTitulo,
    this.identidadeIcone,
    this.visaoTitulo,
    this.visaoIcone,
    this.goalId,
    this.tipo,
    this.projectId,
  });

  factory Habilidade.fromJson(Map<String, dynamic> j) => Habilidade(
    j['_id'] as String,
    (j['nome'] as String?) ?? '',
    StatusHabilidade.fromApi(j['status'] as String?),
    _double(j['horas']),
    j['visionId'] as String?,
    j['pillarId'] as String?,
    identityId: j['identityId'] as String?,
    proposito: j['proposito'] as String?,
    importancia: PrioridadeSonho.fromApi(j['importancia'] as String?),
    inicio: _date(j['inicio']),
    stats: j['stats'] is Map ? HabilidadeStats.fromJson(_map(j['stats'])) : null,
    pilarTitulo: j['pilarTitulo'] as String?,
    pilarIcone: j['pilarIcone'] as String?,
    identidadeTitulo: j['identidadeTitulo'] as String?,
    identidadeIcone: j['identidadeIcone'] as String?,
    visaoTitulo: j['visaoTitulo'] as String?,
    visaoIcone: j['visaoIcone'] as String?,
    goalId: j['goalId'] as String?,
    tipo: TipoSkill.fromApi(j['tipo'] as String?),
    projectId: j['projectId'] as String?,
  );
}

/// Consumo de materiais e conhecimento de uma habilidade (calculado no backend).
class HabilidadeStats {
  final int totalLivros;
  final int livrosLidos;
  final int totalCursos;
  final int cursosConcluidos;
  final int totalPesquisas;
  final int pesquisasConcluidas;
  final int totalMidia;
  final int midiaConsumida;
  final int consumindo;
  final int totalExperts;
  final int totalInspiracoes;
  final int totalTopicos;
  final int totalMateriais;
  final int materiaisConcluidos;
  final int? progressoConsumo;
  final String statusConsumo;
  final double horasTotal;
  final int xpConhecimento;
  final String statusXp;

  const HabilidadeStats({
    required this.totalLivros,
    required this.livrosLidos,
    required this.totalCursos,
    required this.cursosConcluidos,
    required this.totalPesquisas,
    required this.pesquisasConcluidas,
    required this.totalMidia,
    required this.midiaConsumida,
    required this.consumindo,
    required this.totalExperts,
    required this.totalInspiracoes,
    required this.totalTopicos,
    required this.totalMateriais,
    required this.materiaisConcluidos,
    required this.progressoConsumo,
    required this.statusConsumo,
    required this.horasTotal,
    required this.xpConhecimento,
    required this.statusXp,
  });

  factory HabilidadeStats.fromJson(Map<String, dynamic> j) => HabilidadeStats(
    totalLivros: _int(j['totalLivros']),
    livrosLidos: _int(j['livrosLidos']),
    totalCursos: _int(j['totalCursos']),
    cursosConcluidos: _int(j['cursosConcluidos']),
    totalPesquisas: _int(j['totalPesquisas']),
    pesquisasConcluidas: _int(j['pesquisasConcluidas']),
    totalMidia: _int(j['totalMidia']),
    midiaConsumida: _int(j['midiaConsumida']),
    consumindo: _int(j['consumindo']),
    totalExperts: _int(j['totalExperts']),
    totalInspiracoes: _int(j['totalInspiracoes']),
    totalTopicos: _int(j['totalTopicos']),
    totalMateriais: _int(j['totalMateriais']),
    materiaisConcluidos: _int(j['materiaisConcluidos']),
    progressoConsumo: _intOrNull(j['progressoConsumo']),
    statusConsumo: (j['statusConsumo'] as String?) ?? '',
    horasTotal: _double(j['horasTotal']),
    xpConhecimento: _int(j['xpConhecimento']),
    statusXp: (j['statusXp'] as String?) ?? '',
  );
}

enum TipoSkillItem {
  livro('livro', 'Livro', '📚'),
  curso('curso', 'Curso', '🎓'),
  pesquisa('pesquisa', 'Pesquisa', '🔎'),
  midia('midia', 'Mídia', '🎧'),
  expert('expert', 'Mentor / Expert', '🧙🏻‍♂️'),
  inspiracao('inspiracao', 'Fonte de inspiração', '✨'),
  topico('topico', 'Tópico / Conceito', '💎');

  final String api;
  final String label;
  final String emoji;
  const TipoSkillItem(this.api, this.label, this.emoji);

  bool get material => this == livro || this == curso || this == pesquisa || this == midia;

  static TipoSkillItem? fromApi(String? v) {
    for (final t in TipoSkillItem.values) {
      if (t.api == v) return t;
    }
    return null;
  }
}

enum StatusSkillItem {
  quero('quero', 'Quero', '📥'),
  consumindo('consumindo', 'Consumindo', '📖'),
  concluido('concluido', 'Concluído', '✅');

  final String api;
  final String label;
  final String emoji;
  const StatusSkillItem(this.api, this.label, this.emoji);

  StatusSkillItem get proximo => StatusSkillItem.values[(index + 1) % StatusSkillItem.values.length];

  static StatusSkillItem fromApi(String? v) =>
      StatusSkillItem.values.firstWhere((s) => s.api == v, orElse: () => StatusSkillItem.quero);
}

/// Item de uma habilidade: material, mentor/expert, inspiração ou tópico.
class SkillItem {
  final String id;
  final TipoSkillItem tipo;
  final String titulo;
  final String? autor;
  final String? link;
  final StatusSkillItem status;
  final int progresso;
  final double horas;
  final String? notas;
  final String? aplicacao;

  const SkillItem({
    required this.id,
    required this.tipo,
    required this.titulo,
    required this.autor,
    required this.link,
    required this.status,
    required this.progresso,
    required this.horas,
    required this.notas,
    required this.aplicacao,
  });

  static SkillItem? fromJson(Map<String, dynamic> j) {
    final tipo = TipoSkillItem.fromApi(j['tipo'] as String?);
    if (tipo == null) return null;
    return SkillItem(
      id: j['_id'] as String,
      tipo: tipo,
      titulo: (j['titulo'] as String?) ?? '',
      autor: j['autor'] as String?,
      link: j['link'] as String?,
      status: StatusSkillItem.fromApi(j['status'] as String?),
      progresso: _int(j['progresso']),
      horas: _double(j['horas']),
      notas: j['notas'] as String?,
      aplicacao: j['aplicacao'] as String?,
    );
  }
}

class HabilidadesDados {
  final List<Habilidade> habilidades;
  final List<OpcaoRef> pilares;
  final List<OpcaoRef> identidades;
  final List<OpcaoRef> sonhos;
  final Map<String, int> resumo;
  const HabilidadesDados(this.habilidades, this.pilares, this.identidades, this.sonhos, this.resumo);

  factory HabilidadesDados.fromJson(Map<String, dynamic> j) {
    final o = _map(j['opcoes']);
    List<OpcaoRef> refs(String k) => [
      for (final e in (o[k] as List?) ?? const [])
        (
          id: _map(e)['_id'] as String,
          titulo: (_map(e)['titulo'] as String?) ?? '',
          icone: _map(e)['icone'] as String?,
        ),
    ];
    return HabilidadesDados(
      ((j['habilidades'] as List?) ?? const []).map((e) => Habilidade.fromJson(_map(e))).toList(),
      refs('pilares'),
      refs('identidades'),
      refs('sonhos'),
      _map(j['resumo']).map((k, v) => MapEntry(k, _int(v))),
    );
  }
}

class HabilidadeDetalhe {
  final Habilidade habilidade;
  final List<SkillItem> itens;
  const HabilidadeDetalhe(this.habilidade, this.itens);

  List<SkillItem> de(TipoSkillItem t) => itens.where((i) => i.tipo == t).toList();

  factory HabilidadeDetalhe.fromJson(Map<String, dynamic> j) => HabilidadeDetalhe(
    Habilidade.fromJson(_map(j['habilidade'])),
    ((j['itens'] as List?) ?? const []).map((e) => SkillItem.fromJson(_map(e))).whereType<SkillItem>().toList(),
  );
}

class Tarefa {
  final String id;
  final String titulo;
  final bool vital;

  /// Batalha diária: volta todo dia; cada dia vencido é um check-in.
  final bool diaria;
  final DateTime? dataPrevista;
  final DateTime? feitaEm;
  final int minutos;
  final String? visionId;
  final String? identityId;
  final String? pillarId;

  /// Vencida hoje (diária: check-in de hoje · única: feita hoje).
  final bool feitaHoje;

  /// Dias seguidos vencidos (só diárias).
  final int sequencia;

  /// Dias vencidos nos últimos 7 (só diárias).
  final int diasSemana;

  /// XP que a tarefa rende se vencida hoje (base + alinhamento + sequência).
  final int xpPrevisto;

  // Só na tela Hoje.
  final String? visaoTitulo;
  final bool atrasada;

  // ── Hábito (diaria = true) ──
  final bool ativo;

  /// Dias fixos (0 = segunda … 6 = domingo). Vazio = sem dias fixos.
  final Set<int> diasFixos;
  final BlocoTempo? bloco;
  final String? horario;
  final int? frequenciaSemanal;

  /// Tempo da versão mini (min). [minutos] é o tempo ideal.
  final int? versaoMini;
  final String unidadeHabito;
  final double? qtdIdeal;
  final double? qtdMini;
  final double qtdHoje;
  final bool miniHoje;
  final HabitoStats? habito;

  // Só na lista de hábitos.
  final String? pilarTitulo;
  final String? pilarIcone;
  final List<String> pillarIds;
  final List<({String id, String titulo, String? icone})> pilaresInfo;
  final String? identidadeTitulo;
  final String? identidadeIcone;
  final String? livroId;
  final LivroHabitoInfo? livroInfo;

  /// Meta da qual é plano de ação (única) ou processo vital (hábito).
  final String? goalId;

  /// Batalha vital do projeto que esta tarefa executa.
  final String? batalhaId;
  final String? projectId;
  final bool top3;

  // Hábitos & Rotina: gatilho (estímulo), desejo, recompensa, motivação 1–5 e os 6 elementos da simplicidade.
  final String? gatilho;
  final String? desejo;
  final String? recompensa;
  final int? motivacao;
  final Map<String, int> simplicidade;

  /// Rotina de pré-performance executada antes.
  final String? ritualId;

  /// Habilidade valiosa que esta tarefa/hábito exercita.
  final String? skillId;

  /// Anti-hábito / Mau hábito a eliminar: monitora dias limpos e corrente semanal.
  final bool mauHabito;
  final String? comoEvitar;
  final String? gatilhoRecaida;
  final int? nivelConsciencia;
  final String? alertaRetomada;
  final String? cenarioIdeal;
  final String? cenarioReduzido;
  final String? cenarioMinimo;
  final String? respostaRapida;
  final String? substituicao;
  final String? consequencia;
  final String? revisaoFuncionou;
  final String? revisaoMelhorar;

  const Tarefa({
    required this.id,
    required this.titulo,
    required this.vital,
    required this.diaria,
    required this.dataPrevista,
    required this.feitaEm,
    required this.minutos,
    required this.visionId,
    required this.identityId,
    required this.pillarId,
    required this.feitaHoje,
    required this.sequencia,
    required this.diasSemana,
    required this.xpPrevisto,
    required this.visaoTitulo,
    required this.atrasada,
    this.ativo = true,
    this.diasFixos = const {},
    this.bloco,
    this.horario,
    this.frequenciaSemanal,
    this.versaoMini,
    this.unidadeHabito = 'min',
    this.qtdIdeal,
    this.qtdMini,
    this.qtdHoje = 0,
    this.miniHoje = false,
    this.habito,
    this.pilarTitulo,
    this.pilarIcone,
    this.pillarIds = const [],
    this.pilaresInfo = const [],
    this.identidadeTitulo,
    this.identidadeIcone,
    this.livroId,
    this.livroInfo,
    this.goalId,
    this.batalhaId,
    this.projectId,
    this.top3 = false,
    this.gatilho,
    this.desejo,
    this.recompensa,
    this.motivacao,
    this.simplicidade = const {},
    this.ritualId,
    this.skillId,
    this.mauHabito = false,
    this.comoEvitar,
    this.gatilhoRecaida,
    this.nivelConsciencia,
    this.alertaRetomada,
    this.cenarioIdeal,
    this.cenarioReduzido,
    this.cenarioMinimo,
    this.respostaRapida,
    this.substituicao,
    this.consequencia,
    this.revisaoFuncionou,
    this.revisaoMelhorar,
  });

  bool get feita => feitaEm != null;

  /// Estado do checkbox: diária = vencida hoje; única = concluída.
  bool get marcada => diaria ? feitaHoje : feita;

  factory Tarefa.fromJson(Map<String, dynamic> j) => Tarefa(
    id: j['_id'] as String,
    titulo: (j['titulo'] as String?) ?? '',
    vital: j['vital'] == true,
    diaria: j['diaria'] == true,
    dataPrevista: _date(j['dataPrevista']),
    feitaEm: _date(j['feitaEm']),
    minutos: _int(j['minutos']),
    visionId: j['visionId'] as String?,
    identityId: j['identityId'] as String?,
    pillarId: j['pillarId'] as String?,
    feitaHoje: j['feitaHoje'] == true,
    sequencia: _int(j['sequencia']),
    diasSemana: _int(j['diasSemana']),
    xpPrevisto: _int(j['xpPrevisto']),
    visaoTitulo: j['visaoTitulo'] as String?,
    atrasada: j['atrasada'] == true,
    ativo: j['ativo'] != false,
    diasFixos: {
      for (final d in ((j['diasFixos'] as String?) ?? '').split(','))
        if (int.tryParse(d) != null) int.parse(d),
    },
    bloco: BlocoTempo.fromApi(j['bloco'] as String?),
    horario: j['horario'] as String?,
    frequenciaSemanal: j['frequenciaSemanal'] == null ? null : _int(j['frequenciaSemanal']),
    versaoMini: j['versaoMini'] == null ? null : _int(j['versaoMini']),
    unidadeHabito: (j['unidadeHabito'] as String?)?.trim().isNotEmpty == true
        ? (j['unidadeHabito'] as String).trim()
        : 'min',
    qtdIdeal: j['qtdIdeal'] == null ? null : _double(j['qtdIdeal']),
    qtdMini: j['qtdMini'] == null ? null : _double(j['qtdMini']),
    qtdHoje: j['qtdHoje'] == null ? 0 : _double(j['qtdHoje']),
    miniHoje: j['miniHoje'] == true,
    habito: j['habito'] is Map ? HabitoStats.fromJson(_map(j['habito'])) : null,
    pilarTitulo: j['pilarTitulo'] as String?,
    pilarIcone: j['pilarIcone'] as String?,
    pillarIds: [
      for (final x in ((j['pillarIds'] as List?) ?? const []))
        if (x.toString().trim().isNotEmpty) x.toString().trim(),
    ],
    pilaresInfo: [
      for (final p in ((j['pilaresInfo'] as List?) ?? const []))
        if (p is Map)
          (
            id: '${p['_id'] ?? p['id'] ?? ''}',
            titulo: '${p['titulo'] ?? ''}',
            icone: p['icone'] as String?,
          ),
    ],
    identidadeTitulo: j['identidadeTitulo'] as String?,
    identidadeIcone: j['identidadeIcone'] as String?,
    livroId: j['livroId'] as String?,
    livroInfo: j['livroInfo'] is Map ? LivroHabitoInfo.fromJson(_map(j['livroInfo'])) : null,
    goalId: j['goalId'] as String?,
    batalhaId: j['batalhaId'] as String?,
    projectId: j['projectId'] as String?,
    top3: j['top3'] == true,
    gatilho: j['gatilho'] as String?,
    desejo: j['desejo'] as String?,
    recompensa: j['recompensa'] as String?,
    motivacao: j['motivacao'] == null ? null : _int(j['motivacao']),
    simplicidade: {
      for (final e in ((j['simplicidade'] as Map?) ?? const {}).entries)
        if (e.value is num) e.key.toString(): (e.value as num).toInt(),
    },
    ritualId: j['ritualId'] as String?,
    skillId: j['skillId'] as String?,
    mauHabito: j['mauHabito'] == true,
    comoEvitar: j['comoEvitar'] as String?,
    gatilhoRecaida: j['gatilhoRecaida'] as String?,
    nivelConsciencia: (j['nivelConsciencia'] as num?)?.toInt(),
    alertaRetomada: j['alertaRetomada'] as String?,
    cenarioIdeal: j['cenarioIdeal'] as String?,
    cenarioReduzido: j['cenarioReduzido'] as String?,
    cenarioMinimo: j['cenarioMinimo'] as String?,
    respostaRapida: j['respostaRapida'] as String?,
    substituicao: j['substituicao'] as String?,
    consequencia: j['consequencia'] as String?,
    revisaoFuncionou: j['revisaoFuncionou'] as String?,
    revisaoMelhorar: j['revisaoMelhorar'] as String?,
  );

  /// "Seg · Qua · Sex", "3×/semana" ou "Todos os dias".
  String get agendaLabel {
    if (diasFixos.isNotEmpty) {
      if (diasFixos.length == 7) return 'Todos os dias';
      final ordenados = diasFixos.toList()..sort();
      return ordenados.map((d) => kDiasSemanaCurto[d]).join(' · ');
    }
    if (frequenciaSemanal != null && frequenciaSemanal! < 7) return '$frequenciaSemanal×/semana';
    return 'Todos os dias';
  }

  bool get habitoPorTempo => unidadeHabito == 'min';

  double get valorIdealHabito => qtdIdeal ?? minutos.toDouble();

  double? get valorMiniHabito => qtdMini ?? versaoMini?.toDouble();

  static String fmtQtdHabito(double v, String un) {
    final s = v == v.roundToDouble() ? '${v.toInt()}' : v.toStringAsFixed(1).replaceAll('.', ',');
    return un == 'min' ? '${v.toInt()}min' : '$s $un';
  }
}

// ── Tela Hoje ─────────────────────────────────────────────────────────────────

class HojeIdentidade {
  final String id;
  final String titulo;
  final String? icone;
  final int nivel;
  final String statusAvatar;
  final int coerencia;
  final String coerenciaNivel;
  final String? alerta;
  final List<Tarefa> tarefas;

  const HojeIdentidade({
    required this.id,
    required this.titulo,
    required this.icone,
    required this.nivel,
    required this.statusAvatar,
    required this.coerencia,
    required this.coerenciaNivel,
    required this.alerta,
    required this.tarefas,
  });

  factory HojeIdentidade.fromJson(Map<String, dynamic> j) {
    final c = _map(j['coerencia']);
    return HojeIdentidade(
      id: j['_id'] as String,
      titulo: (j['titulo'] as String?) ?? '',
      icone: j['icone'] as String?,
      nivel: _int(j['nivel']),
      statusAvatar: (j['statusAvatar'] as String?) ?? '',
      coerencia: _int(c['indice']),
      coerenciaNivel: (c['nivel'] as String?) ?? '',
      alerta: c['alerta'] as String?,
      tarefas: ((j['tarefas'] as List?) ?? const []).map((e) => Tarefa.fromJson(_map(e))).toList(),
    );
  }
}

class HojeDados {
  final DateTime hoje;
  final ({String texto, String identidade})? frase;
  final int totalHoje;
  final int feitasHoje;
  final int vitaisSemana;
  final int metaSemanal;
  final List<HojeIdentidade> identidades;
  final List<Tarefa> semId;
  final List<({String id, String titulo, String? icone})> revisoesPendentes;

  const HojeDados({
    required this.hoje,
    required this.frase,
    required this.totalHoje,
    required this.feitasHoje,
    required this.vitaisSemana,
    required this.metaSemanal,
    required this.identidades,
    required this.semId,
    required this.revisoesPendentes,
  });

  factory HojeDados.fromJson(Map<String, dynamic> j) {
    final r = _map(j['resumo']);
    final f = j['frase'] is Map ? _map(j['frase']) : null;
    return HojeDados(
      hoje: _date(j['hoje']) ?? DateTime.now(),
      frase: f == null ? null : (texto: (f['texto'] as String?) ?? '', identidade: (f['identidade'] as String?) ?? ''),
      totalHoje: _int(r['totalHoje']),
      feitasHoje: _int(r['feitasHoje']),
      vitaisSemana: _int(r['vitaisSemana']),
      metaSemanal: _int(r['metaSemanal']),
      identidades: ((j['identidades'] as List?) ?? const []).map((e) => HojeIdentidade.fromJson(_map(e))).toList(),
      semId: ((j['semId'] as List?) ?? const []).map((e) => Tarefa.fromJson(_map(e))).toList(),
      revisoesPendentes: [
        for (final e in (j['revisoesPendentes'] as List?) ?? const [])
          (
            id: _map(e)['_id'] as String,
            titulo: (_map(e)['titulo'] as String?) ?? '',
            icone: _map(e)['icone'] as String?,
          ),
      ],
    );
  }
}

/// Seções de texto/imagem da página do ID Pessoal.
enum SecaoId {
  traco('traco', 'Traços de Caráter', 'Quais características definem a pessoa que você quer ser?', 'Novo traço'),
  motivacao('motivacao', 'Motivações de Vida', 'O que te move a levantar todos os dias?', 'Nova motivação'),
  filosofiaVida('filosofia_vida', 'Filosofias de Vida', 'No que você acredita sobre a vida?', 'Nova filosofia'),
  principio('principio', 'Princípios adicionais', 'Regras que você não negocia.', 'Novo princípio'),
  rotina(
    'rotina',
    'Rotina de Performance',
    'Coloque aqui todas as coisas que motivam a tua mente a agir, a executar o que precisa ser feito para atingir sua visão/sonho.',
    'Novo item da rotina',
  ),
  filosofiaPerformance(
    'filosofia_performance',
    'Filosofias de Performance',
    'Coloque aqui todos os princípios ou frases que te inspiram/te motivam a ser a pessoa que você quer ser.',
    'Nova frase',
  ),
  dor('dor', 'Dor', 'O que dói continuar sendo como você é hoje? Use isso como combustível.', 'Nova dor'),
  momento(
    'momento',
    'Momentos Inesquecíveis',
    'Imagens dos momentos que marcam essa identidade.',
    'Adicionar uma imagem',
  ),
  // 5 Pilares da ID Pessoal Poderosa
  reconhecimento(
    'reconhecimento',
    'Como quero ser percebido',
    'Quero que as pessoas me vejam como…',
    'Novo desejo de reconhecimento',
  ),
  crencaForte(
    'crenca_forte',
    'Crenças fortalecedoras',
    'No que você acredita que te impulsiona?',
    'Nova crença fortalecedora',
  ),
  crencaLimitante(
    'crenca_limitante',
    'Crenças limitantes',
    'O que te segura — e qual a nova crença que a substitui?',
    'Nova crença limitante',
  ),
  modeloMental(
    'modelo_mental',
    'Modelos mentais',
    'Modelos que guiam suas decisões (ex.: kaizen, pensar em 10x).',
    'Novo modelo mental',
  );

  final String api;
  final String titulo;
  final String descricao;
  final String placeholder;
  const SecaoId(this.api, this.titulo, this.descricao, this.placeholder);

  static SecaoId? fromApi(String? v) {
    for (final s in SecaoId.values) {
      if (s.api == v) return s;
    }
    return null;
  }
}

class ItemId {
  final String id;
  final SecaoId secao;
  final String? texto;
  final String? url;
  const ItemId(this.id, this.secao, this.texto, this.url);

  static ItemId? fromJson(Map<String, dynamic> j) {
    final secao = SecaoId.fromApi(j['secao'] as String?);
    if (secao == null) return null;
    return ItemId(j['_id'] as String, secao, j['texto'] as String?, j['url'] as String?);
  }
}

/// Visão resumida (para conectar ao ID).
class VisaoLink {
  final String id;
  final String titulo;
  final TipoVisao tipo;
  final String? icone;
  final String? capaUrl;
  final String? identityId;
  final bool conquistada;
  const VisaoLink(this.id, this.titulo, this.tipo, this.icone, this.capaUrl, this.identityId, this.conquistada);

  factory VisaoLink.fromJson(Map<String, dynamic> j) => VisaoLink(
    j['_id'] as String,
    (j['titulo'] as String?) ?? '',
    TipoVisao.fromApi(j['tipo'] as String?),
    j['icone'] as String?,
    j['capaUrl'] as String?,
    j['identityId'] as String?,
    j['dataConquista'] != null,
  );
}

class IdentidadeDetalhe {
  final Identidade identidade;
  final StatsIdentidade stats;
  final List<Meta> metas;
  final List<Conquista> conquistas;
  final List<Habilidade> habilidades;
  final List<Tarefa> tarefas;
  final List<ItemId> itens;
  final List<VisaoLink> todasVisoes;
  final Coerencia coerencia;
  final List<RevisaoSemanal> revisoes;

  /// Semana que a revisão de agora cobre (segunda/terça → semana anterior).
  final DateTime semanaRevisao;

  const IdentidadeDetalhe({
    required this.identidade,
    required this.stats,
    required this.metas,
    required this.conquistas,
    required this.habilidades,
    required this.tarefas,
    required this.itens,
    required this.todasVisoes,
    required this.coerencia,
    required this.revisoes,
    required this.semanaRevisao,
  });

  List<ItemId> da(SecaoId s) => itens.where((i) => i.secao == s).toList();

  /// Revisão da semana atual já feita?
  RevisaoSemanal? get revisaoAtual {
    for (final r in revisoes) {
      if (r.semana == semanaRevisao) return r;
    }
    return null;
  }

  List<VisaoLink> get visoesConectadas => todasVisoes.where((v) => v.identityId == identidade.id).toList();

  factory IdentidadeDetalhe.fromJson(Map<String, dynamic> j) {
    List<T> list<T>(String key, T Function(Map<String, dynamic>) f) =>
        ((j[key] as List?) ?? const []).map((e) => f(_map(e))).toList();
    return IdentidadeDetalhe(
      identidade: Identidade.fromJson(_map(j['identidade'])),
      stats: StatsIdentidade.fromJson(_map(j['stats'])),
      metas: list('metas', Meta.fromJson),
      conquistas: list('conquistas', Conquista.fromJson),
      habilidades: list('habilidades', Habilidade.fromJson),
      tarefas: list('tarefas', Tarefa.fromJson),
      itens: list('itens', ItemId.fromJson).whereType<ItemId>().toList(),
      todasVisoes: list('visoes', VisaoLink.fromJson),
      coerencia: Coerencia.fromJson(_map(j['coerencia'])),
      revisoes: list('revisoes', RevisaoSemanal.fromJson),
      semanaRevisao: _date(j['semanaRevisao']) ?? DateTime.now(),
    );
  }
}

/// Execução de uma visão: registros compartilhados com o ID Pessoal (mesmas tabelas)
/// e o ID ao qual a visão está conectada, se houver.
class VisaoExecucao {
  final ({String id, String titulo, String? icone})? identidade;
  final List<Meta> metas;
  final List<Conquista> conquistas;
  final List<Habilidade> habilidades;
  final List<Tarefa> tarefas;

  const VisaoExecucao({
    required this.identidade,
    required this.metas,
    required this.conquistas,
    required this.habilidades,
    required this.tarefas,
  });

  factory VisaoExecucao.fromJson(Map<String, dynamic> j) {
    List<T> list<T>(String key, T Function(Map<String, dynamic>) f) =>
        ((j[key] as List?) ?? const []).map((e) => f(_map(e))).toList();
    final idt = j['identidade'] is Map ? _map(j['identidade']) : null;
    return VisaoExecucao(
      identidade: idt == null
          ? null
          : (id: idt['_id'] as String, titulo: (idt['titulo'] as String?) ?? '', icone: idt['icone'] as String?),
      metas: list('metas', Meta.fromJson),
      conquistas: list('conquistas', Conquista.fromJson),
      habilidades: list('habilidades', Habilidade.fromJson),
      tarefas: list('tarefas', Tarefa.fromJson),
    );
  }
}

// ── Revisão semanal ───────────────────────────────────────────────────────────

class ResumoSemana {
  final int vitaisVencidas;
  final int tarefasVencidas;
  final int diasComBatalha;
  final int minutos;
  final int metasAtingidas;
  final int conquistas;
  final int marcos;
  final int? coerencia; // só no snapshot salvo
  final int? xpTotal;

  const ResumoSemana({
    required this.vitaisVencidas,
    required this.tarefasVencidas,
    required this.diasComBatalha,
    required this.minutos,
    required this.metasAtingidas,
    required this.conquistas,
    required this.marcos,
    this.coerencia,
    this.xpTotal,
  });

  factory ResumoSemana.fromJson(Map<String, dynamic> j) => ResumoSemana(
    vitaisVencidas: _int(j['vitaisVencidas']),
    tarefasVencidas: _int(j['tarefasVencidas']),
    diasComBatalha: _int(j['diasComBatalha']),
    minutos: _int(j['minutos']),
    metasAtingidas: _int(j['metasAtingidas']),
    conquistas: _int(j['conquistas']),
    marcos: _int(j['marcos']),
    coerencia: _intOrNull(j['coerencia']),
    xpTotal: _intOrNull(j['xpTotal']),
  );
}

class RevisaoSemanal {
  final String id;
  final DateTime semana;
  final String? vitoria;
  final String? desalinhamento;
  final String? foco;
  final int? nota;
  final bool focoVirouBatalha;
  final ResumoSemana? snapshot;

  /// Passo "Equilíbrio da vida": pilar foco da semana e o ajuste escolhido.
  final String? ajuste;
  final String? pillarFocoId;

  /// Os 3 inimigos do Triforce (1 = baixo … 5 = alto).
  final int? ansiedade;
  final int? estresse;
  final int? procrastinacao;

  const RevisaoSemanal({
    required this.id,
    required this.semana,
    required this.vitoria,
    required this.desalinhamento,
    required this.foco,
    required this.nota,
    required this.focoVirouBatalha,
    required this.snapshot,
    this.ajuste,
    this.pillarFocoId,
    this.ansiedade,
    this.estresse,
    this.procrastinacao,
  });

  factory RevisaoSemanal.fromJson(Map<String, dynamic> j) => RevisaoSemanal(
    id: j['_id'] as String,
    semana: _date(j['semana']) ?? DateTime.now(),
    vitoria: j['vitoria'] as String?,
    desalinhamento: j['desalinhamento'] as String?,
    foco: j['foco'] as String?,
    nota: _intOrNull(j['nota']),
    focoVirouBatalha: j['focoTaskId'] != null,
    snapshot: j['snapshot'] is Map ? ResumoSemana.fromJson(_map(j['snapshot'])) : null,
    ajuste: j['ajuste'] as String?,
    pillarFocoId: j['pillarFocoId'] as String?,
    ansiedade: _intOrNull(j['ansiedade']),
    estresse: _intOrNull(j['estresse']),
    procrastinacao: _intOrNull(j['procrastinacao']),
  );
}

/// Tudo que a tela de revisão precisa: números da semana, coerência atual e revisão salva.
class RevisaoContexto {
  final ({String id, String titulo, String? icone}) identidade;
  final DateTime semana;
  final DateTime inicio;
  final DateTime fim;
  final ResumoSemana resumo;
  final Coerencia coerencia;
  final List<String> focoSugerido;
  final String? focoAnterior;
  final RevisaoSemanal? revisao;

  const RevisaoContexto({
    required this.identidade,
    required this.semana,
    required this.inicio,
    required this.fim,
    required this.resumo,
    required this.coerencia,
    required this.focoSugerido,
    required this.focoAnterior,
    required this.revisao,
  });

  factory RevisaoContexto.fromJson(Map<String, dynamic> j) {
    final idt = _map(j['identidade']);
    return RevisaoContexto(
      identidade: (id: idt['_id'] as String, titulo: (idt['titulo'] as String?) ?? '', icone: idt['icone'] as String?),
      semana: _date(j['semana']) ?? DateTime.now(),
      inicio: _date(j['inicio']) ?? DateTime.now(),
      fim: _date(j['fim']) ?? DateTime.now(),
      resumo: ResumoSemana.fromJson(_map(j['resumo'])),
      coerencia: Coerencia.fromJson(_map(j['coerencia'])),
      focoSugerido: ((j['focoSugerido'] as List?) ?? const []).cast<String>(),
      focoAnterior: j['focoAnterior'] as String?,
      revisao: j['revisao'] is Map ? RevisaoSemanal.fromJson(_map(j['revisao'])) : null,
    );
  }
}

// ── Hábitos e Rotina ──────────────────────────────────────────────────────────

const kDiasSemanaCurto = ['Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb', 'Dom'];
const kDiasSemanaLetra = ['S', 'T', 'Q', 'Q', 'S', 'S', 'D'];

enum BlocoTempo {
  manha('manha', 'Manhã', '🌅'),
  tarde('tarde', 'Tarde', '☀️'),
  noite('noite', 'Noite', '🌙'),
  qualquer('qualquer', 'Qualquer horário', '🕐');

  final String api;
  final String label;
  final String emoji;
  const BlocoTempo(this.api, this.label, this.emoji);

  static BlocoTempo? fromApi(String? v) {
    for (final b in BlocoTempo.values) {
      if (b.api == v) return b;
    }
    return null;
  }
}

/// Indicadores de um hábito calculados no backend a partir dos check-ins.
class HabitoStats {
  final DateTime? ultimaVez;
  final DateTime? proxima;
  final bool programadoHoje;
  final int praticaMin;
  final int? mediaMin;
  final int execucoesTotal;
  final int minis;
  final int feitosSemana;
  final int esperadosSemana;
  final int feitosNaSemanaAtual;
  final int? qualidadePct;
  final String statusTempo;

  const HabitoStats({
    required this.ultimaVez,
    required this.proxima,
    required this.programadoHoje,
    required this.praticaMin,
    required this.mediaMin,
    required this.execucoesTotal,
    required this.minis,
    required this.feitosSemana,
    required this.esperadosSemana,
    required this.feitosNaSemanaAtual,
    required this.qualidadePct,
    required this.statusTempo,
  });

  factory HabitoStats.fromJson(Map<String, dynamic> j) => HabitoStats(
    ultimaVez: _date(j['ultimaVez']),
    proxima: _date(j['proxima']),
    programadoHoje: j['programadoHoje'] == true,
    praticaMin: _int(j['praticaMin']),
    mediaMin: _intOrNull(j['mediaMin']),
    execucoesTotal: _int(j['execucoesTotal']),
    minis: _int(j['minis']),
    feitosSemana: _int(j['feitosSemana']),
    esperadosSemana: _int(j['esperadosSemana']),
    feitosNaSemanaAtual: _int(j['feitosNaSemanaAtual']),
    qualidadePct: _intOrNull(j['qualidadePct']),
    statusTempo: (j['statusTempo'] as String?) ?? '',
  );
}

class HabitosResumo {
  final int total;
  final int ativos;
  final int tempoTotalMin;
  final int? tempoMedioMin;
  final int? qualidadePct;
  final int programadosHoje;
  final int feitosHoje;
  final int idealHojeMin;

  const HabitosResumo({
    required this.total,
    required this.ativos,
    required this.tempoTotalMin,
    required this.tempoMedioMin,
    required this.qualidadePct,
    required this.programadosHoje,
    required this.feitosHoje,
    required this.idealHojeMin,
  });

  factory HabitosResumo.fromJson(Map<String, dynamic> j) => HabitosResumo(
    total: _int(j['total']),
    ativos: _int(j['ativos']),
    tempoTotalMin: _int(j['tempoTotalMin']),
    tempoMedioMin: _intOrNull(j['tempoMedioMin']),
    qualidadePct: _intOrNull(j['qualidadePct']),
    programadosHoje: _int(j['programadosHoje']),
    feitosHoje: _int(j['feitosHoje']),
    idealHojeMin: _int(j['idealHojeMin']),
  );
}

typedef OpcaoRef = ({String id, String titulo, String? icone});

class LivroHabitoInfo {
  final String id;
  final String titulo;
  final String? autor;
  final String status;
  final int paginasLidas;
  final int? totalPaginas;
  final String? capaUrl;
  final String? conta;
  final String? camadaAprendizado;
  final int progresso;

  const LivroHabitoInfo({
    required this.id,
    required this.titulo,
    this.autor,
    this.status = 'quero_ler',
    this.paginasLidas = 0,
    this.totalPaginas,
    this.capaUrl,
    this.conta,
    this.camadaAprendizado,
    this.progresso = 0,
  });

  factory LivroHabitoInfo.fromJson(Map<String, dynamic> j) => LivroHabitoInfo(
    id: '${j['_id'] ?? j['id'] ?? ''}',
    titulo: (j['titulo'] as String?) ?? '',
    autor: j['autor'] as String?,
    status: (j['status'] as String?) ?? 'quero_ler',
    paginasLidas: _int(j['paginasLidas']),
    totalPaginas: _intOrNull(j['totalPaginas']),
    capaUrl: j['capaUrl'] as String?,
    conta: j['conta'] as String?,
    camadaAprendizado: j['camadaAprendizado'] as String?,
    progresso: _int(j['progresso']),
  );
}

class HabitosDados {
  final List<Tarefa> habitos;
  final HabitosResumo resumo;
  final List<OpcaoRef> pilares;
  final List<OpcaoRef> identidades;
  final CargaRotina carga;
  final List<LivroHabitoInfo> livros;
  final String widgetOwner;
  final String widgetKey;
  const HabitosDados(
    this.habitos,
    this.resumo,
    this.pilares,
    this.identidades,
    this.carga, [
    this.livros = const [],
    this.widgetOwner = '',
    this.widgetKey = '',
  ]);

  factory HabitosDados.fromJson(Map<String, dynamic> j) {
    List<OpcaoRef> refs(String k) => [
      for (final e in (j[k] as List?) ?? const [])
        (
          id: _map(e)['_id'] as String,
          titulo: (_map(e)['titulo'] as String?) ?? '',
          icone: _map(e)['icone'] as String?,
        ),
    ];
    return HabitosDados(
      ((j['habitos'] as List?) ?? const []).map((e) => Tarefa.fromJson(_map(e))).toList(),
      HabitosResumo.fromJson(_map(j['resumo'])),
      refs('pilares'),
      refs('identidades'),
      CargaRotina.fromJson(_map(j['carga'])),
      ((j['livros'] as List?) ?? const []).map((e) => LivroHabitoInfo.fromJson(_map(e))).toList(),
      (j['widgetOwner'] as String?) ?? '',
      (j['widgetKey'] as String?) ?? '',
    );
  }
}

/// "2h30", "45min", "0".
String duracaoMin(int minutos) {
  if (minutos <= 0) return '0';
  final h = minutos ~/ 60;
  final m = minutos % 60;
  if (h == 0) return '${m}min';
  return m == 0 ? '${h}h' : '${h}h${m.toString().padLeft(2, '0')}';
}

/// Carga planejada da rotina (tempo ideal dos hábitos) x capacidade por bloco de tempo.
class CargaDia {
  final int dow;
  final int total;
  final int totalMini;
  final Map<String, int> porBloco;
  const CargaDia(this.dow, this.total, this.totalMini, this.porBloco);

  factory CargaDia.fromJson(Map<String, dynamic> j) => CargaDia(
    _int(j['dow']),
    _int(j['total']),
    _int(j['totalMini']),
    _map(j['porBloco']).map((k, v) => MapEntry(k, _int(v))),
  );
}

class CargaRotina {
  final List<CargaDia> porDia;
  final int flexSemanalMin;
  final int totalSemanalMin;

  /// Minutos disponíveis por bloco ({manha, tarde, noite}); null = não definido.
  final Map<String, int>? capacidade;
  final int? capacidadeDiaMin;
  final int? usoPct;
  final List<AlertaCoerencia> alertas;

  const CargaRotina({
    required this.porDia,
    required this.flexSemanalMin,
    required this.totalSemanalMin,
    required this.capacidade,
    required this.capacidadeDiaMin,
    required this.usoPct,
    required this.alertas,
  });

  factory CargaRotina.fromJson(Map<String, dynamic> j) => CargaRotina(
    porDia: ((j['porDia'] as List?) ?? const []).map((e) => CargaDia.fromJson(_map(e))).toList(),
    flexSemanalMin: _int(j['flexSemanalMin']),
    totalSemanalMin: _int(j['totalSemanalMin']),
    capacidade: j['capacidade'] is Map ? _map(j['capacidade']).map((k, v) => MapEntry(k, _int(v))) : null,
    capacidadeDiaMin: _intOrNull(j['capacidadeDiaMin']),
    usoPct: _intOrNull(j['usoPct']),
    alertas: ((j['alertas'] as List?) ?? const []).map((e) => AlertaCoerencia.fromJson(_map(e))).toList(),
  );
}
