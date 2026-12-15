/// Modelos das Tarefas Vitais (tarefas únicas completas) e dos cadastros de apoio
/// (canais, clientes, temas de conteúdo, consultorias). Indicadores vêm de
/// `alinhamento_tarefa_routes.js` / `statsTarefaUnica` no backend.
library;

import 'identidade.dart' show BlocoTempo, OpcaoRef;
import 'visao.dart' show PrioridadeSonho;

int _int(dynamic v) => v == null ? 0 : (v as num).toInt();
int? _intOrNull(dynamic v) => v == null ? null : (v as num).toInt();
double? _doubleOrNull(dynamic v) => v == null ? null : (v as num).toDouble();
Map<String, dynamic> _map(dynamic v) => Map<String, dynamic>.from((v as Map?) ?? const {});
DateTime? _date(dynamic v) => v is String && v.isNotEmpty ? DateTime.tryParse(v) : null;

enum TipoTarefa {
  tarefa('tarefa', 'Tarefa', '✅'),
  conteudo('conteudo', 'Conteúdo', '🎬'),
  reuniao('reuniao', 'Reunião', '🗓️'),
  sprint('sprint', 'Sprint', '🏃'),
  consultoria('consultoria', 'Consultoria', '🤝'),
  estudo('estudo', 'Estudo', '📚'),
  operacional('operacional', 'Operacional', '⚙️'),
  pessoal('pessoal', 'Pessoal', '🌱');

  final String api;
  final String label;
  final String emoji;
  const TipoTarefa(this.api, this.label, this.emoji);

  static TipoTarefa? fromApi(String? v) {
    for (final t in values) {
      if (t.api == v) return t;
    }
    return null;
  }
}

enum StatusTarefa {
  aFazer('a_fazer', 'A fazer', '⚪'),
  emAndamento('em_andamento', 'Em andamento', '🔵'),
  aguardando('aguardando', 'Aguardando', '🟡'),
  feito('feito', 'Feito', '✅'),
  cancelado('cancelado', 'Cancelado', '✖️');

  final String api;
  final String label;
  final String emoji;
  const StatusTarefa(this.api, this.label, this.emoji);

  bool get aberta => this != feito && this != cancelado;

  static StatusTarefa fromApi(String? v) => values.firstWhere((s) => s.api == v, orElse: () => StatusTarefa.aFazer);
}

enum Recorrencia {
  nenhuma('nenhuma', 'Não se repete', 'dia'),
  diaria('diaria', 'Diária', 'dia(s)'),
  semanal('semanal', 'Semanal', 'semana(s)'),
  quinzenal('quinzenal', 'Quinzenal', 'quinzena(s)'),
  mensal('mensal', 'Mensal', 'mês(es)'),
  trimestral('trimestral', 'Trimestral', 'trimestre(s)'),
  anual('anual', 'Anual', 'ano(s)');

  final String api;
  final String label;
  final String unidade;
  const Recorrencia(this.api, this.label, this.unidade);

  static Recorrencia fromApi(String? v) => values.firstWhere((r) => r.api == v, orElse: () => Recorrencia.nenhuma);
}

enum TipoConteudo {
  video('video', 'Vídeo longo', '🎥'),
  short('short', 'Short', '📱'),
  reels('reels', 'Reels', '🎞️'),
  post('post', 'Post', '🖼️'),
  carrossel('carrossel', 'Carrossel', '🗂️'),
  story('story', 'Story', '⭕'),
  live('live', 'Live', '🔴'),
  artigo('artigo', 'Artigo', '📝'),
  podcast('podcast', 'Podcast', '🎙️'),
  newsletter('newsletter', 'Newsletter', '✉️');

  final String api;
  final String label;
  final String emoji;
  const TipoConteudo(this.api, this.label, this.emoji);

  static TipoConteudo? fromApi(String? v) {
    for (final t in values) {
      if (t.api == v) return t;
    }
    return null;
  }
}

enum StatusConteudo {
  ideia('ideia', 'Ideia', '💡'),
  roteiro('roteiro', 'Roteiro', '✍️'),
  gravacao('gravacao', 'Gravação', '🎬'),
  edicao('edicao', 'Edição', '✂️'),
  agendado('agendado', 'Agendado', '📅'),
  publicado('publicado', 'Publicado', '🚀');

