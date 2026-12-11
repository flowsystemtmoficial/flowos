/// Modelos de Projetos / Planos de Ação. Indicadores vêm do backend (`alinhamento_projeto_routes.js`).
library;

import 'identidade.dart';
import 'visao.dart' show PrioridadeSonho;

int _int(dynamic v) => v == null ? 0 : (v as num).toInt();
int? _intOrNull(dynamic v) => v == null ? null : (v as num).toInt();
Map<String, dynamic> _map(dynamic v) => Map<String, dynamic>.from((v as Map?) ?? const {});
DateTime? _date(dynamic v) => v is String && v.isNotEmpty ? DateTime.tryParse(v) : null;

enum TipoProjeto {
  projeto('projeto', 'Projeto', '📁'),
  planoAcao('plano_acao', 'Plano de ação', '🗺️'),
  produto('produto', 'Produto', '📦'),
  servico('servico', 'Serviço', '🛎️'),
  evento('evento', 'Evento', '🎪'),
  pessoal('pessoal', 'Pessoal', '🌱');

  final String api;
  final String label;
  final String emoji;
  const TipoProjeto(this.api, this.label, this.emoji);

  static TipoProjeto fromApi(String? v) =>
      TipoProjeto.values.firstWhere((t) => t.api == v, orElse: () => TipoProjeto.projeto);
}

enum StatusProjeto {
  ideia('ideia', 'Ideia', '💡'),
  planejado('planejado', 'Planejado', '🗂️'),
  emAndamento('em_andamento', 'Em andamento', '🚀'),
  pausado('pausado', 'Pausado', '⏸️'),
  concluido('concluido', 'Concluído', '✅'),
  cancelado('cancelado', 'Cancelado', '✖️');

  final String api;
  final String label;
  final String emoji;
  const StatusProjeto(this.api, this.label, this.emoji);

  bool get ativo => this == planejado || this == emAndamento;

  static StatusProjeto fromApi(String? v) =>
      StatusProjeto.values.firstWhere((s) => s.api == v, orElse: () => StatusProjeto.planejado);
}

/// Itens próprios do projeto.
enum TipoItemProjeto {
  vitoria('vitoria', 'Vitórias', '🏅', 'Nova vitória'),
  insight('insight', 'Insights', '💡', 'Novo insight'),
  batalha('batalha', 'Batalhas Vitais', '⚔️', 'Batalha vital'),
  desafio('desafio', 'Maiores Desafios', '⚔️', 'Desafio'),
  melhoria('melhoria', 'Melhorias', '🔨', 'Nova melhoria'),
  produto('produto', 'Produtos e Serviços', '📦', 'Novo produto ou serviço'),
  reuniao('reuniao', 'Reuniões', '🗓️', 'Nova reunião'),
  sprint('sprint', 'Sprints', '🏃', 'Novo sprint (objetivo)'),
  pop('pop', 'POPs', '📋', 'Novo procedimento (POP)'),
  checklist('checklist', 'Checklists', '☑️', 'Novo item do checklist'),
  documento('documento', 'Documentação', '📎', 'Novo link de documento');

  final String api;
  final String label;
  final String emoji;
  final String hint;
  const TipoItemProjeto(this.api, this.label, this.emoji, this.hint);

  static TipoItemProjeto? fromApi(String? v) {
    for (final t in TipoItemProjeto.values) {
      if (t.api == v) return t;
    }
    return null;
  }
}

/// Próxima ação de um projeto ou batalha (tarefa aberta mais urgente).
class ProximaAcao {
  final String id;
  final String titulo;
  final DateTime? prazo;
  final bool top3;
  const ProximaAcao(this.id, this.titulo, this.prazo, this.top3);

  static ProximaAcao? fromJson(dynamic v) {
    if (v is! Map) return null;
    final j = _map(v);
    return ProximaAcao(j['_id'] as String, (j['titulo'] as String?) ?? '', _date(j['prazo']), j['top3'] == true);
  }
}

/// Execução de uma batalha vital do projeto.
class BatalhaStats {
  final int tarefas;
  final int feitas;
  final int progresso;
  final ProximaAcao? proximaAcao;
  final int diasSemAtividade;
  final bool parada;
  final bool vencida;
  final String status;

