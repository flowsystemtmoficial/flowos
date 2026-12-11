// Planner de Ação / Projetos ⚡ — OKRs · 12 Semanas · SCRUM · PDCA · Gemba Kaizen · Kanban.

List<Map<String, dynamic>> _maps(dynamic v) =>
    ((v as List?) ?? const []).map((e) => Map<String, dynamic>.from(e as Map)).toList();

Map<String, dynamic> _map(dynamic v) => Map<String, dynamic>.from((v as Map?) ?? const {});

int _int(dynamic v) => (v as num?)?.toInt() ?? 0;
int? _intN(dynamic v) => (v as num?)?.toInt();
double? _dbl(dynamic v) => (v as num?)?.toDouble();

const kPontos = [1, 2, 3, 5, 8, 13];

const kColunas = <(String, String, int)>[
  ('a_fazer', '📋 A fazer', 0xFF64748B),
  ('em_andamento', '🔥 Fazendo', 0xFFF59E0B),
  ('aguardando', '⏳ Aguardando', 0xFF38BDF8),
  ('feito', '✅ Feito', 0xFF10B981),
];

const kFasesPdca = <(String, String, String, int)>[
  ('plan', 'Plan', 'Planejar: problema, hipótese e o que testar.', 0xFF38BDF8),
  ('do', 'Do', 'Executar em pequena escala.', 0xFFF59E0B),
  ('check', 'Check', 'Verificar: o resultado bateu com a hipótese?', 0xFFA855F7),
  ('act', 'Act', 'Agir: padronizar o que funcionou ou girar de novo.', 0xFF10B981),
  ('feito', 'Concluído', '', 0xFF64748B),
];

const kDesperdicios = <(String, String)>[
  ('espera', '⏳ Espera'),
  ('retrabalho', '🔁 Retrabalho / defeitos'),
  ('excesso', '📦 Fazer a mais'),
  ('movimento', '🏃 Movimento / troca de contexto'),
  ('transporte', '🚚 Transporte / repasses'),
  ('estoque', '🗃 Estoque / tarefas paradas'),
  ('processamento', '⚙️ Processo desnecessário'),
  ('talento', '🧠 Talento mal aproveitado'),
];

const kStatusKaizen = <(String, String)>[
  ('ideia', '💡 Ideia'),
  ('testando', '🧪 Testando'),
  ('implementado', '✅ Implementado'),
  ('padronizado', '📐 Padronizado'),
];

const kNiveisAgil = {
  'iniciante': ('🌱', 'Iniciante', 0xFF64748B),
  'praticante': ('🛠', 'Praticante', 0xFF38BDF8),
  'proficiente': ('🚀', 'Proficiente', 0xFFF59E0B),
  'mestre': ('🥋', 'Mestre', 0xFF10B981),
};

String rotuloPlanner(List<(String, String)> lista, String? api) {
  for (final (a, l) in lista) {
    if (a == api) return l;
  }
  return api ?? '';
}

class MetodoAgil {
  final String chave;
  final String titulo;
  final String emoji;
  final int score;
  final String nivel;
  final String detalhe;
  const MetodoAgil(this.chave, this.titulo, this.emoji, this.score, this.nivel, this.detalhe);

  factory MetodoAgil.fromJson(Map<String, dynamic> j) => MetodoAgil(
    (j['chave'] as String?) ?? '',
    (j['titulo'] as String?) ?? '',
    (j['emoji'] as String?) ?? '•',
    _int(j['score']),
    (j['nivel'] as String?) ?? 'iniciante',
    (j['detalhe'] as String?) ?? '',
  );
}

class SemanaThroughput {
  final String inicio;
  final int tarefas;
  final int pontos;
  const SemanaThroughput(this.inicio, this.tarefas, this.pontos);

  factory SemanaThroughput.fromJson(Map<String, dynamic> j) =>
      SemanaThroughput((j['inicio'] as String?) ?? '', _int(j['tarefas']), _int(j['pontos']));
}

class Velocidade {
  final List<SemanaThroughput> throughput;
  final int pontosSemana;
  final int tarefasSemana;
  final int ganhoProdutividade;
  final double? leadTime;
  final int wip;
  final int wipLimite;
  final int? execucaoSemana;
  final int? execucaoMedia;
  final int? velocidadeSprint;
  final int minutosGanhos;

