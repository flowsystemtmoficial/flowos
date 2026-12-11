class BizLayerSpec {
  final String id, name, purpose, principle;
  final List<String> items;
  const BizLayerSpec(
    this.id,
    this.name,
    this.purpose,
    this.principle,
    this.items,
  );
}

const bizLayers = [
  BizLayerSpec('dados', 'Dados', 'Base', 'Sem dado, a IA chuta.', [
    'Histórico de leads e vendas',
    'CRM e canais conectados',
    'Memória do negócio',
    'Dados do processo, não só do produto',
  ]),
  BizLayerSpec(
    'inteligencia',
    'Inteligência',
    'Capacidade',
    'O modelo é commodity. O contexto é o diferencial.',
    [
      'Agentes com papel definido',
      'Base de conhecimento da vertical',
      'Skills e prompts versionados',
      'Contexto do negócio',
    ],
  ),
  BizLayerSpec(
    'orquestracao',
    'Orquestração',
    'Execução',
    'Transformar resposta em ação.',
    [
      'Fluxos, gatilhos e filas',
      'Integrações entre sistemas',
      'SOPs digitais',
      'Tratamento de erro',
      'Handoff para o humano',
    ],
  ),
  BizLayerSpec(
    'interface',
    'Interface',
    'Contato',
    'Experiência, não tela. É onde o cliente sente a infraestrutura.',
    [
      'WhatsApp, e-mail e telefone',
      'CRM e painel do dono',
      'Site, LP e formulários',
      'Experiência do cliente',
    ],
  ),
  BizLayerSpec(
    'governanca',
    'Governança',
    'Confiança',
    'Operar e provar o resultado.',
    [
      'KPIs e painel de resultado',
      'Logs e rastreabilidade',
      'Revisão humana no ponto crítico',
      'Segurança e LGPD',
      'Custo por execução sob controle',
    ],
  ),
];
const bizLayerStatuses = {
  'pendente': 'Pendente',
  'definida': 'Definida',
  'implantada': 'Implantada',
  'validada': 'Validada pela equipe',
};
String layerForKind(String kind) =>
    const {
      'dados': 'dados',
      'ia': 'inteligencia',
      'automacao': 'orquestracao',
      'atendimento': 'interface',
      'observabilidade': 'governanca',
    }[kind] ??
    'orquestracao';
BizLayerSpec layerSpec(String id) =>
    bizLayers.firstWhere((layer) => layer.id == id, orElse: () => bizLayers[2]);

class BizLayerPlan {
  final String status, plan, owner, evidence;

  /// Inventário da camada (fontes de dados, agentes, fluxos, canais, KPIs…).
  final List<BizLayerItem> items;
  const BizLayerPlan({
    this.status = 'pendente',
    this.plan = '',
    this.owner = '',
    this.evidence = '',
    this.items = const [],
  });
  factory BizLayerPlan.fromJson(Map<String, dynamic> json) => BizLayerPlan(
    status: json['status']?.toString() ?? 'pendente',
    plan: json['plan']?.toString() ?? '',
    owner: json['owner']?.toString() ?? '',
    evidence: json['evidence']?.toString() ?? '',
    items: [
      for (final raw in (json['items'] as List? ?? const []))
        if (raw is Map) BizLayerItem.fromJson(Map<String, dynamic>.from(raw)),
    ],
  );
  Map<String, dynamic> toJson() => {
    'status': status,
    'plan': plan,
    'owner': owner,
    'evidence': evidence,
    'items': [for (final i in items) i.toJson()],
  };
}

const bizLayerItemStatuses = {
  'planejado': 'Planejado',
  'ativo': 'Ativo',
  'pausado': 'Pausado',
  'descontinuado': 'Descontinuado',
};

/// Item do inventário de uma camada. [type] e as chaves de [attrs] são definidos
/// pelo catálogo do frontend; o servidor só valida formato e limites.
class BizLayerItem {
  final String id, type, name, description, owner, status;
  final Map<String, String> attrs;
  const BizLayerItem({
    this.id = '',
    required this.type,
    required this.name,
    this.description = '',
    this.owner = '',
    this.status = 'planejado',
    this.attrs = const {},
  });

  bool get isActive => status == 'ativo';

  factory BizLayerItem.fromJson(Map<String, dynamic> json) => BizLayerItem(
    id: json['id']?.toString() ?? '',
    type: json['type']?.toString() ?? '',
    name: json['name']?.toString() ?? '',
    description: json['description']?.toString() ?? '',
    owner: json['owner']?.toString() ?? '',
    status: json['status']?.toString() ?? 'planejado',
    attrs: {
      for (final e in ((json['attrs'] as Map?) ?? const {}).entries)
        if (e.value != null) '${e.key}': '${e.value}',
    },
  );

  Map<String, dynamic> toJson() => {
    if (id.isNotEmpty) 'id': id,
    'type': type,
    'name': name.trim(),
    'description': description.trim(),
    'owner': owner.trim(),
    'status': status,
    'attrs': {
      for (final e in attrs.entries)
        if (e.value.trim().isNotEmpty) e.key: e.value.trim(),
    },
  };

  BizLayerItem copyWith({
    String? name,
    String? description,
    String? owner,
    String? status,
    Map<String, String>? attrs,
  }) => BizLayerItem(
    id: id,
    type: type,
    name: name ?? this.name,
    description: description ?? this.description,
    owner: owner ?? this.owner,
    status: status ?? this.status,
    attrs: attrs ?? this.attrs,
  );
}
