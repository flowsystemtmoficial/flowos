/// Itens & Cardápio: alimentos (tabela nutricional por porção, lista de compras) e Refeições & Receitas.
/// Backend: `alinhamento_cardapio_routes.js`.
library;

int? _intN(dynamic v) => v == null ? null : (v as num).toInt();
double? _dblN(dynamic v) => v == null ? null : (v as num).toDouble();
Map<String, dynamic> _map(dynamic v) => Map<String, dynamic>.from((v as Map?) ?? const {});
List<Map<String, dynamic>> _lista(dynamic v) => [for (final e in (v as List?) ?? const []) _map(e)];

const kCategoriasItem = [
  ('proteina', 'Proteína', '🍗'),
  ('carboidrato', 'Carboidrato', '🍚'),
  ('gordura', 'Gordura boa', '🥑'),
  ('fruta', 'Fruta', '🍎'),
  ('vegetal', 'Vegetal', '🥦'),
  ('leguminosa', 'Leguminosa', '🫘'),
  ('laticinio', 'Laticínio', '🧀'),
  ('bebida', 'Bebida', '🥤'),
  ('tempero', 'Tempero', '🧂'),
  ('suplemento', 'Suplemento', '💊'),
  ('doce', 'Doce', '🍫'),
  ('outro', 'Outro', '🛒'),
];

const kDietas = [
  ('livre', 'Livre'),
  ('low_carb', 'Low carb'),
  ('cetogenica', 'Cetogênica'),
  ('high_protein', 'High protein'),
  ('vegetariana', 'Vegetariana'),
  ('vegana', 'Vegana'),
  ('sem_gluten', 'Sem glúten'),
  ('sem_lactose', 'Sem lactose'),
  ('detox', 'Detox'),
];

const kTiposRefeicao = [
  ('cafe_manha', 'Café da manhã', '☕'),
  ('lanche_manha', 'Lanche da manhã', '🍌'),
  ('almoco', 'Almoço', '🍽️'),
  ('lanche_tarde', 'Lanche da tarde', '🥪'),
  ('jantar', 'Jantar', '🍲'),
  ('ceia', 'Ceia', '🌙'),
  ('pre_treino', 'Pré-treino', '⚡'),
  ('pos_treino', 'Pós-treino', '💪'),
  ('receita', 'Receita', '📖'),
];

/// Nutrientes: (chave da API, rótulo, unidade).
const kNutrientes = [
  ('kcal', 'Kcal', 'kcal'),
  ('carbs', 'Carbs', 'g'),
  ('proteina', 'Proteína', 'g'),
  ('gordTotais', 'Gord. totais', 'g'),
  ('saturadas', 'Saturadas', 'g'),
  ('trans', 'Trans', 'g'),
  ('fibra', 'Fibra', 'g'),
  ('sodio', 'Sódio', 'mg'),
  ('acucar', 'Açúcar', 'g'),
];

String rotuloDe(List<(String, String, String)> l, String? api) {
  for (final x in l) {
    if (x.$1 == api) return '${x.$3} ${x.$2}';
  }
  return api ?? '—';
}

Map<String, double?> _nutri(Map<String, dynamic> j) => {for (final n in kNutrientes) n.$1: _dblN(j[n.$1])};

class Alimento {
  final String id;
  final String nome;
  final String? icone;
  final bool emFalta;
  final List<String> dieta;
  final String? categoria;
  final String? qtdComprar;
  final String? porcao;
  final Map<String, double?> nutrientes;
  final String? beneficios;
  final List<({String id, String nome, String? icone})> refeicoes;

  const Alimento({
    required this.id,
    required this.nome,
    this.icone,
    this.emFalta = false,
    this.dieta = const [],
    this.categoria,
    this.qtdComprar,
    this.porcao,
    this.nutrientes = const {},
    this.beneficios,
    this.refeicoes = const [],
  });

  String get emoji => icone ?? rotuloDe(kCategoriasItem, categoria).split(' ').first;

  factory Alimento.fromJson(Map<String, dynamic> j) => Alimento(
    id: j['_id'] as String,
    nome: (j['nome'] as String?) ?? '',
    icone: j['icone'] as String?,
    emFalta: j['emFalta'] == true,
    dieta: [for (final d in (j['dieta'] as List?) ?? const []) d.toString()],
    categoria: j['categoria'] as String?,
    qtdComprar: j['qtdComprar'] as String?,
    porcao: j['porcao'] as String?,
    nutrientes: _nutri(j),
    beneficios: j['beneficios'] as String?,
    refeicoes: [
      for (final r in _lista(j['refeicoes']))
        (id: r['_id'] as String, nome: (r['nome'] as String?) ?? '', icone: r['icone'] as String?),
    ],
  );
}

