/// Santuário do Sono: análise estratégica (score, dívida, padrão semanal, correlações).
/// Backend: `alinhamento:sonoEstrategico` em `alinhamento_sono_estrategico.js`.
library;

int _int(dynamic v) => v == null ? 0 : (v as num).toInt();
int? _intN(dynamic v) => v == null ? null : (v as num).toInt();
double? _dblN(dynamic v) => v == null ? null : (v as num).toDouble();
Map<String, dynamic> _map(dynamic v) => Map<String, dynamic>.from((v as Map?) ?? const {});
List<Map<String, dynamic>> _lista(dynamic v) => [for (final e in (v as List?) ?? const []) _map(e)];
DateTime? _date(dynamic v) => v == null ? null : DateTime.tryParse(v as String);

/// "HH:MM" → minutos desde 00:00 (null se inválido).
int? minutosDeHora(String? h) {
  if (h == null || !h.contains(':')) return null;
  final p = h.split(':');
  final a = int.tryParse(p[0]);
  final b = int.tryParse(p[1]);
  if (a == null || b == null) return null;
  return a * 60 + b;
}

class NoiteEstrategica {
  final DateTime? dia;
  final String diaSemana;
  final double horas;
  final double? ciclos;
  final String status;
  final String? dormi;
  final String? acordei;
  final String? observacoes;
  final double mediaMovel;
  final double divida;
  final int? scoreDia;

  const NoiteEstrategica({
    required this.dia,
    required this.diaSemana,
    required this.horas,
    required this.ciclos,
    required this.status,
    required this.dormi,
    required this.acordei,
    required this.observacoes,
    required this.mediaMovel,
    required this.divida,
    required this.scoreDia,
  });

  factory NoiteEstrategica.fromJson(Map<String, dynamic> j) => NoiteEstrategica(
    dia: _date(j['dia']),
    diaSemana: (j['diaSemana'] as String?) ?? '',
    horas: _dblN(j['horas']) ?? 0,
    ciclos: _dblN(j['ciclos']),
    status: (j['status'] as String?) ?? '⚪',
    dormi: j['dormi'] as String?,
    acordei: j['acordei'] as String?,
    observacoes: j['observacoes'] as String?,
    mediaMovel: _dblN(j['mediaMovel']) ?? 0,
    divida: _dblN(j['divida']) ?? 0,
    scoreDia: _intN(j['scoreDia']),
  );
}

class DiaHeat {
  final DateTime? dia;
  final String diaSemana;
  final double? horas;
  const DiaHeat({required this.dia, required this.diaSemana, required this.horas});
}

class MediaSemanal {
  final String diaSemana;
  final double? media;
  final int noites;
  const MediaSemanal({required this.diaSemana, required this.media, required this.noites});
}

class FaixaCiclos {
  final String rotulo;
  final int noites;
  const FaixaCiclos({required this.rotulo, required this.noites});
}

class GrupoSono {
  final int n;
  final int? scoreDia;
  final int? produtivoMin;
  final int? pctTreino;
  final double? aguaL;
  const GrupoSono({required this.n, this.scoreDia, this.produtivoMin, this.pctTreino, this.aguaL});

  factory GrupoSono.fromJson(Map<String, dynamic> j) => GrupoSono(
    n: _int(j['n']),
    scoreDia: _intN(j['scoreDia']),
    produtivoMin: _intN(j['produtivoMin']),
    pctTreino: _intN(j['pctTreino']),
    aguaL: _dblN(j['aguaL']),
  );
}

class SonoEstrategico {
  final int periodo;
  final double metaHoras;
  final int? score;
  final String scoreRotulo;
  final double? media7;
  final double? mediaPeriodo;
  final double? ciclosMedio;
  final int? pctNaMeta;
  final String? horaDormirMedia;
  final String? horaAcordarMedia;
  final int? regularidadeMin;
  final int noitesRegistradas;
  final double dividaSemana;
  final double dividaTotal;
  final String? deitarIdeal;
  final int ciclosAlvo;
  final List<NoiteEstrategica> serie;
  final List<DiaHeat> heatmap;
  final List<MediaSemanal> semanal;
  final List<FaixaCiclos> ciclosHist;
  final GrupoSono noitesBoas;
  final GrupoSono noitesRuins;
  final List<String> insights;
  final List<String> alertas;

  const SonoEstrategico({
    required this.periodo,
    required this.metaHoras,
    required this.score,
    required this.scoreRotulo,
    required this.media7,
    required this.mediaPeriodo,
    required this.ciclosMedio,
    required this.pctNaMeta,
    required this.horaDormirMedia,
    required this.horaAcordarMedia,
    required this.regularidadeMin,
    required this.noitesRegistradas,
    required this.dividaSemana,
    required this.dividaTotal,
    required this.deitarIdeal,
    required this.ciclosAlvo,
    required this.serie,
    required this.heatmap,
    required this.semanal,
    required this.ciclosHist,
    required this.noitesBoas,
    required this.noitesRuins,
    required this.insights,
    required this.alertas,
  });

  factory SonoEstrategico.fromJson(Map<String, dynamic> j) {
    final c = _map(j['correlacao']);
    return SonoEstrategico(
      periodo: _int(j['periodo']),
      metaHoras: _dblN(j['metaHoras']) ?? 8,
      score: _intN(j['score']),
      scoreRotulo: (j['scoreRotulo'] as String?) ?? 'Sem dados',
      media7: _dblN(j['media7']),
      mediaPeriodo: _dblN(j['mediaPeriodo']),
      ciclosMedio: _dblN(j['ciclosMedio']),
      pctNaMeta: _intN(j['pctNaMeta']),
      horaDormirMedia: j['horaDormirMedia'] as String?,
      horaAcordarMedia: j['horaAcordarMedia'] as String?,
      regularidadeMin: _intN(j['regularidadeMin']),
      noitesRegistradas: _int(j['noitesRegistradas']),
      dividaSemana: _dblN(j['dividaSemana']) ?? 0,
      dividaTotal: _dblN(j['dividaTotal']) ?? 0,
      deitarIdeal: j['deitarIdeal'] as String?,
      ciclosAlvo: _int(j['ciclosAlvo']),
      serie: _lista(j['serie']).map(NoiteEstrategica.fromJson).toList(),
      heatmap: [
        for (final h in _lista(j['heatmap']))
          DiaHeat(dia: _date(h['dia']), diaSemana: (h['diaSemana'] as String?) ?? '', horas: _dblN(h['horas'])),
      ],
      semanal: [
        for (final s in _lista(j['semanal']))
          MediaSemanal(
            diaSemana: (s['diaSemana'] as String?) ?? '',
            media: _dblN(s['media']),
            noites: _int(s['noites']),
          ),
      ],
      ciclosHist: [
        for (final f in _lista(j['ciclosHist']))
          FaixaCiclos(rotulo: (f['rotulo'] as String?) ?? '', noites: _int(f['noites'])),
      ],
      noitesBoas: GrupoSono.fromJson(_map(c['bom'])),
      noitesRuins: GrupoSono.fromJson(_map(c['ruim'])),
      insights: [for (final e in (c['insights'] as List?) ?? const []) e.toString()],
      alertas: [for (final e in (j['alertas'] as List?) ?? const []) e.toString()],
    );
  }
}