  final String api;
  final String label;
  final String emoji;
  const StatusConteudo(this.api, this.label, this.emoji);

  static StatusConteudo? fromApi(String? v) {
    for (final s in values) {
      if (s.api == v) return s;
    }
    return null;
  }
}

enum TipoCadastro {
  canal('canal', 'Canais', 'Canal', '📺'),
  cliente('cliente', 'Clientes', 'Cliente', '👥'),
  tema('tema', 'Temas de conteúdo', 'Tema', '🏷️'),
  consultoria('consultoria', 'Consultorias', 'Consultoria', '🤝');

  final String api;
  final String label;
  final String singular;
  final String emoji;
  const TipoCadastro(this.api, this.label, this.singular, this.emoji);

  static TipoCadastro? fromApi(String? v) {
    for (final t in values) {
      if (t.api == v) return t;
    }
    return null;
  }
}

enum Plataforma {
  youtube('youtube', 'YouTube', '▶️'),
  instagram('instagram', 'Instagram', '📸'),
  tiktok('tiktok', 'TikTok', '🎵'),
  linkedin('linkedin', 'LinkedIn', '💼'),
  outro('outro', 'Outro', '🌐');

  final String api;
  final String label;
  final String emoji;
  const Plataforma(this.api, this.label, this.emoji);

  static Plataforma? fromApi(String? v) {
    for (final p in values) {
      if (p.api == v) return p;
    }
    return null;
  }
}

/// Métrica de conteúdo (chave da API, rótulo e se é percentual).
typedef KpiDef = ({String chave, String label, bool pct});

const List<KpiDef> kKpisYoutube = [
  (chave: 'views', label: 'Visualizações', pct: false),
  (chave: 'inscritos', label: 'Inscritos ganhos', pct: false),
  (chave: 'horasExibicao', label: 'Horas de exibição', pct: false),
  (chave: 'ctr', label: 'CTR', pct: true),
  (chave: 'retencao', label: 'Retenção média', pct: true),
  (chave: 'likes', label: 'Likes', pct: false),
  (chave: 'comentarios', label: 'Comentários', pct: false),
  (chave: 'compartilhamentos', label: 'Compartilhamentos', pct: false),
];

const List<KpiDef> kKpisInstagram = [
  (chave: 'alcance', label: 'Alcance', pct: false),
  (chave: 'impressoes', label: 'Impressões', pct: false),
  (chave: 'views', label: 'Visualizações', pct: false),
  (chave: 'likes', label: 'Curtidas', pct: false),
  (chave: 'comentarios', label: 'Comentários', pct: false),
  (chave: 'compartilhamentos', label: 'Compartilhamentos', pct: false),
  (chave: 'salvamentos', label: 'Salvamentos', pct: false),
  (chave: 'seguidores', label: 'Seguidores ganhos', pct: false),
  (chave: 'cliquesLink', label: 'Cliques no link', pct: false),
];

/// KPIs exibidos conforme a plataforma do canal (sem canal: pelo tipo de conteúdo).
List<KpiDef> kpisPara(Plataforma? p, TipoConteudo? t) {
  if (p == Plataforma.youtube) return kKpisYoutube;
  if (p == Plataforma.instagram) return kKpisInstagram;
  if (p == null && (t == TipoConteudo.video || t == TipoConteudo.short || t == TipoConteudo.live)) return kKpisYoutube;
  return kKpisInstagram;
}

String fmtKpi(num v, {bool pct = false}) {
  if (pct) return '${v % 1 == 0 ? v.toInt() : v.toStringAsFixed(1)}%';
  if (v >= 1000000) return '${(v / 1000000).toStringAsFixed(1).replaceAll('.', ',')}M';
  if (v >= 10000) return '${(v / 1000).toStringAsFixed(1).replaceAll('.', ',')}mil';
  return v % 1 == 0 ? v.toInt().toString() : v.toStringAsFixed(1).replaceAll('.', ',');
}

/// "1:30" a partir de minutos.
String fmtHoraMin(int min) => '${min ~/ 60}:${(min % 60).toString().padLeft(2, '0')}';

