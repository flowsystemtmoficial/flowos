/// Dias do Ciclo: registro diário dentro do ciclo de 12 semanas. Os campos editáveis ficam em [DiaCiclo.campos];
/// status, scores, sono, água, tempos e vida do avatar vêm calculados de `alinhamento_dias_routes.js`.
library;

int? _intN(dynamic v) => v == null ? null : (v as num).toInt();
int _int(dynamic v) => v == null ? 0 : (v as num).toInt();
double? _dblN(dynamic v) => v == null ? null : (v as num).toDouble();
Map<String, dynamic> _map(dynamic v) => Map<String, dynamic>.from((v as Map?) ?? const {});
List<Map<String, dynamic>> _lista(dynamic v) => [for (final e in (v as List?) ?? const []) _map(e)];
DateTime? _date(dynamic v) => v == null ? null : DateTime.tryParse(v as String);

/// Como eu me sinto (1–5).
const kComoMeSinto = [
  (1, '😞', 'Péssimo'),
  (2, '😕', 'Mal'),
  (3, '😐', 'Ok'),
  (4, '🙂', 'Bem'),
  (5, '🤩', 'Excelente'),
];

const kTiposRevisao = [('diaria', 'Diária'), ('semanal', 'Semanal'), ('mensal', 'Mensal'), ('ciclo', 'Do ciclo')];

/// Campos editáveis do dia (chaves da API).
const kCamposTextoDia = [
  'mindset',
  'focoSemana',
  'observacoesSono',
  'sonho',
  'treinos',
  'conquistaDia',
  'gratidao',
  'revisao',
  'notasMausHabitos',
];

class MauHabitoDia {
  final String id;
  final String titulo;
  final String? gatilhoRecaida;
  final String? comoEvitar;
  final bool resistido;
  final int streakLimpo;
  final int totalDiasLimpos;

  const MauHabitoDia({
    required this.id,
    required this.titulo,
    this.gatilhoRecaida,
    this.comoEvitar,
    required this.resistido,
    required this.streakLimpo,
    this.totalDiasLimpos = 0,
  });

  factory MauHabitoDia.fromJson(Map<String, dynamic> j) => MauHabitoDia(
    id: ((j['_id'] ?? j['id']) as String?) ?? '',
    titulo: (j['titulo'] as String?) ?? '',
    gatilhoRecaida: j['gatilhoRecaida'] as String?,
    comoEvitar: j['comoEvitar'] as String?,
    resistido: j['resistido'] == true,
    streakLimpo: _int(j['streakLimpo']),
    totalDiasLimpos: _int(j['totalDiasLimpos']),
  );
}

class MetasDia {
  final double metaAguaL;
  final int garrafaMl;
  final int metaKcal;
  final double metaSonoH;
  final int metaProdutivoMin;
  const MetasDia(this.metaAguaL, this.garrafaMl, this.metaKcal, this.metaSonoH, this.metaProdutivoMin);

  factory MetasDia.fromJson(Map<String, dynamic> j) => MetasDia(
    _dblN(j['metaAguaL']) ?? 3,
    _intN(j['garrafaMl']) ?? 500,
    _intN(j['metaKcal']) ?? 2200,
    _dblN(j['metaSonoH']) ?? 8,
    _intN(j['metaProdutivoMin']) ?? 240,
  );
}

class DiaCiclo {
  /// Campos editáveis crus (como vieram da API).
  final Map<String, dynamic> campos;
  final DateTime dia;
  final String diaSemana;
  final int? semana;
  final String? cicloId;
  final String? cicloTitulo;
  final bool registrado;

  // Calculados
  final int? minutosSono;
  final double? horasSono;
  final double? ciclosSono;
  final String statusSono;
  final double? litros;
  final String statusAgua;
  final String statusKcal;
  final bool meditar;
  final Map<String, bool> rituais;
  final int habitosProgramados;
  final int habitosFeitos;
  final int tarefasFeitas;
  final int vitaisFeitas;
  final String statusDisciplinaHabitos;
  final int scoreAcao;
  final int tempoProdutivo;
  final int tempoProdutivoAuto;
  final String statusTempoProdutivo;
  final int tempoTotal;
  final String statusSaude;
  final int? scoreDia;
  final int? vidaAvatar;