  const Velocidade({
    required this.throughput,
    required this.pontosSemana,
    required this.tarefasSemana,
    required this.ganhoProdutividade,
    this.leadTime,
    required this.wip,
    required this.wipLimite,
    this.execucaoSemana,
    this.execucaoMedia,
    this.velocidadeSprint,
    required this.minutosGanhos,
  });

  factory Velocidade.fromJson(Map<String, dynamic> j) => Velocidade(
    throughput: _maps(j['throughput']).map(SemanaThroughput.fromJson).toList(),
    pontosSemana: _int(j['pontosSemana']),
    tarefasSemana: _int(j['tarefasSemana']),
    ganhoProdutividade: _int(j['ganhoProdutividade']),
    leadTime: _dbl(j['leadTime']),
    wip: _int(j['wip']),
    wipLimite: _int(j['wipLimite']),
    execucaoSemana: _intN(j['execucaoSemana']),
    execucaoMedia: _intN(j['execucaoMedia']),
    velocidadeSprint: _intN(j['velocidadeSprint']),
    minutosGanhos: _int(j['minutosGanhos']),
  );
}

class PlanoResumo {
  final String id;
  final String titulo;
  final String? icone;
  final String status;
  final bool foco;
  final String? objetivo;
  final String? prazo;
  final int? diasRestantes;
  final int? okr;
  final int krs;
  final double? confianca;
  final bool checkinPendente;
  final int semana;
  final int? execucaoSemana;
  final Map<String, int> kanban;
  final bool wipEstourado;
  final Map<String, dynamic>? sprint;
  final Map<String, dynamic>? pdca;
  final bool focoTrimestre;

  const PlanoResumo({
    required this.id,
    required this.titulo,
    this.icone,
    required this.status,
    required this.foco,
    this.objetivo,
    this.prazo,
    this.diasRestantes,
    this.okr,
    required this.krs,
    this.confianca,
    required this.checkinPendente,
    required this.semana,
    this.execucaoSemana,
    required this.kanban,
    required this.wipEstourado,
    this.sprint,
    this.pdca,
    this.focoTrimestre = false,
  });

  factory PlanoResumo.fromJson(Map<String, dynamic> j) => PlanoResumo(
    id: j['_id'] as String,
    titulo: (j['titulo'] as String?) ?? '',
    icone: j['icone'] as String?,
    status: (j['status'] as String?) ?? 'planejado',
    foco: j['foco'] == true,
    objetivo: j['objetivo'] as String?,
    prazo: j['prazo'] as String?,
    diasRestantes: _intN(j['diasRestantes']),
    okr: _intN(j['okr']),
    krs: _int(j['krs']),
    confianca: _dbl(j['confianca']),
    checkinPendente: j['checkinPendente'] == true,
    semana: _int(j['semana']),
    execucaoSemana: _intN(j['execucaoSemana']),
    kanban: {for (final e in _map(j['kanban']).entries) e.key: _int(e.value)},
    wipEstourado: j['wipEstourado'] == true,
    sprint: j['sprint'] is Map ? _map(j['sprint']) : null,
    pdca: j['pdca'] is Map ? _map(j['pdca']) : null,
    focoTrimestre: j['focoTrimestre'] == true,
  );

  int get totalTarefas => kanban.values.fold(0, (a, b) => a + b);
}

class PainelPlanner {
  final List<PlanoResumo> planos;
  final Velocidade velocidade;
  final List<MetodoAgil> metodos;
  final int maestriaAgil;
  final List<({String emoji, String texto, String? rota})> rituais;

  const PainelPlanner(this.planos, this.velocidade, this.metodos, this.maestriaAgil, this.rituais);

  factory PainelPlanner.fromJson(Map<String, dynamic> j) => PainelPlanner(
    _maps(j['planos']).map(PlanoResumo.fromJson).toList(),
    Velocidade.fromJson(_map(j['velocidade'])),
    _maps(j['metodos']).map(MetodoAgil.fromJson).toList(),
    _int(j['maestriaAgil']),
    [
      for (final r in _maps(j['rituais']))
        (emoji: (r['emoji'] as String?) ?? '•', texto: (r['texto'] as String?) ?? '', rota: r['rota'] as String?),
    ],
  );
}

// ── Detalhe do plano ──

class KeyResult {
  final String id;
  final String titulo;
  final double inicial;
  final double alvo;
  final double atual;
  final String? unidade;
  final int confianca;
  final int progresso;
  final List<Map<String, dynamic>> checkins;

