/// Diário de Gratidão: cada gratidão conectada aos Dias em que você agradeceu por ela.
/// Backend: `alinhamento_gratidao_routes.js`.
library;

int _int(dynamic v) => v == null ? 0 : (v as num).toInt();
int? _intN(dynamic v) => v == null ? null : (v as num).toInt();
double? _dblN(dynamic v) => v == null ? null : (v as num).toDouble();
Map<String, dynamic> _map(dynamic v) => Map<String, dynamic>.from((v as Map?) ?? const {});
List<Map<String, dynamic>> _lista(dynamic v) => [for (final e in (v as List?) ?? const []) _map(e)];
DateTime? _date(dynamic v) => v == null ? null : DateTime.tryParse(v as String);

/// Semanas, meses e anos distintos, frequências, última vez, total e status.
class StatsGratidao {
  final int total;
  final int semanas;
  final int meses;
  final int anos;
  final DateTime? primeiraVez;
  final DateTime? ultimaVez;
  final int? diasDesde;

  /// % dos dias desde a primeira vez.
  final int? frequenciaDiaria;

  /// Vezes por semana / mês / ano.
  final double? frequenciaSemanal;
  final double? frequenciaMensal;
  final double? frequenciaAnual;
  final String status;

  const StatsGratidao({
    required this.total,
    required this.semanas,
    required this.meses,
    required this.anos,
    required this.primeiraVez,
    required this.ultimaVez,
    required this.diasDesde,
    required this.frequenciaDiaria,
    required this.frequenciaSemanal,
    required this.frequenciaMensal,
    required this.frequenciaAnual,
    required this.status,
  });

  factory StatsGratidao.fromJson(Map<String, dynamic> j) => StatsGratidao(
    total: _int(j['total']),
    semanas: _int(j['semanas']),
    meses: _int(j['meses']),
    anos: _int(j['anos']),
    primeiraVez: _date(j['primeiraVez']),
    ultimaVez: _date(j['ultimaVez']),
    diasDesde: _intN(j['diasDesde']),
    frequenciaDiaria: _intN(j['frequenciaDiaria']),
    frequenciaSemanal: _dblN(j['frequenciaSemanal']),
    frequenciaMensal: _dblN(j['frequenciaMensal']),
    frequenciaAnual: _dblN(j['frequenciaAnual']),
    status: (j['status'] as String?) ?? '⚪ Nova',
  );
}

class Gratidao {
  final String id;
  final String titulo;
  final String? icone;
  final String? categoria;
  final StatsGratidao stats;
  const Gratidao(this.id, this.titulo, this.icone, this.categoria, this.stats);

  factory Gratidao.fromJson(Map<String, dynamic> j) => Gratidao(
    j['_id'] as String,
    (j['titulo'] as String?) ?? '',
    j['icone'] as String?,
    j['categoria'] as String?,
    StatsGratidao.fromJson(j),
  );
}

class DiarioGratidao {
  final List<Gratidao> itens;
  final Set<String> hoje;
  final StatsGratidao geral;
  const DiarioGratidao(this.itens, this.hoje, this.geral);

  factory DiarioGratidao.fromJson(Map<String, dynamic> j) => DiarioGratidao(
    _lista(j['itens']).map(Gratidao.fromJson).toList(),
    {for (final h in (j['hoje'] as List?) ?? const []) h.toString()},
    StatsGratidao.fromJson(_map(j['geral'])),
  );
}

class GratidaoDetalhe {
  final Gratidao item;
  final List<({DateTime? dia, String? nota})> dias;
  const GratidaoDetalhe(this.item, this.dias);

  factory GratidaoDetalhe.fromJson(Map<String, dynamic> j) => GratidaoDetalhe(Gratidao.fromJson(_map(j['item'])), [
    for (final d in _lista(j['dias'])) (dia: _date(d['dia']), nota: d['nota'] as String?),
  ]);
}
