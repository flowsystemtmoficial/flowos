/// Corridas: treinos com pace, RP, esforço e intervalado. Backend: `alinhamento_corridas_routes.js`.
library;

int? _intN(dynamic v) => v == null ? null : (v as num).toInt();
double? _dblN(dynamic v) => v == null ? null : (v as num).toDouble();
Map<String, dynamic> _map(dynamic v) => Map<String, dynamic>.from((v as Map?) ?? const {});
List<Map<String, dynamic>> _lista(dynamic v) => [for (final e in (v as List?) ?? const []) _map(e)];
DateTime? _date(dynamic v) => v == null ? null : DateTime.tryParse(v as String);

const kTiposCorrida = [
  ('leve', 'Leve', '🙂'),
  ('rodagem', 'Rodagem', '🏃'),
  ('longao', 'Longão', '🛣️'),
  ('tempo_run', 'Tempo run', '⏱️'),
  ('intervalado', 'Intervalado / tiros', '⚡'),
  ('fartlek', 'Fartlek', '🔀'),
  ('regenerativo', 'Regenerativo', '🧘'),
  ('subida', 'Subida', '⛰️'),
  ('prova', 'Prova', '🏅'),
  ('esteira', 'Esteira', '🏋️'),
];

const kPeriodos = [
  ('madrugada', 'Madrugada', '🌌'),
  ('manha', 'Manhã', '🌅'),
  ('tarde', 'Tarde', '☀️'),
  ('noite', 'Noite', '🌙'),
];

String rotuloCorrida(List<(String, String, String)> l, String? api) {
  for (final x in l) {
    if (x.$1 == api) return '${x.$3} ${x.$2}';
  }
  return api ?? '—';
}

class Corrida {
  final String id;
  final DateTime dia;
  final String tipo;
  final String? periodo;
  final double? tempoMin;
  final double? distanciaKm;
  final int? velocidade;
  final String? notas;
  final int? esforcoFisico;
  final int? esforcoMental;
  final String? descanso;
  final int? distanciaTiroM;
  final int? numeroTiros;

  // Calculados
  final String? paceFmt;
  final double? kmh;
  final bool rp;
  final List<String> recordes;
  final String runStatus;
  final String statusEsforco;
  final double? totalTirosKm;
  final String? statusIntervalado;

  const Corrida({
    required this.id,
    required this.dia,
    required this.tipo,
    this.periodo,
    this.tempoMin,
    this.distanciaKm,
    this.velocidade,
    this.notas,
    this.esforcoFisico,
    this.esforcoMental,
    this.descanso,
    this.distanciaTiroM,
    this.numeroTiros,
    this.paceFmt,
    this.kmh,
    this.rp = false,
    this.recordes = const [],
    this.runStatus = '⚪',
    this.statusEsforco = '⚪',
    this.totalTirosKm,
    this.statusIntervalado,
  });

  factory Corrida.fromJson(Map<String, dynamic> j) => Corrida(
    id: j['_id'] as String,
    dia: _date(j['dia']) ?? DateTime.now(),
    tipo: (j['tipo'] as String?) ?? 'rodagem',
    periodo: j['periodo'] as String?,
    tempoMin: _dblN(j['tempoMin']),
    distanciaKm: _dblN(j['distanciaKm']),
    velocidade: _intN(j['velocidade']),
    notas: j['notas'] as String?,
    esforcoFisico: _intN(j['esforcoFisico']),
    esforcoMental: _intN(j['esforcoMental']),
    descanso: j['descanso'] as String?,
    distanciaTiroM: _intN(j['distanciaTiroM']),
    numeroTiros: _intN(j['numeroTiros']),
    paceFmt: j['paceFmt'] as String?,
    kmh: _dblN(j['kmh']),
    rp: j['rp'] == true,
    recordes: [for (final r in (j['recordes'] as List?) ?? const []) r.toString()],
    runStatus: (j['runStatus'] as String?) ?? '⚪',
    statusEsforco: (j['statusEsforco'] as String?) ?? '⚪',
    totalTirosKm: _dblN(j['totalTirosKm']),
    statusIntervalado: j['statusIntervalado'] as String?,
  );
}

class Corridas {
  final List<Corrida> corridas;
  final int total;
  final double kmTotal;
  final double kmSemana;
  final double kmMes;
  final int corridasSemana;
  final String? paceMedio30;
  final ({double distanciaKm, DateTime? dia, String id})? maisLonga;
  final List<({String faixa, String? pace, double? tempoMin, double? distanciaKm, DateTime? dia, String id})> recordes;

  const Corridas({
    required this.corridas,
    required this.total,
    required this.kmTotal,
    required this.kmSemana,
    required this.kmMes,
    required this.corridasSemana,
    required this.paceMedio30,
    required this.maisLonga,
    required this.recordes,
  });

  factory Corridas.fromJson(Map<String, dynamic> j) {
    final r = _map(j['resumo']);
    final ml = r['maisLonga'] is Map ? _map(r['maisLonga']) : null;
    return Corridas(
      corridas: _lista(j['corridas']).map(Corrida.fromJson).toList(),
      total: _intN(r['total']) ?? 0,
      kmTotal: _dblN(r['kmTotal']) ?? 0,
      kmSemana: _dblN(r['kmSemana']) ?? 0,
      kmMes: _dblN(r['kmMes']) ?? 0,
      corridasSemana: _intN(r['corridasSemana']) ?? 0,
      paceMedio30: r['paceMedio30'] as String?,
      maisLonga: ml == null
          ? null
          : (distanciaKm: _dblN(ml['distanciaKm']) ?? 0, dia: _date(ml['dia']), id: (ml['_id'] as String?) ?? ''),
      recordes: [
        for (final x in _lista(r['recordes']))
          (
            faixa: (x['faixa'] as String?) ?? '',
            pace: x['pace'] as String?,
            tempoMin: _dblN(x['tempoMin']),
            distanciaKm: _dblN(x['distanciaKm']),
            dia: _date(x['dia']),
            id: (x['_id'] as String?) ?? '',
          ),
      ],
    );
  }
}