  // Só no getDia
  final String? focoSemanaSugerido;
  final List<({String id, String titulo, String tipo, DateTime? data})> conquistas;

  /// Diário de Gratidão: as gratidões e quais estão conectadas a este dia.
  final List<({String id, String titulo, String? icone, bool marcado, List<String> fotos})> gratidoes;

  /// Refeições & Receitas (conexão): o que comi neste dia e o que isso soma.
  final List<({String id, String nome, String? icone, bool saudavel, double? kcal, bool marcado})> refeicoesDia;
  final ({int n, int saudaveis, int kcal})? refeicoesAuto;

  /// Corridas do dia (preenchem o treino quando ele não foi informado).
  final ({int n, int minutos, double km})? corridasDia;

  /// Maus Hábitos / Anti-Hábitos do dia (resistido no dia e streak).
  final List<MauHabitoDia> mausHabitosDia;
  final String? notasMausHabitos;
  final MetasDia? metas;
  final DateTime? hoje;

  const DiaCiclo({
    required this.campos,
    required this.dia,
    required this.diaSemana,
    required this.semana,
    required this.cicloId,
    required this.cicloTitulo,
    required this.registrado,
    required this.minutosSono,
    required this.horasSono,
    required this.ciclosSono,
    required this.statusSono,
    required this.litros,
    required this.statusAgua,
    required this.statusKcal,
    required this.meditar,
    required this.rituais,
    required this.habitosProgramados,
    required this.habitosFeitos,
    required this.tarefasFeitas,
    required this.vitaisFeitas,
    required this.statusDisciplinaHabitos,
    required this.scoreAcao,
    required this.tempoProdutivo,
    required this.tempoProdutivoAuto,
    required this.statusTempoProdutivo,
    required this.tempoTotal,
    required this.statusSaude,
    required this.scoreDia,
    required this.vidaAvatar,
    this.focoSemanaSugerido,
    this.conquistas = const [],
    this.gratidoes = const [],
    this.refeicoesDia = const [],
    this.refeicoesAuto,
    this.corridasDia,
    this.mausHabitosDia = const [],
    this.notasMausHabitos,
    this.metas,
    this.hoje,
  });

  int? intDe(String k) => _intN(campos[k]);
  bool? boolDe(String k) => campos[k] as bool?;
  String? textoDe(String k) => campos[k] as String?;