  const BatalhaStats({
    required this.tarefas,
    required this.feitas,
    required this.progresso,
    required this.proximaAcao,
    required this.diasSemAtividade,
    required this.parada,
    required this.vencida,
    required this.status,
  });

  factory BatalhaStats.fromJson(Map<String, dynamic> j) => BatalhaStats(
    tarefas: _int(j['tarefas']),
    feitas: _int(j['feitas']),
    progresso: _int(j['progresso']),
    proximaAcao: ProximaAcao.fromJson(j['proximaAcao']),
    diasSemAtividade: _int(j['diasSemAtividade']),
    parada: j['parada'] == true,
    vencida: j['vencida'] == true,
    status: (j['status'] as String?) ?? '',
  );
}

class ProjetoItem {
  final String id;
  final TipoItemProjeto tipo;
  final String titulo;
  final String? texto;
  final DateTime? data;
  final DateTime? dataFim;
  final bool concluido;
  final String? storageId;
  final String? url;
  final String? link;

  /// Só em batalhas (tipo = batalha).
  final BatalhaStats? batalha;

  /// Sprints/reuniões: tarefas ligadas (feitas/total).
  final ({int tarefas, int feitas, int? progresso})? execucao;

  const ProjetoItem({
    required this.id,
    required this.tipo,
    required this.titulo,
    required this.texto,
    required this.data,
    required this.dataFim,
    required this.concluido,
    required this.storageId,
    required this.url,
    required this.link,
    this.batalha,
    this.execucao,
  });

  static ProjetoItem? fromJson(Map<String, dynamic> j) {
    final tipo = TipoItemProjeto.fromApi(j['tipo'] as String?);
    if (tipo == null) return null;
    return ProjetoItem(
      id: j['_id'] as String,
      tipo: tipo,
      titulo: (j['titulo'] as String?) ?? '',
      texto: j['texto'] as String?,
      data: _date(j['data']),
      dataFim: _date(j['dataFim']),
      concluido: j['concluido'] == true,
      storageId: j['storageId'] as String?,
      url: j['url'] as String?,
      link: j['link'] as String?,
      batalha: j['batalha'] is Map ? BatalhaStats.fromJson(_map(j['batalha'])) : null,
      execucao: j['execucao'] is Map
          ? (
              tarefas: _int(_map(j['execucao'])['tarefas']),
              feitas: _int(_map(j['execucao'])['feitas']),
              progresso: _intOrNull(_map(j['execucao'])['progresso']),
            )
          : null,
    );
  }
}

class ProjetoStats {
  final int totalTarefas;
  final int tarefasFeitas;
  final int tarefasRestantes;
  final int tarefasAtrasadas;
  final int tarefasVitais;
  final int tarefasVitaisFeitas;
  final String? ultimaTarefaTitulo;
  final DateTime? ultimaTarefaData;
  final String statusTarefas;
  final int totalMetas;
  final int metasAtingidas;
  final int? mediaMetas;
  final String statusMetas;
  final int progresso;
  final int? diasRestantes;
  final String deadline;
  final bool atrasado;
  final int? semanas;
  final int? semanaAtual;
  final int? tempoConclusaoDias;
  final int totalVitorias;
  final int totalInsights;
  final int totalDocumentos;
  final int totalProdutos;
  final int totalReunioes;
  final int totalSprints;
  final int totalPops;
  final int checklistFeitos;
  final int checklistTotal;
  final ProximaAcao? proximaAcao;
  final DateTime? ultimaAtividade;
  final int diasSemAtividade;
  final bool parado;
  final bool semProximaAcao;
  final int totalBatalhas;
  final int batalhasParadas;
  final List<String> alertas;
  final int? orcamentoUsadoPct;
  final double? custoPorResultado;