/// "1h30" / "45min".
String fmtDuracao(int min) {
  final h = min ~/ 60;
  final m = min % 60;
  if (h == 0) return '${m}min';
  return m == 0 ? '${h}h' : '${h}h${m.toString().padLeft(2, '0')}';
}

class PerformanceConteudo {
  final double engajamento;
  final String nivel;
  const PerformanceConteudo(this.engajamento, this.nivel);

  static PerformanceConteudo? fromJson(dynamic v) {
    if (v is! Map) return null;
    final j = _map(v);
    return PerformanceConteudo(_doubleOrNull(j['engajamento']) ?? 0, (j['nivel'] as String?) ?? '');
  }
}

class TarefaVital {
  final String id;
  final String titulo;
  final bool vital;
  final bool top3;
  final bool evento;
  final TipoTarefa? tipo;
  final PrioridadeSonho? prioridade;
  final StatusTarefa status;
  final DateTime? dataInicio;
  final DateTime? dataFim;
  final DateTime? dataPrevista;
  final DateTime? feitaEm;
  final DateTime? criadaEm;
  final int minutos;
  final int? tempoEsperado;
  final BlocoTempo? bloco;
  final String? horario;
  final Recorrencia recorrencia;
  final int recorrenciaIntervalo;
  final DateTime? proximaRecorrencia;
  final String? responsavel;

  // Conexões
  final String? projectId;
  final String? projetoTitulo;
  final String? projetoIcone;
  final String? projetoTipo;
  final String? habitId;
  final String? habitoTitulo;
  final String? identityId;
  final String? identidadeTitulo;
  final String? identidadeIcone;
  final String? visionId;
  final String? visaoTitulo;
  final String? pillarId;
  final String? goalId;
  final String? materialId;
  final String? materialTitulo;
  final String? materialTipo;
  final String? reuniaoId;
  final String? reuniaoTitulo;
  final String? reuniaoTipo;
  final String? batalhaId;
  final String? batalhaTitulo;

  /// false = marcada como vital mas sem conexão (vale XP de tarefa comum).
  final bool vitalValida;

  // Anti-procrastinação e energia
  final String? primeiroPasso;
  final int adiamentos;
  final String? trava;
  final String? energia;

  /// Habilidade que destrava a tarefa (trava "não me sinto capaz").
  final String? skillId;

  /// Rotina de pré-performance (ritual) antes de executar.
  final String? ritualId;

  // Conteúdo
  final TipoConteudo? tipoConteudo;
  final StatusConteudo? statusConteudo;
  final String? notaRapida;

  /// Imagens anexadas: storageIds (para salvar) e URLs (para exibir), na mesma ordem.
  final List<String> imagens;
  final List<String> imagensUrls;
  final String? temaId;
  final String? temaNome;
  final String? canalId;
  final String? canalNome;
  final Plataforma? canalPlataforma;
  final String? clienteId;
  final String? clienteNome;
  final String? consultoriaId;
  final String? consultoriaNome;
  final String? linkConteudo;
  final Map<String, num> kpis;
  final PerformanceConteudo? performance;

  // Indicadores
  final DateTime? prazo;
  final int? diasRestantes;
  final String statusDeadline;
  final bool atrasada;
  final double tempoGastoH;
  final String tempoGastoHMin;
  final String? statusTempo;
  final int xpGanho;
  final int xpTarefa;

