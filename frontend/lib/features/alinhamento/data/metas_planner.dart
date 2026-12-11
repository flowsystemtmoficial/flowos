// Planner de Metas 🎯 — 3 pilares (mensurável · elástica · diversificada), desdobramento ÷ e mensuração ×.

List<Map<String, dynamic>> _maps(dynamic v) =>
    ((v as List?) ?? const []).map((e) => Map<String, dynamic>.from(e as Map)).toList();

Map<String, dynamic> _map(dynamic v) => Map<String, dynamic>.from((v as Map?) ?? const {});

const kNiveisMeta = <(String, String, String)>[
  ('realista', '🥉', 'Realista'),
  ('dificil', '🥈', 'Difícil'),
  ('audacioso', '🚀', 'Audaciosa'),
];

const kRotuloCiclo = {
  'anual': '✨ Anual',
  'trimestral': '🎯 Trimestral',
  'mensal': '📅 Mensal',
  'semanal': '🗓 Semanal',
  'diario': '✅ Diária',
};

class MetaPlanner {
  final Map<String, dynamic> j;
  const MetaPlanner(this.j);

  String get id => j['_id'] as String;
  String get titulo => (j['titulo'] as String?) ?? '';
  String? get ciclo => j['ciclo'] as String?;
  String? get unidade => j['unidade'] as String?;
  num? get alvo => j['alvo'] as num?;
  num get valor => (j['valor'] as num?) ?? 0;
  int get progresso => (j['progresso'] as num?)?.toInt() ?? 0;
  String? get dataAlvo => j['dataAlvo'] as String?;
  bool get foco => j['foco'] == true;
  bool get pausada => j['pausada'] == true;
  bool get atingida => j['atingida'] == true;
  String? get categoriaId => j['categoriaId'] as String?;
  String? get nivelAtingido => j['nivelAtingido'] as String?;
  num? get proximoAlvo => j['proximoAlvo'] as num?;
  num? get feitoHoje => j['feitoHoje'] as num?;
  Map<String, dynamic> get niveis => _map(j['niveis']);
  Map<String, dynamic> get ritmo => _map(j['ritmo']);
  List<MetaPlanner> get submetas => _maps(j['submetas']).map(MetaPlanner.new).toList();
  String? get tipo => j['tipo'] as String?;
  Map<String, dynamic>? get tipoInfo => j['tipoInfo'] is Map ? _map(j['tipoInfo']) : null;
  String get fonte => (j['fonte'] as String?) ?? 'manual';
  String? get fonteRef => j['fonteRef'] as String?;
  bool get automatica => j['automatica'] == true;
  String? get apoiaId => j['apoiaId'] as String?;
  String? get horizonte => j['horizonte'] as String?;
  String? get visionId => j['visionId'] as String?;
  Map<String, dynamic>? get consistencia => j['consistencia'] is Map ? _map(j['consistencia']) : null;
  List<Map<String, dynamic>> get apoiadores => _maps(j['apoiadores']);
  String get tipoEmoji => (tipoInfo?['emoji'] as String?) ?? '';
  bool get temNiveis => niveis['realista'] != null && niveis['dificil'] != null && niveis['audacioso'] != null;
}

class PlannerMetas {
  final Map<String, dynamic> j;
  const PlannerMetas(this.j);

  int get ano => (j['ano'] as num?)?.toInt() ?? DateTime.now().year;
  List<Map<String, dynamic>> get categorias => _maps(j['categorias']);
  List<MetaPlanner> get metas => _maps(j['metas']).map(MetaPlanner.new).toList();
  List<Map<String, dynamic>> get pilares => _maps(j['pilares']);
  List<String> get alertas => ((j['alertas'] as List?) ?? const []).map((e) => e.toString()).toList();
}

const kTiposMeta = <(String, String, String)>[
  ('processo', '✅', 'Processo'),
  ('consistencia', '💪', 'Consistência'),
  ('resultado', '🏆', 'Resultado'),
  ('jornada', '🧭', 'Jornada'),
];
