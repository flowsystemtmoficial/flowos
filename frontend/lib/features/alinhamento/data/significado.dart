/// Horizonte 6 · Os 3 Pilares da Vida Significativa: força interna de cada pilar, semana/dia/vida ideal.
/// Calculado em `alinhamento_significado_routes.js`.
library;

int _int(dynamic v) => v == null ? 0 : (v as num).toInt();
int? _intN(dynamic v) => v == null ? null : (v as num).toInt();
Map<String, dynamic> _map(dynamic v) => Map<String, dynamic>.from((v as Map?) ?? const {});
List<Map<String, dynamic>> _lista(dynamic v) => [for (final e in (v as List?) ?? const []) _map(e)];
List<String> _strs(dynamic v) => [for (final e in (v as List?) ?? const []) e.toString()];

/// As 3 motivações intrínsecas que cada pilar alimenta.
enum ForcaPilar {
  autonomia(
    'autonomia',
    'Autonomia',
    '💪',
    'Bem-estar 🥰',
    'Tomar suas próprias decisões, desenhar o dia, a semana e a vida ideal e viver pelos seus valores. Cuide de você primeiro.',
  ),
  competencia(
    'competencia',
    'Competência',
    '🧠',
    'Desenvolvimento Pessoal 🧠',
    'Aprendizado contínuo e prática consistente de habilidades — a cura para a sensação de incapacidade que gera procrastinação.',
  ),
  pertencimento(
    'pertencimento',
    'Legado e Pertencimento',
    '👥',
    'Carreira 💼',
    'Passamos mais da metade do dia no trabalho: ele impacta diretamente a vida das pessoas do seu ecossistema.',
  );

  final String api;
  final String label;
  final String emoji;
  final String pilar;
  final String explicacao;
  const ForcaPilar(this.api, this.label, this.emoji, this.pilar, this.explicacao);

  static ForcaPilar? fromApi(String? v) {
    for (final f in values) {
      if (f.api == v) return f;
    }
    return null;
  }
}

const kDiasSemanaIdeal = ['Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb', 'Dom'];
const kBlocosIdeal = [('manha', 'Manhã', '🌅'), ('tarde', 'Tarde', '☀️'), ('noite', 'Noite', '🌙')];

class SlotIdeal {
  final int dow;
  final String bloco;
  final String? pillarId;
  final String? atividade;
  final int? minutos;
  const SlotIdeal(this.dow, this.bloco, this.pillarId, this.atividade, this.minutos);

  factory SlotIdeal.fromJson(Map<String, dynamic> j) => SlotIdeal(
    _int(j['dow']),
    (j['bloco'] as String?) ?? 'manha',
    j['pillarId'] as String?,
    j['atividade'] as String?,
    _intN(j['minutos']),
  );
}

typedef PilarRef = ({String id, String titulo, String? icone, ForcaPilar? forca});
typedef ComparacaoIdeal = ({
  String id,
  String titulo,
  String? icone,
  ForcaPilar? forca,
  int idealMin,
  int realMin,
  int? pct,
});

class SemanaIdeal {
  final List<SlotIdeal> slots;
  final String? diaIdeal;
  final String? vidaIdeal;
  final List<PilarRef> pilares;
  final List<ComparacaoIdeal> comparacao;
  final List<String> alertas;

  const SemanaIdeal(this.slots, this.diaIdeal, this.vidaIdeal, this.pilares, this.comparacao, this.alertas);

  SlotIdeal? slot(int dow, String bloco) {
    for (final s in slots) {
      if (s.dow == dow && s.bloco == bloco) return s;
    }
    return null;
  }

  PilarRef? pilar(String? id) {
    for (final p in pilares) {
      if (p.id == id) return p;
    }
    return null;
  }