  const TarefaVital({
    required this.id,
    required this.titulo,
    required this.vital,
    required this.top3,
    required this.evento,
    required this.tipo,
    required this.prioridade,
    required this.status,
    required this.dataInicio,
    required this.dataFim,
    required this.dataPrevista,
    required this.feitaEm,
    required this.criadaEm,
    required this.minutos,
    required this.tempoEsperado,
    required this.bloco,
    required this.horario,
    required this.recorrencia,
    required this.recorrenciaIntervalo,
    required this.proximaRecorrencia,
    required this.responsavel,
    required this.projectId,
    required this.projetoTitulo,
    required this.projetoIcone,
    required this.projetoTipo,
    required this.habitId,
    required this.habitoTitulo,
    required this.identityId,
    required this.identidadeTitulo,
    required this.identidadeIcone,
    required this.visionId,
    required this.visaoTitulo,
    required this.pillarId,
    required this.goalId,
    required this.materialId,
    required this.materialTitulo,
    required this.materialTipo,
    required this.reuniaoId,
    required this.reuniaoTitulo,
    required this.reuniaoTipo,
    this.batalhaId,
    this.batalhaTitulo,
    this.vitalValida = true,
    this.primeiroPasso,
    this.adiamentos = 0,
    this.trava,
    this.energia,
    this.skillId,
    this.ritualId,
    required this.tipoConteudo,
    required this.statusConteudo,
    required this.notaRapida,
    this.imagens = const [],
    this.imagensUrls = const [],
    required this.temaId,
    required this.temaNome,
    required this.canalId,
    required this.canalNome,
    required this.canalPlataforma,
    required this.clienteId,
    required this.clienteNome,
    required this.consultoriaId,
    required this.consultoriaNome,
    required this.linkConteudo,
    required this.kpis,
    required this.performance,
    required this.prazo,
    required this.diasRestantes,
    required this.statusDeadline,
    required this.atrasada,
    required this.tempoGastoH,
    required this.tempoGastoHMin,
    required this.statusTempo,
    required this.xpGanho,
    required this.xpTarefa,
  });

  bool get feita => feitaEm != null;
  bool get aberta => status.aberta;
  bool get ehConteudo => tipo == TipoTarefa.conteudo || tipoConteudo != null;

  factory TarefaVital.fromJson(Map<String, dynamic> j) {
    final criada = j['createdAt'];
    return TarefaVital(
      id: j['_id'] as String,
      titulo: (j['titulo'] as String?) ?? '',
      vital: j['vital'] == true,
      top3: j['top3'] == true,
      evento: j['evento'] == true,
      tipo: TipoTarefa.fromApi(j['tipoTarefa'] as String?),
      prioridade: PrioridadeSonho.fromApi(j['prioridade'] as String?),
      status: StatusTarefa.fromApi((j['statusEfetivo'] ?? j['status']) as String?),
      dataInicio: _date(j['dataInicio']),
      dataFim: _date(j['dataFim']),
      dataPrevista: _date(j['dataPrevista']),
      feitaEm: _date(j['feitaEm']),
      criadaEm: criada is num
          ? DateTime.fromMillisecondsSinceEpoch(criada.toInt())
          : (criada is String ? DateTime.tryParse(criada) : null),
      minutos: _int(j['minutos']),
      tempoEsperado: _intOrNull(j['tempoEsperado']),
      bloco: BlocoTempo.fromApi(j['bloco'] as String?),
      horario: j['horario'] as String?,
      recorrencia: Recorrencia.fromApi(j['recorrencia'] as String?),
      recorrenciaIntervalo: _intOrNull(j['recorrenciaIntervalo']) ?? 1,
      proximaRecorrencia: _date(j['proximaRecorrencia']),
      responsavel: j['responsavel'] as String?,
      projectId: j['projectId'] as String?,
      projetoTitulo: j['projetoTitulo'] as String?,
      projetoIcone: j['projetoIcone'] as String?,
      projetoTipo: j['projetoTipo'] as String?,
      habitId: j['habitId'] as String?,
      habitoTitulo: j['habitoTitulo'] as String?,
      identityId: j['identityId'] as String?,
      identidadeTitulo: j['identidadeTitulo'] as String?,
      identidadeIcone: j['identidadeIcone'] as String?,
      visionId: j['visionId'] as String?,
      visaoTitulo: j['visaoTitulo'] as String?,
      pillarId: j['pillarId'] as String?,
      goalId: j['goalId'] as String?,
      materialId: j['materialId'] as String?,
      materialTitulo: j['materialTitulo'] as String?,
      materialTipo: j['materialTipo'] as String?,
      reuniaoId: j['reuniaoId'] as String?,
      reuniaoTitulo: j['reuniaoTitulo'] as String?,
      reuniaoTipo: j['reuniaoTipo'] as String?,
      batalhaId: j['batalhaId'] as String?,
      batalhaTitulo: j['batalhaTitulo'] as String?,
      vitalValida: j['vitalValida'] != false,
      primeiroPasso: j['primeiroPasso'] as String?,
      adiamentos: _int(j['adiamentos']),
      trava: j['trava'] as String?,
      energia: j['energia'] as String?,
      skillId: j['skillId'] as String?,
      ritualId: j['ritualId'] as String?,
      tipoConteudo: TipoConteudo.fromApi(j['tipoConteudo'] as String?),
      statusConteudo: StatusConteudo.fromApi(j['statusConteudo'] as String?),
      notaRapida: j['notaRapida'] as String?,
      imagens: [for (final e in (j['imagens'] as List?) ?? const []) e.toString()],
      imagensUrls: [for (final e in (j['imagensUrls'] as List?) ?? const []) e.toString()],
      temaId: j['temaId'] as String?,
      temaNome: j['temaNome'] as String?,
      canalId: j['canalId'] as String?,
      canalNome: j['canalNome'] as String?,
      canalPlataforma: Plataforma.fromApi(j['canalPlataforma'] as String?),
      clienteId: j['clienteId'] as String?,
      clienteNome: j['clienteNome'] as String?,
      consultoriaId: j['consultoriaId'] as String?,
      consultoriaNome: j['consultoriaNome'] as String?,
      linkConteudo: j['linkConteudo'] as String?,
      kpis: {
        for (final e in _map(j['kpis']).entries)
          if (e.value is num) e.key: e.value as num,
      },
      performance: PerformanceConteudo.fromJson(j['performance']),
      prazo: _date(j['prazo']),
      diasRestantes: _intOrNull(j['diasRestantes']),
      statusDeadline: (j['statusDeadline'] as String?) ?? '',
      atrasada: j['atrasada'] == true,
      tempoGastoH: _doubleOrNull(j['tempoGastoH']) ?? 0,
      tempoGastoHMin: (j['tempoGastoHMin'] as String?) ?? '0:00',
      statusTempo: j['statusTempo'] as String?,
      xpGanho: _int(j['xpGanho']),
      xpTarefa: _int(j['xpTarefa']),
    );
  }
}