class Alimentos {
  final List<Alimento> itens;
  final int emFalta;
  const Alimentos(this.itens, this.emFalta);

  factory Alimentos.fromJson(Map<String, dynamic> j) =>
      Alimentos(_lista(j['itens']).map(Alimento.fromJson).toList(), _intN(_map(j['resumo'])['emFalta']) ?? 0);
}

class ItemRefeicao {
  final String alimentoId;
  final String nome;
  final String? icone;
  final String? porcao;
  final bool emFalta;
  final double porcoes;
  final Map<String, double?> nutrientes;
  const ItemRefeicao(this.alimentoId, this.nome, this.icone, this.porcao, this.emFalta, this.porcoes, this.nutrientes);

  factory ItemRefeicao.fromJson(Map<String, dynamic> j) => ItemRefeicao(
    j['alimentoId'] as String,
    (j['nome'] as String?) ?? '',
    j['icone'] as String?,
    j['porcao'] as String?,
    j['emFalta'] == true,
    _dblN(j['porcoes']) ?? 1,
    _nutri(j),
  );
}

class Refeicao {
  final String id;
  final String nome;
  final String? icone;
  final String tipo;
  final String? preparo;
  final int? tempoMin;
  final int porcoesRende;
  final List<ItemRefeicao> itens;
  final Map<String, double?> totais;
  final Map<String, double?>? porPorcao;
  final List<String> emFalta;
  final ({int carbs, int proteina, int gordura})? macrosPct;

  final List<String> dieta;
  final bool? saudavel;
  final String? beneficios;

  /// Dias (conexão): datas em que foi comida, frequência e status dos macros.
  final List<DateTime> datas;
  final int vezes;
  final DateTime? ultimaVez;
  final int? diasDesde;
  final double? frequenciaSemanal;
  final double? frequenciaMensal;
  final String statusMacros;

  const Refeicao({
    required this.id,
    required this.nome,
    required this.icone,
    required this.tipo,
    required this.preparo,
    required this.tempoMin,
    required this.porcoesRende,
    required this.itens,
    required this.totais,
    required this.porPorcao,
    required this.emFalta,
    required this.macrosPct,
    this.dieta = const [],
    this.saudavel,
    this.beneficios,
    this.datas = const [],
    this.vezes = 0,
    this.ultimaVez,
    this.diasDesde,
    this.frequenciaSemanal,
    this.frequenciaMensal,
    this.statusMacros = '⚪',
  });

  factory Refeicao.fromJson(Map<String, dynamic> j) {
    final m = j['macrosPct'] is Map ? _map(j['macrosPct']) : null;
    return Refeicao(
      id: j['_id'] as String,
      nome: (j['nome'] as String?) ?? '',
      icone: j['icone'] as String?,
      tipo: (j['tipo'] as String?) ?? 'receita',
      preparo: j['preparo'] as String?,
      tempoMin: _intN(j['tempoMin']),
      porcoesRende: _intN(j['porcoesRende']) ?? 1,
      itens: _lista(j['itens']).map(ItemRefeicao.fromJson).toList(),
      totais: _nutri(_map(j['totais'])),
      porPorcao: j['porPorcao'] is Map ? _nutri(_map(j['porPorcao'])) : null,
      emFalta: [for (final e in (j['emFalta'] as List?) ?? const []) e.toString()],
      dieta: [for (final d in (j['dieta'] as List?) ?? const []) d.toString()],
      saudavel: j['saudavel'] as bool?,
      beneficios: j['beneficios'] as String?,
      datas: [
        for (final d in (j['datas'] as List?) ?? const [])
          if (DateTime.tryParse(d.toString()) != null) DateTime.parse(d.toString()),
      ],
      vezes: _intN(j['vezes']) ?? 0,
      ultimaVez: j['ultimaVez'] == null ? null : DateTime.tryParse(j['ultimaVez'] as String),
      diasDesde: _intN(j['diasDesde']),
      frequenciaSemanal: _dblN(j['frequenciaSemanal']),
      frequenciaMensal: _dblN(j['frequenciaMensal']),
      statusMacros: (j['statusMacros'] as String?) ?? '⚪',
      macrosPct: m == null
          ? null
          : (carbs: _intN(m['carbs']) ?? 0, proteina: _intN(m['proteina']) ?? 0, gordura: _intN(m['gordura']) ?? 0),
    );
  }
}
