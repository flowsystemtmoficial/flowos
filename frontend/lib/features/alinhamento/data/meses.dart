// Meses 📅 e Trimestres 🎯 — bancos de revisão com KPIs (YouTube, Produtos, Instagram) e finanças.

List<Map<String, dynamic>> _maps(dynamic v) =>
    ((v as List?) ?? const []).map((e) => Map<String, dynamic>.from(e as Map)).toList();

Map<String, dynamic> _map(dynamic v) => Map<String, dynamic>.from((v as Map?) ?? const {});

/// Campos de KPI do mês: (chave, rótulo, é decimal?).
const kKpisFinancas = <(String, String, bool)>[
  ('receitas', 'Receitas (R\$)', true),
  ('despesas', 'Despesas (R\$)', true),
];
const kKpisYoutube = <(String, String, bool)>[
  ('ytInscritos', 'Inscritos ganhos', false),
  ('ytViews', 'Views', false),
  ('ytReceita', 'Receita (R\$)', true),
  ('ytVideos', 'Vídeos publicados', false),
];
const kKpisProdutos = <(String, String, bool)>[
  ('prodVendas', 'Vendas (qtd)', false),
  ('prodFaturamento', 'Faturamento (R\$)', true),
  ('prodLucro', 'Lucro (R\$)', true),
];
const kKpisInstagram = <(String, String, bool)>[
  ('igSeguidores', 'Seguidores ganhos', false),
  ('igVisitas', 'Visitas ao perfil', false),
  ('igEngajamento', 'Engajamento (%)', true),
  ('igToquesSite', 'Toques no site', false),
  ('igPosts', 'Posts', false),
];
const kKpiMetas = <(String, String, bool)>[
  ('ytInscritos', 'Inscritos/mês', false),
  ('ytViews', 'Views/mês', false),
  ('prodVendas', 'Vendas/mês', false),
  ('prodLucro', 'Lucro/mês (R\$)', true),
  ('igSeguidores', 'Seguidores/mês', false),
  ('igEngajamento', 'Engajamento (%)', true),
];
const kCanaisConteudo = <(String, String)>[
  ('youtube', '▶️ YouTube'),
  ('instagram', '📸 Instagram'),
  ('telegram', '✈️ Telegram'),
  ('newsletter', '📰 Newsletter'),
];

class MesRegistro {
  final Map<String, dynamic> j;
  const MesRegistro(this.j);

  String get mes => (j['mes'] as String?) ?? '';
  String get titulo => (j['titulo'] as String?) ?? '';
  String get deadline => (j['deadline'] as String?) ?? '';
  bool get atual => j['atual'] == true;
  bool get revisado => j['revisado'] == true;
  int get ano => (j['ano'] as num?)?.toInt() ?? 0;
  String? get anterior => j['anterior'] as String?;
  String? get proximo => j['proximo'] as String?;
  String? s(String k) => j[k] as String?;
  num? n(String k) => j[k] as num?;
  Map<String, dynamic> m(String k) => _map(j[k]);
  List<Map<String, dynamic>> l(String k) => _maps(j[k]);
  List<String> strs(String k) => ((j[k] as List?) ?? const []).map((e) => e.toString()).toList();
  Map<String, dynamic> get kpis => _map(j['kpis']);
  Map<String, dynamic> get status => _map(j['status']);
  Map<String, dynamic>? get financas => j['financas'] is Map ? _map(j['financas']) : null;
  List<String> conteudo(String canal) =>
      ((_map(j['conteudo'])[canal] as List?) ?? const []).map((e) => e.toString()).toList();
  List<String> get checklist => strs('checklist');
}

class TrimestreRevisao {
  final Map<String, dynamic> j;
  const TrimestreRevisao(this.j);

  Map<String, dynamic>? get ciclo => j['ciclo'] is Map ? _map(j['ciclo']) : null;
  String? get cicloId => ciclo?['_id'] as String?;
  Map<String, dynamic> m(String k) => _map(j[k]);
  num? n(String k) => j[k] as num?;
  String? s(String k) => j[k] as String?;
  List<Map<String, dynamic>> get meses => _maps(j['meses']);
  List<({String id, String titulo})> get ciclos => [
    for (final c in _maps(j['ciclos'])) (id: c['_id'] as String, titulo: (c['titulo'] as String?) ?? ''),
  ];
}

class AnoRegistro {
  final Map<String, dynamic> j;
  const AnoRegistro(this.j);

  int get ano => (j['ano'] as num?)?.toInt() ?? 0;
  bool get atual => j['atual'] == true;
  bool get revisado => j['revisado'] == true;
  String? s(String k) => j[k] as String?;
  num? n(String k) => j[k] as num?;
  Map<String, dynamic> m(String k) => _map(j[k]);
  List<Map<String, dynamic>> l(String k) => _maps(j[k]);
}