typedef ProjetoRef = ({String id, String titulo, String? icone, String? tipo});
typedef MaterialRef = ({String id, String titulo, String tipo, String? habilidade});
typedef ReuniaoRef = ({String id, String titulo, String tipo, String? projeto, DateTime? data});
typedef BatalhaRef = ({String id, String titulo, String? projectId, String? projeto});

class Cadastro {
  final String id;
  final TipoCadastro tipo;
  final String nome;
  final String? icone;
  final Plataforma? plataforma;
  final String? descricao;
  final String? link;
  final bool ativo;
  final CadastroStats? stats;

  const Cadastro({
    required this.id,
    required this.tipo,
    required this.nome,
    required this.icone,
    required this.plataforma,
    required this.descricao,
    required this.link,
    required this.ativo,
    required this.stats,
  });

  String get emoji => icone ?? plataforma?.emoji ?? tipo.emoji;

  static Cadastro? fromJson(Map<String, dynamic> j) {
    final tipo = TipoCadastro.fromApi(j['tipo'] as String?);
    if (tipo == null) return null;
    return Cadastro(
      id: j['_id'] as String,
      tipo: tipo,
      nome: (j['nome'] as String?) ?? '',
      icone: j['icone'] as String?,
      plataforma: Plataforma.fromApi(j['plataforma'] as String?),
      descricao: j['descricao'] as String?,
      link: j['link'] as String?,
      ativo: j['ativo'] != false,
      stats: j['stats'] is Map ? CadastroStats.fromJson(_map(j['stats'])) : null,
    );
  }
}

class CadastroStats {
  final int tarefas;
  final int feitas;
  final int abertas;
  final int minutos;
  final int conteudos;
  final int publicados;
  final int comKpis;
  final Map<String, num> kpis;
  final PerformanceConteudo? performance;

  const CadastroStats({
    required this.tarefas,
    required this.feitas,
    required this.abertas,
    required this.minutos,
    required this.conteudos,
    required this.publicados,
    required this.comKpis,
    required this.kpis,
    required this.performance,
  });

  factory CadastroStats.fromJson(Map<String, dynamic> j) => CadastroStats(
    tarefas: _int(j['tarefas']),
    feitas: _int(j['feitas']),
    abertas: _int(j['abertas']),
    minutos: _int(j['minutos']),
    conteudos: _int(j['conteudos']),
    publicados: _int(j['publicados']),
    comKpis: _int(j['comKpis']),
    kpis: {
      for (final e in _map(j['kpis']).entries)
        if (e.value is num) e.key: e.value as num,
    },
    performance: PerformanceConteudo.fromJson(j['performance']),
  );
}