  const KeyResult({
    required this.id,
    required this.titulo,
    required this.inicial,
    required this.alvo,
    required this.atual,
    this.unidade,
    required this.confianca,
    required this.progresso,
    this.checkins = const [],
  });

  factory KeyResult.fromJson(Map<String, dynamic> j) => KeyResult(
    id: j['_id'] as String,
    titulo: (j['titulo'] as String?) ?? '',
    inicial: _dbl(j['inicial']) ?? 0,
    alvo: _dbl(j['alvo']) ?? 0,
    atual: _dbl(j['atual']) ?? 0,
    unidade: j['unidade'] as String?,
    confianca: _int(j['confianca']),
    progresso: _int(j['progresso']),
    checkins: _maps(j['checkins']),
  );
}

class TarefaAgil {
  final String id;
  final String titulo;
  final String coluna;
  final int? pontos;
  final bool vital;
  final String? sprintId;
  final String? dataPrevista;
  final String? feitaEm;

  const TarefaAgil({
    required this.id,
    required this.titulo,
    required this.coluna,
    this.pontos,
    required this.vital,
    this.sprintId,
    this.dataPrevista,
    this.feitaEm,
  });

  factory TarefaAgil.fromJson(Map<String, dynamic> j) => TarefaAgil(
    id: j['_id'] as String,
    titulo: (j['titulo'] as String?) ?? '',
    coluna: (j['coluna'] as String?) ?? 'a_fazer',
    pontos: _intN(j['pontos']),
    vital: j['vital'] == true,
    sprintId: j['reuniaoId'] as String?,
    dataPrevista: j['dataPrevista'] as String?,
    feitaEm: j['feitaEm'] as String?,
  );
}

class Sprint {
  final String id;
  final String titulo;
  final String? data;
  final String? dataFim;
  final bool concluido;
  final String? metaSprint;
  final String? retroBom;
  final String? retroMelhorar;
  final String? retroAcao;
  final int tarefas;
  final int feitas;
  final int pontos;
  final int pontosFeitos;
  final int progresso;
  final bool ativa;
  final bool atrasada;

  const Sprint({
    required this.id,
    required this.titulo,
    this.data,
    this.dataFim,
    required this.concluido,
    this.metaSprint,
    this.retroBom,
    this.retroMelhorar,
    this.retroAcao,
    required this.tarefas,
    required this.feitas,
    required this.pontos,
    required this.pontosFeitos,
    required this.progresso,
    required this.ativa,
    required this.atrasada,
  });

  factory Sprint.fromJson(Map<String, dynamic> j) => Sprint(
    id: j['_id'] as String,
    titulo: (j['titulo'] as String?) ?? '',
    data: j['data'] as String?,
    dataFim: j['dataFim'] as String?,
    concluido: j['concluido'] == true,
    metaSprint: j['metaSprint'] as String?,
    retroBom: j['retroBom'] as String?,
    retroMelhorar: j['retroMelhorar'] as String?,
    retroAcao: j['retroAcao'] as String?,
    tarefas: _int(j['tarefas']),
    feitas: _int(j['feitas']),
    pontos: _int(j['pontos']),
    pontosFeitos: _int(j['pontosFeitos']),
    progresso: _int(j['progresso']),
    ativa: j['ativa'] == true,
    atrasada: j['atrasada'] == true,
  );
}

class CicloPdca {
  final String id;
  final int numero;
  final String titulo;
  final String fase;
  final String? problema;
  final String? hipotese;
  final String? plano;
  final String? execucao;
  final String? resultado;
  final String? aprendizado;
  final bool padronizado;

  const CicloPdca({
    required this.id,
    required this.numero,
    required this.titulo,
    required this.fase,
    this.problema,
    this.hipotese,
    this.plano,
    this.execucao,
    this.resultado,
    this.aprendizado,
    required this.padronizado,
  });

  factory CicloPdca.fromJson(Map<String, dynamic> j) => CicloPdca(
    id: j['_id'] as String,
    numero: _int(j['numero']),
    titulo: (j['titulo'] as String?) ?? '',
    fase: (j['fase'] as String?) ?? 'plan',
    problema: j['problema'] as String?,
    hipotese: j['hipotese'] as String?,
    plano: j['plano'] as String?,
    execucao: j['execucao'] as String?,
    resultado: j['resultado'] as String?,
    aprendizado: j['aprendizado'] as String?,
    padronizado: j['padronizado'] == true,
  );
}