  const ProjetoStats({
    required this.totalTarefas,
    required this.tarefasFeitas,
    required this.tarefasRestantes,
    required this.tarefasAtrasadas,
    required this.tarefasVitais,
    required this.tarefasVitaisFeitas,
    required this.ultimaTarefaTitulo,
    required this.ultimaTarefaData,
    required this.statusTarefas,
    required this.totalMetas,
    required this.metasAtingidas,
    required this.mediaMetas,
    required this.statusMetas,
    required this.progresso,
    required this.diasRestantes,
    required this.deadline,
    required this.atrasado,
    required this.semanas,
    required this.semanaAtual,
    required this.tempoConclusaoDias,
    required this.totalVitorias,
    required this.totalInsights,
    required this.totalDocumentos,
    required this.totalProdutos,
    required this.totalReunioes,
    required this.totalSprints,
    required this.totalPops,
    required this.checklistFeitos,
    required this.checklistTotal,
    this.proximaAcao,
    this.ultimaAtividade,
    this.diasSemAtividade = 0,
    this.parado = false,
    this.semProximaAcao = false,
    this.totalBatalhas = 0,
    this.batalhasParadas = 0,
    this.alertas = const [],
    this.orcamentoUsadoPct,
    this.custoPorResultado,
  });

  factory ProjetoStats.fromJson(Map<String, dynamic> j) {
    final u = j['ultimaTarefaFeita'] is Map ? _map(j['ultimaTarefaFeita']) : null;
    return ProjetoStats(
      totalTarefas: _int(j['totalTarefas']),
      tarefasFeitas: _int(j['tarefasFeitas']),
      tarefasRestantes: _int(j['tarefasRestantes']),
      tarefasAtrasadas: _int(j['tarefasAtrasadas']),
      tarefasVitais: _int(j['tarefasVitais']),
      tarefasVitaisFeitas: _int(j['tarefasVitaisFeitas']),
      ultimaTarefaTitulo: u?['titulo'] as String?,
      ultimaTarefaData: _date(u?['data']),
      statusTarefas: (j['statusTarefas'] as String?) ?? '',
      totalMetas: _int(j['totalMetas']),
      metasAtingidas: _int(j['metasAtingidas']),
      mediaMetas: _intOrNull(j['mediaMetas']),
      statusMetas: (j['statusMetas'] as String?) ?? '',
      progresso: _int(j['progresso']),
      diasRestantes: _intOrNull(j['diasRestantes']),
      deadline: (j['deadline'] as String?) ?? '',
      atrasado: j['atrasado'] == true,
      semanas: _intOrNull(j['semanas']),
      semanaAtual: _intOrNull(j['semanaAtual']),
      tempoConclusaoDias: _intOrNull(j['tempoConclusaoDias']),
      totalVitorias: _int(j['totalVitorias']),
      totalInsights: _int(j['totalInsights']),
      totalDocumentos: _int(j['totalDocumentos']),
      totalProdutos: _int(j['totalProdutos']),
      totalReunioes: _int(j['totalReunioes']),
      totalSprints: _int(j['totalSprints']),
      totalPops: _int(j['totalPops']),
      checklistFeitos: _int(j['checklistFeitos']),
      checklistTotal: _int(j['checklistTotal']),
      proximaAcao: ProximaAcao.fromJson(j['proximaAcao']),
      ultimaAtividade: _date(j['ultimaAtividade']),
      diasSemAtividade: _int(j['diasSemAtividade']),
      parado: j['parado'] == true,
      semProximaAcao: j['semProximaAcao'] == true,
      totalBatalhas: _int(j['totalBatalhas']),
      batalhasParadas: _int(j['batalhasParadas']),
      alertas: [for (final a in (j['alertas'] as List?) ?? const []) a.toString()],
      orcamentoUsadoPct: _intOrNull(j['orcamentoUsadoPct']),
      custoPorResultado: (j['custoPorResultado'] as num?)?.toDouble(),
    );
  }
}

class Projeto {
  final String id;
  final String titulo;
  final String? icone;
  final TipoProjeto tipo;
  final PrioridadeSonho? prioridade;
  final StatusProjeto status;
  final String? expectativas;
  final String? revisao;
  final String? responsavel;
  final DateTime? inicio;
  final DateTime? prazo;
  final DateTime? conclusao;
  final String? visionId;
  final String? sonhoTitulo;
  final String? sonhoIcone;
  final ProjetoStats stats;

  /// Em foco (máx. 3 ativos): os projetos que avançam nesta fase.
  final bool foco;

  /// Dinheiro: orçamento planejado e quanto já foi investido.
  final double? orcamento;
  final double? investido;