class TarefasResumo {
  final int abertas;
  final int atrasadas;
  final int paraHoje;
  final int vital3;
  final int feitasSemana;
  final int minutosSemana;
  final int xpTarefasVitais;
  final int xpSemana;

  const TarefasResumo({
    required this.abertas,
    required this.atrasadas,
    required this.paraHoje,
    required this.vital3,
    required this.feitasSemana,
    required this.minutosSemana,
    required this.xpTarefasVitais,
    required this.xpSemana,
  });

  factory TarefasResumo.fromJson(Map<String, dynamic> j) => TarefasResumo(
    abertas: _int(j['abertas']),
    atrasadas: _int(j['atrasadas']),
    paraHoje: _int(j['paraHoje']),
    vital3: _int(j['vital3']),
    feitasSemana: _int(j['feitasSemana']),
    minutosSemana: _int(j['minutosSemana']),
    xpTarefasVitais: _int(j['xpTarefasVitais']),
    xpSemana: _int(j['xpSemana']),
  );
}

class TarefasDados {
  final List<TarefaVital> tarefas;
  final List<OpcaoRef> habitos;
  final List<ProjetoRef> projetos;
  final List<Cadastro> cadastros;
  final List<MaterialRef> materiais;
  final List<ReuniaoRef> reunioes;
  final List<BatalhaRef> batalhas;
  final List<OpcaoRef> identidades;
  final List<OpcaoRef> visoes;
  final List<OpcaoRef> pilares;
  final TarefasResumo resumo;

  const TarefasDados({
    required this.tarefas,
    required this.habitos,
    required this.projetos,
    required this.cadastros,
    required this.materiais,
    required this.reunioes,
    this.batalhas = const [],
    required this.identidades,
    required this.visoes,
    required this.pilares,
    required this.resumo,
  });

  List<Cadastro> de(TipoCadastro t) => cadastros.where((c) => c.tipo == t).toList();

  TarefaVital? porId(String id) {
    for (final t in tarefas) {
      if (t.id == id) return t;
    }
    return null;
  }

  factory TarefasDados.fromJson(Map<String, dynamic> j) {
    final op = _map(j['opcoes']);
    List<Map<String, dynamic>> lista(dynamic v) => [for (final e in (v as List?) ?? const []) _map(e)];
    List<OpcaoRef> refs(dynamic v) => [
      for (final e in lista(v))
        (id: e['_id'] as String, titulo: (e['titulo'] as String?) ?? '', icone: e['icone'] as String?),
    ];
    return TarefasDados(
      tarefas: lista(j['tarefas']).map(TarefaVital.fromJson).toList(),
      habitos: refs(j['habitos']),
      projetos: [
        for (final e in lista(op['projetos']))
          (
            id: e['_id'] as String,
            titulo: (e['titulo'] as String?) ?? '',
            icone: e['icone'] as String?,
            tipo: e['tipo'] as String?,
          ),
      ],
      cadastros: lista(op['cadastros']).map(Cadastro.fromJson).whereType<Cadastro>().toList(),
      materiais: [
        for (final e in lista(op['materiais']))
          (
            id: e['_id'] as String,
            titulo: (e['titulo'] as String?) ?? '',
            tipo: (e['tipo'] as String?) ?? 'livro',
            habilidade: e['habilidade'] as String?,
          ),
      ],
      reunioes: [
        for (final e in lista(op['reunioes']))
          (
            id: e['_id'] as String,
            titulo: (e['titulo'] as String?) ?? '',
            tipo: (e['tipo'] as String?) ?? 'reuniao',
            projeto: e['projeto'] as String?,
            data: _date(e['data']),
          ),
      ],
      batalhas: [
        for (final e in lista(op['batalhas']))
          (
            id: e['_id'] as String,
            titulo: (e['titulo'] as String?) ?? '',
            projectId: e['projectId'] as String?,
            projeto: e['projeto'] as String?,
          ),
      ],
      identidades: refs(op['identidades']),
      visoes: refs(op['visoes']),
      pilares: refs(op['pilares']),
      resumo: TarefasResumo.fromJson(_map(j['resumo'])),
    );
  }
}