class Kaizen {
  final String id;
  final String? projectId;
  final String? projeto;
  final String titulo;
  final String? gemba;
  final String? observacao;
  final String? desperdicio;
  final List<String> porques;
  final String? causaRaiz;
  final String? contramedida;
  final int? minutosGanhos;
  final String status;
  final String? data;

  const Kaizen({
    required this.id,
    this.projectId,
    this.projeto,
    required this.titulo,
    this.gemba,
    this.observacao,
    this.desperdicio,
    this.porques = const [],
    this.causaRaiz,
    this.contramedida,
    this.minutosGanhos,
    required this.status,
    this.data,
  });

  factory Kaizen.fromJson(Map<String, dynamic> j) => Kaizen(
    id: j['_id'] as String,
    projectId: j['projectId'] as String?,
    projeto: j['projeto'] as String?,
    titulo: (j['titulo'] as String?) ?? '',
    gemba: j['gemba'] as String?,
    observacao: j['observacao'] as String?,
    desperdicio: j['desperdicio'] as String?,
    porques: ((j['porques'] as List?) ?? const []).map((e) => e.toString()).toList(),
    causaRaiz: j['causaRaiz'] as String?,
    contramedida: j['contramedida'] as String?,
    minutosGanhos: _intN(j['minutosGanhos']),
    status: (j['status'] as String?) ?? 'ideia',
    data: j['data'] as String?,
  );
}

class SemanaPlano {
  final int semana;
  final bool futura;
  final int planejadas;
  final int feitas;
  final int? score;
  const SemanaPlano(this.semana, this.futura, this.planejadas, this.feitas, this.score);

  factory SemanaPlano.fromJson(Map<String, dynamic> j) =>
      SemanaPlano(_int(j['semana']), j['futura'] == true, _int(j['planejadas']), _int(j['feitas']), _intN(j['score']));
}

class PlanoAgil {
  final Map<String, dynamic> plano;
  final List<KeyResult> krs;
  final int? okr;
  final List<TarefaAgil> tarefas;
  final List<Sprint> sprints;
  final List<CicloPdca> pdcas;
  final List<Kaizen> kaizens;
  final List<SemanaPlano> semanas;
  final Map<String, dynamic> metricas;

  const PlanoAgil({
    required this.plano,
    required this.krs,
    this.okr,
    required this.tarefas,
    required this.sprints,
    required this.pdcas,
    required this.kaizens,
    required this.semanas,
    required this.metricas,
  });

  factory PlanoAgil.fromJson(Map<String, dynamic> j) => PlanoAgil(
    plano: _map(j['plano']),
    krs: _maps(j['krs']).map(KeyResult.fromJson).toList(),
    okr: _intN(j['okr']),
    tarefas: _maps(j['tarefas']).map(TarefaAgil.fromJson).toList(),
    sprints: _maps(j['sprints']).map(Sprint.fromJson).toList(),
    pdcas: _maps(j['pdcas']).map(CicloPdca.fromJson).toList(),
    kaizens: _maps(j['kaizens']).map(Kaizen.fromJson).toList(),
    semanas: _maps(j['semanas']).map(SemanaPlano.fromJson).toList(),
    metricas: _map(j['metricas']),
  );

  String get id => plano['_id'] as String;
  String get titulo => (plano['titulo'] as String?) ?? '';
  int get semana => _int(plano['semana']);
  int get wipLimite => _int(plano['wipLimite']) == 0 ? 3 : _int(plano['wipLimite']);
  Sprint? get sprintAtiva => sprints.where((s) => s.ativa).firstOrNull;
}

class KaizensPayload {
  final List<Kaizen> kaizens;
  final List<({String id, String titulo})> projetos;
  final Map<String, int> porDesperdicio;
  const KaizensPayload(this.kaizens, this.projetos, this.porDesperdicio);

  factory KaizensPayload.fromJson(Map<String, dynamic> j) => KaizensPayload(
    _maps(j['kaizens']).map(Kaizen.fromJson).toList(),
    [for (final p in _maps(j['projetos'])) (id: p['_id'] as String, titulo: (p['titulo'] as String?) ?? '')],
    {for (final e in _map(j['porDesperdicio']).entries) e.key: _int(e.value)},
  );
}