  /// Pertencimento: para quem este projeto importa.
  final String? paraQuem;

  /// Pilar da vida significativa que este plano de ação move (foco AGORA).
  final String? pillarId;
  final String? porQueAgora;
  final double? horasEstimadas;

  const Projeto({
    required this.id,
    required this.titulo,
    required this.icone,
    required this.tipo,
    required this.prioridade,
    required this.status,
    required this.expectativas,
    required this.revisao,
    required this.responsavel,
    required this.inicio,
    required this.prazo,
    required this.conclusao,
    required this.visionId,
    required this.sonhoTitulo,
    required this.sonhoIcone,
    required this.stats,
    this.foco = false,
    this.orcamento,
    this.investido,
    this.paraQuem,
    this.pillarId,
    this.porQueAgora,
    this.horasEstimadas,
  });

  factory Projeto.fromJson(Map<String, dynamic> j) => Projeto(
    id: j['_id'] as String,
    titulo: (j['titulo'] as String?) ?? '',
    icone: j['icone'] as String?,
    tipo: TipoProjeto.fromApi(j['tipo'] as String?),
    prioridade: PrioridadeSonho.fromApi(j['prioridade'] as String?),
    status: StatusProjeto.fromApi(j['status'] as String?),
    expectativas: j['expectativas'] as String?,
    revisao: j['revisao'] as String?,
    responsavel: j['responsavel'] as String?,
    inicio: _date(j['inicio']),
    prazo: _date(j['prazo']),
    conclusao: _date(j['conclusao']),
    visionId: j['visionId'] as String?,
    sonhoTitulo: j['sonhoTitulo'] as String?,
    sonhoIcone: j['sonhoIcone'] as String?,
    stats: ProjetoStats.fromJson(_map(j['stats'])),
    foco: j['foco'] == true,
    orcamento: (j['orcamento'] as num?)?.toDouble(),
    investido: (j['investido'] as num?)?.toDouble(),
    paraQuem: j['paraQuem'] as String?,
    pillarId: j['pillarId'] as String?,
    porQueAgora: j['porQueAgora'] as String?,
    horasEstimadas: (j['horasEstimadas'] as num?)?.toDouble(),
  );
}

class ProjetosDados {
  final List<Projeto> projetos;
  final List<OpcaoRef> sonhos;
  const ProjetosDados(this.projetos, this.sonhos);

  factory ProjetosDados.fromJson(Map<String, dynamic> j) =>
      ProjetosDados(((j['projetos'] as List?) ?? const []).map((e) => Projeto.fromJson(_map(e))).toList(), [
        for (final e in (j['sonhos'] as List?) ?? const [])
          (
            id: _map(e)['_id'] as String,
            titulo: (_map(e)['titulo'] as String?) ?? '',
            icone: _map(e)['icone'] as String?,
          ),
      ]);
}

class ProjetoDetalhe {
  final Projeto projeto;
  final List<Tarefa> tarefas;
  final List<Meta> metas;
  final List<Conquista> conquistas;
  final List<ProjetoItem> itens;
  const ProjetoDetalhe(this.projeto, this.tarefas, this.metas, this.conquistas, this.itens);

  List<ProjetoItem> de(TipoItemProjeto t) => itens.where((i) => i.tipo == t).toList();

  /// Tarefas de uma batalha (ou, com null, as que não pertencem a nenhuma).
  List<Tarefa> tarefasDaBatalha(String? batalhaId) => tarefas.where((t) => t.batalhaId == batalhaId).toList();

  factory ProjetoDetalhe.fromJson(Map<String, dynamic> j) => ProjetoDetalhe(
    Projeto.fromJson(_map(j['projeto'])),
    ((j['tarefas'] as List?) ?? const []).map((e) => Tarefa.fromJson(_map(e))).toList(),
    ((j['metas'] as List?) ?? const []).map((e) => Meta.fromJson(_map(e))).toList(),
    ((j['conquistas'] as List?) ?? const []).map((e) => Conquista.fromJson(_map(e))).toList(),
    ((j['itens'] as List?) ?? const []).map((e) => ProjetoItem.fromJson(_map(e))).whereType<ProjetoItem>().toList(),
  );
}
