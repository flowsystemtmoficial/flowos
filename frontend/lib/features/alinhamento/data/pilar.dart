/// Modelos dos Pilares da Vida Significativa. Indicadores e equilíbrio vêm do backend
/// (`alinhamento_pilar_routes.js`).
library;

import 'identidade.dart';
import 'visao.dart';

int _int(dynamic v) => v == null ? 0 : (v as num).toInt();
int? _intOrNull(dynamic v) => v == null ? null : (v as num).toInt();
Map<String, dynamic> _map(dynamic v) => Map<String, dynamic>.from((v as Map?) ?? const {});
DateTime? _date(dynamic v) => v is String && v.isNotEmpty ? DateTime.tryParse(v) : null;

class Pilar {
  final String id;
  final String titulo;
  final String? icone;
  final String? capaStorageId;
  final String? capaUrl;
  final String? motivacao;
  final String? porque;

  /// Tempo-alvo semanal (min) — define o que é "equilíbrio" para este pilar.
  final int? metaSemanalMin;

  /// Nível na Pirâmide da Vida Produtiva (1–5).
  final int? nivelPiramide;

  /// Força interna que o pilar alimenta: autonomia | competencia | pertencimento.
  final String? forca;

  const Pilar({
    required this.id,
    required this.titulo,
    required this.icone,
    required this.capaStorageId,
    required this.capaUrl,
    required this.motivacao,
    required this.porque,
    this.metaSemanalMin,
    this.nivelPiramide,
    this.forca,
  });

  factory Pilar.fromJson(Map<String, dynamic> j) => Pilar(
    id: j['_id'] as String,
    titulo: (j['titulo'] as String?) ?? '',
    icone: j['icone'] as String?,
    capaStorageId: j['capaStorageId'] as String?,
    capaUrl: j['capaUrl'] as String?,
    motivacao: j['motivacao'] as String?,
    porque: j['porque'] as String?,
    metaSemanalMin: _intOrNull(j['metaSemanalMin']),
    nivelPiramide: _intOrNull(j['nivelPiramide']),
    forca: j['forca'] as String?,
  );
}

class StatsPilar {
  final int totalVisoes;
  final int totalGrandesSonhos;
  final int totalHabitos;

  /// % dos dias de hábito cumpridos nos últimos 7 dias (null = sem hábitos).
  final int? tempoQualidadePct;
  final int minutosSemana;
  final int? mediaGrandesSonhos;
  final int totalMetas;
  final int metasAtivas;
  final int metasAtingidas;
  final int totalHabilidades;
  final int habilidadesAtivas;
  final int xpConhecimento;
  final String statusHabitos;
  final String statusHabilidades;
  final String equilibrio;
  final int equilibrioIndice;

  /// Pontos de prática (0–70) e de estrutura (0–30) que compõem o equilíbrio.
  final int pPratica;
  final int pEstrutura;
  final int? metaSemanalMin;
  final int? tempoAlvoPct;
  final List<String> pendencias;

  const StatsPilar({
    required this.totalVisoes,
    required this.totalGrandesSonhos,
    required this.totalHabitos,
    required this.tempoQualidadePct,
    required this.minutosSemana,
    required this.mediaGrandesSonhos,
    required this.totalMetas,
    required this.metasAtivas,
    required this.metasAtingidas,
    required this.totalHabilidades,
    required this.habilidadesAtivas,
    required this.xpConhecimento,
    required this.statusHabitos,
    required this.statusHabilidades,
    required this.equilibrio,
    required this.equilibrioIndice,
    required this.pPratica,
    required this.pEstrutura,
    required this.metaSemanalMin,
    required this.tempoAlvoPct,
    required this.pendencias,
  });