  factory SemanaIdeal.fromJson(Map<String, dynamic> j) => SemanaIdeal(
    _lista(j['slots']).map(SlotIdeal.fromJson).toList(),
    j['diaIdeal'] as String?,
    j['vidaIdeal'] as String?,
    [
      for (final p in _lista(j['pilares']))
        (
          id: p['_id'] as String,
          titulo: (p['titulo'] as String?) ?? '',
          icone: p['icone'] as String?,
          forca: ForcaPilar.fromApi(p['forca'] as String?),
        ),
    ],
    [
      for (final c in _lista(j['comparacao']))
        (
          id: c['_id'] as String,
          titulo: (c['titulo'] as String?) ?? '',
          icone: c['icone'] as String?,
          forca: ForcaPilar.fromApi(c['forca'] as String?),
          idealMin: _int(c['idealMin']),
          realMin: _int(c['realMin']),
          pct: _intN(c['pct']),
        ),
    ],
    _strs(j['alertas']),
  );
}

class PilarSignificado {
  final ForcaPilar? forca;
  final int? forcaScore;
  final int forcaSequencia;
  final String? recomendacao;
  // Bem-estar
  final int semanaIdealMin;
  final int semanaIdealBlocos;
  final String? diaIdeal;
  final String? vidaIdeal;
  // Desenvolvimento Pessoal
  final List<({String id, String nome, String status, double horas})> habilidades;
  final List<({String id, String titulo, String? habilidade})> travadasCapacidade;
  // Carreira
  final List<({String id, String descricao, String? tribo})> contribuicoes;
  final List<String> tribos;
  final List<({String id, String titulo, String? icone, String? paraQuem})> projetosImpacto;
  final int? carreiraAlinhada;
  final String? carreiraAlerta;

  const PilarSignificado({
    required this.forca,
    required this.forcaScore,
    required this.forcaSequencia,
    required this.recomendacao,
    required this.semanaIdealMin,
    required this.semanaIdealBlocos,
    required this.diaIdeal,
    required this.vidaIdeal,
    required this.habilidades,
    required this.travadasCapacidade,
    required this.contribuicoes,
    required this.tribos,
    required this.projetosImpacto,
    required this.carreiraAlinhada,
    required this.carreiraAlerta,
  });

  factory PilarSignificado.fromJson(Map<String, dynamic> j) => PilarSignificado(
    forca: ForcaPilar.fromApi(j['forca'] as String?),
    forcaScore: _intN(j['forcaScore']),
    forcaSequencia: _int(j['forcaSequencia']),
    recomendacao: j['recomendacao'] as String?,
    semanaIdealMin: _int(j['semanaIdealMin']),
    semanaIdealBlocos: _int(j['semanaIdealBlocos']),
    diaIdeal: j['diaIdeal'] as String?,
    vidaIdeal: j['vidaIdeal'] as String?,
    habilidades: [
      for (final h in _lista(j['habilidades']))
        (
          id: h['_id'] as String,
          nome: (h['nome'] as String?) ?? '',
          status: (h['status'] as String?) ?? 'ativa',
          horas: ((h['horas'] as num?) ?? 0).toDouble(),
        ),
    ],
    travadasCapacidade: [
      for (final t in _lista(j['travadasCapacidade']))
        (id: t['_id'] as String, titulo: (t['titulo'] as String?) ?? '', habilidade: t['habilidade'] as String?),
    ],
    contribuicoes: [
      for (final c in _lista(j['contribuicoes']))
        (id: c['_id'] as String, descricao: (c['descricao'] as String?) ?? '', tribo: c['tribo'] as String?),
    ],
    tribos: _strs(j['tribos']),
    projetosImpacto: [
      for (final p in _lista(j['projetosImpacto']))
        (
          id: p['_id'] as String,
          titulo: (p['titulo'] as String?) ?? '',
          icone: p['icone'] as String?,
          paraQuem: p['paraQuem'] as String?,
        ),
    ],
    carreiraAlinhada: _intN(j['carreiraAlinhada']),
    carreiraAlerta: j['carreiraAlerta'] as String?,
  );
}
