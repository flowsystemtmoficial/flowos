// Semanas 🗓 — banco de revisão semanal (conexões, métricas consolidadas e estrutura de revisão).

List<Map<String, dynamic>> _maps(dynamic v) =>
    ((v as List?) ?? const []).map((e) => Map<String, dynamic>.from(e as Map)).toList();

Map<String, dynamic> _map(dynamic v) => Map<String, dynamic>.from((v as Map?) ?? const {});

class SemanaRegistro {
  final Map<String, dynamic> j;
  const SemanaRegistro(this.j);

  String get inicio => (j['inicio'] as String?) ?? '';
  String get fim => (j['fim'] as String?) ?? '';
  String get titulo => (j['titulo'] as String?) ?? '';
  bool get atual => j['atual'] == true;
  bool get futura => j['futura'] == true;
  bool get concluida => j['concluida'] == true;
  String? get anterior => j['anterior'] as String?;
  String? get proxima => j['proxima'] as String?;

  List<Map<String, dynamic>> get dias => _maps(j['dias']);
  List<Map<String, dynamic>> get meses => _maps(j['meses']);
  Map<String, dynamic>? get trimestre => j['trimestre'] is Map ? _map(j['trimestre']) : null;
  Map<String, dynamic> get gratidao => _map(j['gratidao']);
  List<Map<String, dynamic>> get gratidaoItens => _maps(_map(j['gratidao'])['itens']);

  bool b(String k) => j[k] == true;
  String? s(String k) => j[k] as String?;
  num? n(String k) => j[k] as num?;
  Map<String, dynamic> m(String k) => _map(j[k]);

  List<Map<String, dynamic>?> get vitais =>
      ((j['vitais'] as List?) ?? const []).map((e) => e == null ? null : Map<String, dynamic>.from(e as Map)).toList();
  List<String> get checklist => ((j['checklist'] as List?) ?? const []).map((e) => e.toString()).toList();
  List<Map<String, dynamic>> get metricasExtra => _maps(j['metricasExtra']);
  List<Map<String, dynamic>> get batalhas => _maps(j['batalhasVencidas']);
  List<Map<String, dynamic>> get metas => _maps(j['metas']);
  List<Map<String, dynamic>> get pilares => _maps(j['pilares']);
  List<Map<String, dynamic>> get estrutura => _maps(j['estrutura']);
  List<Map<String, dynamic>> get correnteMausHabitos => _maps(j['correnteMausHabitos']);
  String get periodoTitulo => (j['periodoTitulo'] as String?) ?? titulo;
  Map<String, dynamic> get gridSemana => _map(j['gridSemana']);
  List<Map<String, dynamic>> get diasCabecalhoGrid => _maps(gridSemana['diasCabecalho']);
  List<Map<String, dynamic>> get habitosPositivosGrid => _maps(gridSemana['habitosPositivos']);
  List<Map<String, dynamic>> get mausHabitosGrid => _maps(gridSemana['mausHabitos']);
  List<Map<String, dynamic>> get checklistItens => _maps(j['checklistItens']);
  List<Map<String, dynamic>> get reviewItens => _maps(j['reviewItens']);
}

class SemanasPayload {
  final Map<String, dynamic>? ciclo;
  final List<SemanaRegistro> semanas;
  final String atual;
  const SemanasPayload(this.ciclo, this.semanas, this.atual);

  factory SemanasPayload.fromJson(Map<String, dynamic> j) => SemanasPayload(
    j['ciclo'] is Map ? _map(j['ciclo']) : null,
    _maps(j['semanas']).map(SemanaRegistro.new).toList(),
    (j['atual'] as String?) ?? '',
  );
}