  factory StatsPilar.fromJson(Map<String, dynamic> j) => StatsPilar(
    totalVisoes: _int(j['totalVisoes']),
    totalGrandesSonhos: _int(j['totalGrandesSonhos']),
    totalHabitos: _int(j['totalHabitos']),
    tempoQualidadePct: _intOrNull(j['tempoQualidadePct']),
    minutosSemana: _int(j['minutosSemana']),
    mediaGrandesSonhos: _intOrNull(j['mediaGrandesSonhos']),
    totalMetas: _int(j['totalMetas']),
    metasAtivas: _int(j['metasAtivas']),
    metasAtingidas: _int(j['metasAtingidas']),
    totalHabilidades: _int(j['totalHabilidades']),
    habilidadesAtivas: _int(j['habilidadesAtivas']),
    xpConhecimento: _int(j['xpConhecimento']),
    statusHabitos: (j['statusHabitos'] as String?) ?? '',
    statusHabilidades: (j['statusHabilidades'] as String?) ?? '',
    equilibrio: (j['equilibrio'] as String?) ?? '',
    equilibrioIndice: _int(j['equilibrioIndice']),
    pPratica: _int(j['pPratica']),
    pEstrutura: _int(j['pEstrutura']),
    metaSemanalMin: _intOrNull(j['metaSemanalMin']),
    tempoAlvoPct: _intOrNull(j['tempoAlvoPct']),
    pendencias: ((j['pendencias'] as List?) ?? const []).cast<String>(),
  );
}

class PilarResumo {
  final Pilar pilar;
  final StatsPilar stats;
  final int totalTopicos;
  const PilarResumo(this.pilar, this.stats, this.totalTopicos);

  factory PilarResumo.fromJson(Map<String, dynamic> j) =>
      PilarResumo(Pilar.fromJson(j), StatsPilar.fromJson(_map(j['stats'])), _int(j['totalTopicos']));
}

/// Visão vista a partir do pilar (para listar e conectar).
class VisaoDoPilar {
  final String id;
  final String titulo;
  final TipoVisao tipo;
  final String? icone;
  final String? pillarId;
  final bool conquistada;
  final bool ativa;
  final int? progressoPct;

  const VisaoDoPilar({
    required this.id,
    required this.titulo,
    required this.tipo,
    required this.icone,
    required this.pillarId,
    required this.conquistada,
    required this.ativa,
    required this.progressoPct,
  });

  factory VisaoDoPilar.fromJson(Map<String, dynamic> j) => VisaoDoPilar(
    id: j['_id'] as String,
    titulo: (j['titulo'] as String?) ?? '',
    tipo: TipoVisao.fromApi(j['tipo'] as String?),
    icone: j['icone'] as String?,
    pillarId: j['pillarId'] as String?,
    conquistada: _date(j['dataConquista']) != null,
    ativa: j['ativa'] != false,
    progressoPct: _intOrNull(j['progressoPct']),
  );
}

class PilarDetalhe {
  final Pilar pilar;
  final StatsPilar stats;
  final List<Meta> metas;
  final List<Habilidade> habilidades;
  final List<Tarefa> tarefas;
  final List<({String id, String texto})> topicos;
  final List<VisaoDoPilar> todasVisoes;

  /// Todos os valores (Valores & ID); `ligado` = este pilar os honra.
  final List<({String id, String nome, String? emoji, bool ligado})> valores;

  const PilarDetalhe({
    required this.pilar,
    required this.stats,
    required this.metas,
    required this.habilidades,
    required this.tarefas,
    required this.topicos,
    required this.todasVisoes,
    this.valores = const [],
  });

  List<VisaoDoPilar> get visoesConectadas => todasVisoes.where((v) => v.pillarId == pilar.id).toList();

  factory PilarDetalhe.fromJson(Map<String, dynamic> j) {
    List<T> list<T>(String key, T Function(Map<String, dynamic>) f) =>
        ((j[key] as List?) ?? const []).map((e) => f(_map(e))).toList();
    return PilarDetalhe(
      pilar: Pilar.fromJson(_map(j['pilar'])),
      stats: StatsPilar.fromJson(_map(j['stats'])),
      metas: list('metas', Meta.fromJson),
      habilidades: list('habilidades', Habilidade.fromJson),
      tarefas: list('tarefas', Tarefa.fromJson),
      topicos: list('topicos', (m) => (id: m['_id'] as String, texto: (m['texto'] as String?) ?? '')),
      todasVisoes: list('visoes', VisaoDoPilar.fromJson),
      valores: list(
        'valores',
        (m) => (
          id: m['_id'] as String,
          nome: (m['nome'] as String?) ?? '',
          emoji: m['emoji'] as String?,
          ligado: m['ligado'] == true,
        ),
      ),
    );
  }
}