  factory DiaCiclo.fromJson(Map<String, dynamic> j) => DiaCiclo(
    campos: j,
    dia: _date(j['dia']) ?? DateTime.now(),
    diaSemana: (j['diaSemana'] as String?) ?? '',
    semana: _intN(j['semana']),
    cicloId: j['cicloId'] as String?,
    cicloTitulo: j['cicloTitulo'] as String?,
    registrado: j['registrado'] == true,
    minutosSono: _intN(j['minutosSono']),
    horasSono: _dblN(j['horasSono']),
    ciclosSono: _dblN(j['ciclosSono']),
    statusSono: (j['statusSono'] as String?) ?? '⚪',
    litros: _dblN(j['litros']),
    statusAgua: (j['statusAgua'] as String?) ?? '⚪',
    statusKcal: (j['statusKcal'] as String?) ?? '⚪',
    meditar: j['meditar'] == true,
    rituais: {for (final e in _map(j['rituais']).entries) e.key: e.value == true},
    habitosProgramados: _int(j['habitosProgramados']),
    habitosFeitos: _int(j['habitosFeitos']),
    tarefasFeitas: _int(j['tarefasFeitas']),
    vitaisFeitas: _int(j['vitaisFeitas']),
    statusDisciplinaHabitos: (j['statusDisciplinaHabitos'] as String?) ?? '⚪',
    scoreAcao: _int(j['scoreAcao']),
    tempoProdutivo: _int(j['tempoProdutivo']),
    tempoProdutivoAuto: _int(j['tempoProdutivoAuto']),
    statusTempoProdutivo: (j['statusTempoProdutivo'] as String?) ?? '⚪',
    tempoTotal: _int(j['tempoTotal']),
    statusSaude: (j['statusSaude'] as String?) ?? '⚪',
    scoreDia: _intN(j['scoreDia']),
    vidaAvatar: _intN(j['vidaAvatar']),
    focoSemanaSugerido: j['focoSemanaSugerido'] as String?,
    refeicoesDia: [
      for (final r in _lista(j['refeicoesDia']))
        (
          id: r['_id'] as String,
          nome: (r['nome'] as String?) ?? '',
          icone: r['icone'] as String?,
          saudavel: r['saudavel'] == true,
          kcal: _dblN(r['kcal']),
          marcado: r['marcado'] == true,
        ),
    ],
    refeicoesAuto: j['refeicoesAuto'] is Map
        ? (
            n: _int(_map(j['refeicoesAuto'])['n']),
            saudaveis: _int(_map(j['refeicoesAuto'])['saudaveis']),
            kcal: _int(_map(j['refeicoesAuto'])['kcal']),
          )
        : null,
    corridasDia: j['corridasDia'] is Map
        ? (
            n: _int(_map(j['corridasDia'])['n']),
            minutos: _int(_map(j['corridasDia'])['minutos']),
            km: _dblN(_map(j['corridasDia'])['km']) ?? 0,
          )
        : null,
    gratidoes: [
      for (final g in _lista(j['gratidoes']))
        (
          id: g['_id'] as String,
          titulo: (g['titulo'] as String?) ?? '',
          icone: g['icone'] as String?,
          marcado: g['marcado'] == true,
          fotos: [for (final f in (g['fotos'] as List?) ?? const []) f.toString()],
        ),
    ],
    conquistas: [
      for (final c in _lista(j['conquistas']))
        (
          id: c['_id'] as String,
          titulo: (c['titulo'] as String?) ?? '',
          tipo: (c['tipo'] as String?) ?? 'conquista',
          data: _date(c['data']),
        ),
    ],
    metas: j['metas'] is Map ? MetasDia.fromJson(_map(j['metas'])) : null,
    mausHabitosDia: [
      for (final m in _lista(j['mausHabitosDia'])) MauHabitoDia.fromJson(m),
    ],
    notasMausHabitos: (j['notasMausHabitos'] ?? j['notas_maus_habitos']) as String?,
    hoje: _date(j['hoje']),
  );
}

typedef SemanaDias = ({
  int? semana,
  int registrados,
  double? scoreDia,
  double? scoreAcao,
  double? horasSono,
  double? litros,
  double? tempoProdutivo,
  String? foco,
});

class DiasCiclo {
  final ({String id, String titulo, DateTime? inicio, DateTime? fim})? ciclo;
  final MetasDia metas;
  final List<DiaCiclo> dias;
  final List<SemanaDias> semanas;
  const DiasCiclo(this.ciclo, this.metas, this.dias, this.semanas);

  factory DiasCiclo.fromJson(Map<String, dynamic> j) {
    final c = j['ciclo'] is Map ? _map(j['ciclo']) : null;
    return DiasCiclo(
      c == null
          ? null
          : (
              id: c['_id'] as String,
              titulo: (c['titulo'] as String?) ?? '',
              inicio: _date(c['inicio']),
              fim: _date(c['fim']),
            ),
      MetasDia.fromJson(_map(j['metas'])),
      _lista(j['dias']).map(DiaCiclo.fromJson).toList(),
      [
        for (final s in _lista(j['semanas']))
          (
            semana: _intN(s['semana']),
            registrados: _int(s['registrados']),
            scoreDia: _dblN(s['scoreDia']),
            scoreAcao: _dblN(s['scoreAcao']),
            horasSono: _dblN(s['horasSono']),
            litros: _dblN(s['litros']),
            tempoProdutivo: _dblN(s['tempoProdutivo']),
            foco: s['foco'] as String?,
          ),
      ],
    );
  }
}
