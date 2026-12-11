/// Planejamento & Execução: projetos em foco, alertas de projetos parados, Vital 3 e
/// carga do dia (`alinhamento:painelExecucao`).
library;

import 'identidade.dart' show Tarefa;
import 'projeto.dart' show ProximaAcao;

int _int(dynamic v) => v == null ? 0 : (v as num).toInt();
int? _intOrNull(dynamic v) => v == null ? null : (v as num).toInt();
Map<String, dynamic> _map(dynamic v) => Map<String, dynamic>.from((v as Map?) ?? const {});
List<String> _strs(dynamic v) => [for (final a in (v as List?) ?? const []) a.toString()];

class BatalhaResumo {
  final String id;
  final String titulo;
  final int progresso;
  final ProximaAcao? proximaAcao;
  final bool parada;
  final String status;
  const BatalhaResumo(this.id, this.titulo, this.progresso, this.proximaAcao, this.parada, this.status);

  factory BatalhaResumo.fromJson(Map<String, dynamic> j) => BatalhaResumo(
    j['_id'] as String,
    (j['titulo'] as String?) ?? '',
    _int(j['progresso']),
    ProximaAcao.fromJson(j['proximaAcao']),
    j['parada'] == true,
    (j['status'] as String?) ?? '',
  );
}

class ProjetoExecucao {
  final String id;
  final String titulo;
  final String? icone;
  final String? tipo;
  final String status;
  final bool foco;
  final int progresso;
  final ProximaAcao? proximaAcao;
  final bool parado;
  final List<String> alertas;
  final List<BatalhaResumo> batalhas;

  const ProjetoExecucao({
    required this.id,
    required this.titulo,
    required this.icone,
    required this.tipo,
    required this.status,
    required this.foco,
    required this.progresso,
    required this.proximaAcao,
    required this.parado,
    required this.alertas,
    this.batalhas = const [],
  });

  /// Formato de `ativos` (progresso/proximaAcao no topo).
  factory ProjetoExecucao.fromAtivo(Map<String, dynamic> j) => ProjetoExecucao(
    id: j['_id'] as String,
    titulo: (j['titulo'] as String?) ?? '',
    icone: j['icone'] as String?,
    tipo: j['tipo'] as String?,
    status: (j['status'] as String?) ?? 'planejado',
    foco: j['foco'] == true,
    progresso: _int(j['progresso']),
    proximaAcao: ProximaAcao.fromJson(j['proximaAcao']),
    parado: j['parado'] == true,
    alertas: _strs(j['alertas']),
  );

  /// Formato de `projetosFoco` (indicadores dentro de stats + batalhas).
  factory ProjetoExecucao.fromFoco(Map<String, dynamic> j) {
    final s = _map(j['stats']);
    return ProjetoExecucao(
      id: j['_id'] as String,
      titulo: (j['titulo'] as String?) ?? '',
      icone: j['icone'] as String?,
      tipo: j['tipo'] as String?,
      status: (j['status'] as String?) ?? 'planejado',
      foco: true,
      progresso: _int(s['progresso']),
      proximaAcao: ProximaAcao.fromJson(s['proximaAcao']),
      parado: s['parado'] == true,
      alertas: _strs(s['alertas']),
      batalhas: [for (final b in (j['batalhas'] as List?) ?? const []) BatalhaResumo.fromJson(_map(b))],
    );
  }
}

class AlertaProjeto {
  final String projetoId;
  final String titulo;
  final String? icone;
  final bool foco;
  final List<String> alertas;
  const AlertaProjeto(this.projetoId, this.titulo, this.icone, this.foco, this.alertas);

  factory AlertaProjeto.fromJson(Map<String, dynamic> j) => AlertaProjeto(
    j['projetoId'] as String,
    (j['titulo'] as String?) ?? '',
    j['icone'] as String?,
    j['foco'] == true,
    _strs(j['alertas']),
  );
}

/// Tempo planejado do dia (hábitos + tarefas) × capacidade disponível.
class CargaDia {
  final int habitosMin;
  final int tarefasMin;
  final int totalMin;
  final int? capacidadeMin;
  final int? usoPct;
  final bool acima;
  final int semEstimativa;
  final String? mensagem;

  const CargaDia({
    required this.habitosMin,
    required this.tarefasMin,
    required this.totalMin,
    required this.capacidadeMin,
    required this.usoPct,
    required this.acima,
    required this.semEstimativa,
    required this.mensagem,
  });

  factory CargaDia.fromJson(Map<String, dynamic> j) => CargaDia(
    habitosMin: _int(j['habitosMin']),
    tarefasMin: _int(j['tarefasMin']),
    totalMin: _int(j['totalMin']),
    capacidadeMin: _intOrNull(j['capacidadeMin']),
    usoPct: _intOrNull(j['usoPct']),
    acima: j['acima'] == true,
    semEstimativa: _int(j['semEstimativa']),
    mensagem: j['mensagem'] as String?,
  );
}

class PainelExecucao {
  final List<ProjetoExecucao> projetosFoco;
  final List<ProjetoExecucao> ativos;
  final List<AlertaProjeto> alertas;
  final List<Tarefa> vital3;
  final CargaDia carga;

  const PainelExecucao({
    required this.projetosFoco,
    required this.ativos,
    required this.alertas,
    required this.vital3,
    required this.carga,
  });

  factory PainelExecucao.fromJson(Map<String, dynamic> j) => PainelExecucao(
    projetosFoco: [for (final p in (j['projetosFoco'] as List?) ?? const []) ProjetoExecucao.fromFoco(_map(p))],
    ativos: [for (final p in (j['ativos'] as List?) ?? const []) ProjetoExecucao.fromAtivo(_map(p))],
    alertas: [for (final a in (j['alertas'] as List?) ?? const []) AlertaProjeto.fromJson(_map(a))],
    vital3: [for (final t in (j['vital3'] as List?) ?? const []) Tarefa.fromJson(_map(t))],
    carga: CargaDia.fromJson(_map(j['carga'])),
  );
}