// ── Equilíbrio da vida ────────────────────────────────────────────────────────

class DistribuicaoTempo {
  final String pillarId;
  final String titulo;
  final String? icone;
  final int minutos;
  final int? alvo;
  final int pctReal;
  final int? pctAlvo;

  const DistribuicaoTempo({
    required this.pillarId,
    required this.titulo,
    required this.icone,
    required this.minutos,
    required this.alvo,
    required this.pctReal,
    required this.pctAlvo,
  });

  factory DistribuicaoTempo.fromJson(Map<String, dynamic> j) => DistribuicaoTempo(
    pillarId: j['pillarId'] as String,
    titulo: (j['titulo'] as String?) ?? '',
    icone: j['icone'] as String?,
    minutos: _int(j['minutos']),
    alvo: _intOrNull(j['alvo']),
    pctReal: _int(j['pctReal']),
    pctAlvo: _intOrNull(j['pctAlvo']),
  );
}

/// Equilíbrio entre os pilares: média e pilar mais fraco pesam igual (a média sozinha esconde desequilíbrio).
class VidaEquilibrio {
  final int indice;
  final int media;
  final int menor;
  final int dispersao;
  final String status;
  final ({String id, String titulo, String? icone})? pilarMaisFraco;
  final String? acaoSugerida;
  final int totalMinutosSemana;
  final int? totalAlvoSemana;
  final List<DistribuicaoTempo> distribuicao;

  const VidaEquilibrio({
    required this.indice,
    required this.media,
    required this.menor,
    required this.dispersao,
    required this.status,
    required this.pilarMaisFraco,
    required this.acaoSugerida,
    required this.totalMinutosSemana,
    required this.totalAlvoSemana,
    required this.distribuicao,
  });

  factory VidaEquilibrio.fromJson(Map<String, dynamic> j) {
    final f = j['pilarMaisFraco'] is Map ? _map(j['pilarMaisFraco']) : null;
    return VidaEquilibrio(
      indice: _int(j['indice']),
      media: _int(j['media']),
      menor: _int(j['menor']),
      dispersao: _int(j['dispersao']),
      status: (j['status'] as String?) ?? '',
      pilarMaisFraco: f == null
          ? null
          : (id: f['_id'] as String, titulo: (f['titulo'] as String?) ?? '', icone: f['icone'] as String?),
      acaoSugerida: j['acaoSugerida'] as String?,
      totalMinutosSemana: _int(j['totalMinutosSemana']),
      totalAlvoSemana: _intOrNull(j['totalAlvoSemana']),
      distribuicao: ((j['distribuicao'] as List?) ?? const []).map((e) => DistribuicaoTempo.fromJson(_map(e))).toList(),
    );
  }
}

class PilaresDados {
  final List<PilarResumo> pilares;
  final VidaEquilibrio? vida;
  final int habitosSemPilar;

  /// Ex.: "cuide de você primeiro", pilares sem força interna.
  final List<String> alertas;
  const PilaresDados(this.pilares, this.vida, this.habitosSemPilar, [this.alertas = const []]);

  factory PilaresDados.fromJson(Map<String, dynamic> j) => PilaresDados(
    ((j['pilares'] as List?) ?? const []).map((e) => PilarResumo.fromJson(_map(e))).toList(),
    j['vida'] is Map ? VidaEquilibrio.fromJson(_map(j['vida'])) : null,
    _int(j['habitosSemPilar']),
    [for (final a in (j['alertas'] as List?) ?? const []) a.toString()],
  );
}
