/// Horizonte 3 · Habilidades Valiosas: hard × soft por campo de atuação, aplicação de cada habilidade
/// (metas, hábitos, tarefas vitais) e habilidades necessárias de um projeto. Backend: `alinhamento_habval_routes.js`.
library;

import 'identidade.dart' show StatusHabilidade, TipoSkill;

int _int(dynamic v) => v == null ? 0 : (v as num).toInt();
Map<String, dynamic> _map(dynamic v) => Map<String, dynamic>.from((v as Map?) ?? const {});
List<Map<String, dynamic>> _lista(dynamic v) => [for (final e in (v as List?) ?? const []) _map(e)];

typedef SkillRef = ({String id, String nome, StatusHabilidade status});
typedef AplicacaoResumo = ({int metas, int habitos, int tarefas, int feitos30});

List<SkillRef> _refs(dynamic v) => [
  for (final s in _lista(v))
    (
      id: s['_id'] as String,
      nome: (s['nome'] as String?) ?? '',
      status: StatusHabilidade.fromApi(s['status'] as String?),
    ),
];

/// Habilidades de um ID, separadas em hard e soft, com o campo primário de atuação.
class GrupoHabilidades {
  final String identityId;
  final String titulo;
  final String? icone;
  final String? campoAtuacao;
  final List<SkillRef> hard;
  final List<SkillRef> soft;
  final int semTipo;
  const GrupoHabilidades(
    this.identityId,
    this.titulo,
    this.icone,
    this.campoAtuacao,
    this.hard,
    this.soft,
    this.semTipo,
  );

  factory GrupoHabilidades.fromJson(Map<String, dynamic> j) => GrupoHabilidades(
    j['identityId'] as String,
    (j['titulo'] as String?) ?? '',
    j['icone'] as String?,
    j['campoAtuacao'] as String?,
    _refs(j['hard']),
    _refs(j['soft']),
    _int(j['semTipo']),
  );
}

class HabilidadesValiosas {
  final List<GrupoHabilidades> grupos;
  final int hard;
  final int soft;
  final int semTipo;
  final Map<String, AplicacaoResumo> aplicacao;
  final List<String> alertas;
  const HabilidadesValiosas(this.grupos, this.hard, this.soft, this.semTipo, this.aplicacao, this.alertas);

  factory HabilidadesValiosas.fromJson(Map<String, dynamic> j) {
    final r = _map(j['resumo']);
    return HabilidadesValiosas(
      _lista(j['grupos']).map(GrupoHabilidades.fromJson).toList(),
      _int(r['hard']),
      _int(r['soft']),
      _int(r['semTipo']),
      {
        for (final e in _map(j['aplicacao']).entries)
          e.key: (
            metas: _int(_map(e.value)['metas']),
            habitos: _int(_map(e.value)['habitos']),
            tarefas: _int(_map(e.value)['tarefas']),
            feitos30: _int(_map(e.value)['feitos30']),
          ),
      },
      [for (final a in (j['alertas'] as List?) ?? const []) a.toString()],
    );
  }
}

/// Onde uma habilidade é aplicada.
class AplicacaoHabilidade {
  final List<({String id, String titulo, int progresso, bool atingida})> metas;
  final List<({String id, String titulo, int feitos30})> habitos;
  final List<({String id, String titulo, bool vital, bool feita})> tarefas;
  final int feitos30;
  const AplicacaoHabilidade(this.metas, this.habitos, this.tarefas, this.feitos30);

  bool get vazia => metas.isEmpty && habitos.isEmpty && tarefas.isEmpty;

  factory AplicacaoHabilidade.fromJson(Map<String, dynamic> j) => AplicacaoHabilidade(
    [
      for (final m in _lista(j['metas']))
        (
          id: m['_id'] as String,
          titulo: (m['titulo'] as String?) ?? '',
          progresso: _int(m['progresso']),
          atingida: m['atingidaEm'] != null,
        ),
    ],
    [
      for (final h in _lista(j['habitos']))
        (id: h['_id'] as String, titulo: (h['titulo'] as String?) ?? '', feitos30: _int(h['feitos30'])),
    ],
    [
      for (final t in _lista(j['tarefas']))
        (
          id: t['_id'] as String,
          titulo: (t['titulo'] as String?) ?? '',
          vital: t['vital'] == true,
          feita: t['feitaEm'] != null,
        ),
    ],
    _int(j['feitos30']),
  );
}

/// Habilidades necessárias para um projeto.
class HabilidadesNecessarias {
  final List<({String id, String nome, TipoSkill? tipo, StatusHabilidade status})> habilidades;
  final String? alerta;
  const HabilidadesNecessarias(this.habilidades, this.alerta);

  factory HabilidadesNecessarias.fromJson(Map<String, dynamic> j) => HabilidadesNecessarias([
    for (final s in _lista(j['habilidades']))
      (
        id: s['_id'] as String,
        nome: (s['nome'] as String?) ?? '',
        tipo: TipoSkill.fromApi(s['tipo'] as String?),
        status: StatusHabilidade.fromApi(s['status'] as String?),
      ),
  ], j['alerta'] as String?);
}
