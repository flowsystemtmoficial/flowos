import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/convex_client.dart';
import 'business_system.dart';
import 'business_foundation.dart';
import 'business_layers.dart';
import 'business_architecture.dart';
import 'business_commercial.dart';
import 'business_data_source.dart';

String _s(Map<String, dynamic> j, String k) => (j[k] ?? '').toString();
double _n(Map<String, dynamic> j, String k) => (j[k] as num?)?.toDouble() ?? 0;
List<String> _l(Object? v) => [for (final e in (v as List? ?? const [])) e.toString()];

/// Estado de prontidão de uma infraestrutura, calculado pelo servidor a partir das portas dos módulos.
enum ProntidaoBusiness {
  vazia,
  incompleta,
  configurando,
  operante;

  static ProntidaoBusiness parse(String v) =>
      ProntidaoBusiness.values.firstWhere((e) => e.name == v, orElse: () => ProntidaoBusiness.vazia);
}

class BizReadiness {
  final ProntidaoBusiness state;
  final List<String> provides, openNeeds;
  final int activeCount, totalCount;

  BizReadiness.fromJson(Map<String, dynamic> j)
    : state = ProntidaoBusiness.parse(_s(j, 'state')),
      provides = _l(j['provides']),
      openNeeds = _l(j['open_needs']),
      activeCount = (j['active_count'] as num?)?.toInt() ?? 0,
      totalCount = (j['total_count'] as num?)?.toInt() ?? 0;
}

class BizInfra {
  final List<BusinessDataSource> dataSources;
  final Map<String,dynamic> layerSummary;
  final BizCommercial commercial;
  final Map<String, dynamic> rawArchitecture;
  final Map<String,String> architecture;
  final Map<String, BizLayerPlan> layers;
  final BizFoundation foundation;
  final String id, name, description, client, environment, status;
  final double revenue, monthlyCost, margin;
  final BizReadiness readiness;
  final Map<String, dynamic> primaryKpi;

  BizInfra.fromJson(Map<String, dynamic> j)
    : dataSources=[for(final source in j['data_sources'] as List? ?? []) BusinessDataSource.fromJson(Map<String,dynamic>.from(source as Map))],
      layerSummary=Map<String,dynamic>.from(j['layer_summary'] as Map? ?? {}),
      commercial = BizCommercial.fromJson(j['commercial'] as Map?),
      rawArchitecture = Map<String, dynamic>.from(j['architecture'] as Map? ?? const {}),
      architecture = bizArchitectureFromJson(j['architecture'] as Map?, j['primary_kpi'] as Map?),
      layers = {for (final layer in bizLayers) layer.id: BizLayerPlan.fromJson(Map<String, dynamic>.from((j['layers'] as Map?)?[layer.id] as Map? ?? {}))},
      foundation = BizFoundation.fromJson(j),
      id = _s(j, 'id'),
      name = _s(j, 'name'),
      description = _s(j, 'description'),
      client = _s(j, 'client'),
      environment = _s(j, 'environment'),
      status = _s(j, 'status'),
      revenue = _n(j, 'revenue'),
      monthlyCost = _n(j, 'monthly_cost'),
      margin = _n(j, 'margin'),
      readiness = BizReadiness.fromJson(Map<String, dynamic>.from(j['readiness'] as Map? ?? const {})),
      primaryKpi = Map<String, dynamic>.from(j['primary_kpi'] as Map? ?? const {});

  Map<String, dynamic> get transformationFlowData {
    if (primaryKpi['transformation_flow'] is Map) {
      return Map<String, dynamic>.from(primaryKpi['transformation_flow'] as Map);
    }
    if (rawArchitecture['transformation_flow'] is Map) {
      return Map<String, dynamic>.from(rawArchitecture['transformation_flow'] as Map);
    }
    return const {};
  }

  Map<String, dynamic> get aiUseCaseData {
    if (primaryKpi['ai_use_case'] is Map) {
      return Map<String, dynamic>.from(primaryKpi['ai_use_case'] as Map);
    }
    if (rawArchitecture['ai_use_case'] is Map) {
      return Map<String, dynamic>.from(rawArchitecture['ai_use_case'] as Map);
    }
    return const {};
  }

  Map<String, dynamic> get techStackData {
    if (primaryKpi['tech_stack'] is Map) {
      return Map<String, dynamic>.from(primaryKpi['tech_stack'] as Map);
    }
    if (rawArchitecture['tech_stack'] is Map) {
      return Map<String, dynamic>.from(rawArchitecture['tech_stack'] as Map);
    }
    return const {};
  }

  Map<String, dynamic> get coreAssetsData {
    if (primaryKpi['core_assets'] is Map) {
      return Map<String, dynamic>.from(primaryKpi['core_assets'] as Map);
    }
    if (rawArchitecture['core_assets'] is Map) {
      return Map<String, dynamic>.from(rawArchitecture['core_assets'] as Map);
    }
    return const {};
  }

  List<dynamic> get clientVariablesData {
    if (primaryKpi['client_variables'] is List) {
      return List<dynamic>.from(primaryKpi['client_variables'] as List);
    }
    if (rawArchitecture['client_variables'] is List) {
      return List<dynamic>.from(rawArchitecture['client_variables'] as List);
    }
    return const [];
  }

  Map<String, dynamic> get deploymentLogicData {
    if (primaryKpi['deployment_logic'] is Map) {
      return Map<String, dynamic>.from(primaryKpi['deployment_logic'] as Map);
    }
    if (rawArchitecture['deployment_logic'] is Map) {
      return Map<String, dynamic>.from(rawArchitecture['deployment_logic'] as Map);
    }
    return const {};
  }

  Map<String, dynamic> get productizationTestData {
    if (primaryKpi['productization_test'] is Map) {
      return Map<String, dynamic>.from(primaryKpi['productization_test'] as Map);
    }
    if (rawArchitecture['productization_test'] is Map) {
      return Map<String, dynamic>.from(rawArchitecture['productization_test'] as Map);
    }
    return const {};
  }

  Map<String, dynamic> get uniqueMechanismData {
    if (primaryKpi['unique_mechanism'] is Map) {
      return Map<String, dynamic>.from(primaryKpi['unique_mechanism'] as Map);
    }
    if (rawArchitecture['unique_mechanism'] is Map) {
      return Map<String, dynamic>.from(rawArchitecture['unique_mechanism'] as Map);
    }
    return const {};
  }

  String? get connectedOfferId {
    final v = primaryKpi['offer_id'] ?? rawArchitecture['offer_id'];
    return v != null && v.toString().isNotEmpty ? v.toString() : null;
  }

  /// Margem sobre a receita, em %; null quando não há receita.
  double? get marginPct => revenue > 0 ? margin / revenue * 100 : null;

  // --- Getters do KPI Único (North Star Metric em 30 dias) ---
  bool get hasPrimaryKpi => (primaryKpi['name'] ?? '').toString().trim().isNotEmpty;
  String get kpiName => (primaryKpi['name'] ?? '').toString().trim();
  String get kpiMeasurementMethod => (primaryKpi['measurement_method'] ?? '').toString().trim();
  String get kpiUnit => (primaryKpi['unit'] ?? '').toString().trim();
  double get kpiTarget => (primaryKpi['target_value'] as num?)?.toDouble() ?? 0.0;
  double get kpiCurrent => (primaryKpi['current_value'] as num?)?.toDouble() ?? 0.0;
  int get kpiPeriodDays => (primaryKpi['period_days'] as num?)?.toInt() ?? 30;
  String get kpiScopeNotes => (primaryKpi['scope_notes'] ?? '').toString().trim();
  
  /// Progresso percentual em relação à meta de 30 dias (ex: 85.0%)
  double? get kpiProgressPct {
    if (kpiTarget <= 0) return null;
    return (kpiCurrent / kpiTarget) * 100.0;
  }

  bool get isKpiAchieved => kpiTarget > 0 && kpiCurrent >= kpiTarget;
}

class BizToolPlan {
  final String id, name, billingCycle;
  final double price;
  final List<String> features;
  final bool isActive;

  const BizToolPlan({
    required this.id,
    required this.name,
    required this.price,
    this.billingCycle = 'mensal',
    this.features = const [],
    this.isActive = false,
  });

  factory BizToolPlan.fromJson(Map<String, dynamic> j) => BizToolPlan(
    id: (j['id'] ?? '').toString(),
    name: (j['name'] ?? '').toString(),
    price: (j['price'] is num) ? (j['price'] as num).toDouble() : 0.0,
    billingCycle: (j['billing_cycle'] ?? 'mensal').toString(),
    features: [for (final f in (j['features'] as List? ?? [])) f.toString()],
    isActive: j['is_active'] == true,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'price': price,
    'billing_cycle': billingCycle,
    'features': features,
    'is_active': isActive,
  };
}

class BizTool {
  final String category;
  final String id, name, provider, pricingModel, unitName, notes, planId, planName;
  final double costMonthly, costUnit;
  final int moduleCount;
  final List<BizToolPlan> plans;

  BizTool.fromJson(Map<String, dynamic> j)
    : category = _s(j, 'category').isEmpty ? 'ferramenta' : _s(j, 'category'),
      id = _s(j, 'id'),
      name = _s(j, 'name'),
      provider = _s(j, 'provider'),
      pricingModel = _s(j, 'pricing_model').isEmpty ? 'mensal' : _s(j, 'pricing_model'),
      costMonthly = _n(j, 'cost_monthly'),
      costUnit = _n(j, 'cost_unit'),
      unitName = _s(j, 'unit_name'),
      notes = _s(j, 'notes'),
      planId = _s(j, 'plan_id'),
      planName = _s(j, 'plan_name'),
      moduleCount = (j['module_count'] as num?)?.toInt() ?? 0,
      plans = [
        for (final p in (j['plans'] as List? ?? const []))
          if (p is Map) BizToolPlan.fromJson(Map<String, dynamic>.from(p)),
      ];

  BizToolPlan? get activePlan {
    if (planId.isNotEmpty) {
      for (final p in plans) {
        if (p.id == planId) return p;
      }
    }
    for (final p in plans) {
      if (p.isActive) return p;
    }
    return plans.isEmpty ? null : plans.first;
  }
}

class BizModule {
  final String layer;
  final String id, name, kind, description, provider, version;
  final List<String> provides, needs, deliverables;
  final String coverUrl;
  final String status;
  /// Chave da infra dona do módulo (`imobgrowth`, `growth-restaurante`…).
  final String product;
  final List<BizTool> tools;
  final double totalToolCost;
  final int usageCount;

  bool get isActive => status != 'inativo';

  BizModule.fromJson(Map<String, dynamic> j)
    : status = _s(j, 'status') == 'inativo' ? 'inativo' : 'ativo',
      product = _s(j, 'product').isEmpty ? 'imobgrowth' : _s(j, 'product'),
      layer = _s(j, 'layer').isEmpty ? layerForKind(_s(j, 'kind')) : _s(j, 'layer'),
      id = _s(j, 'id'),
      name = _s(j, 'name'),
      kind = _s(j, 'kind'),
      description = _s(j, 'description'),
      provider = _s(j, 'provider'),
      version = _s(j, 'version'),
      provides = _l(j['provides']),
      needs = _l(j['needs']),
      deliverables = _l(j['deliverables']),
      coverUrl = _s(j, 'cover_url'),
      tools = [for (final t in (j['tools'] as List? ?? const [])) BizTool.fromJson(Map<String, dynamic>.from(t as Map))],
      totalToolCost = _n(j, 'total_tool_cost'),
      usageCount = (j['usage_count'] as num?)?.toInt() ?? 0;
}

class BizConnection {
  final String layer;
  final String id, infrastructureId, moduleId, alias, provider, endpoint, instance, model;
  final String credentialRef, notes, status, moduleName, kind;
  final double monthlyCost;
  final List<String> provides, needs;

  BizConnection.fromJson(Map<String, dynamic> j)
    : layer = _s(j, 'layer').isEmpty ? layerForKind(_s(j, 'kind')) : _s(j, 'layer'),
      id = _s(j, 'id'),
      infrastructureId = _s(j, 'infrastructure_id'),
      moduleId = _s(j, 'module_id'),
      alias = _s(j, 'alias'),
      provider = _s(j, 'provider'),
      endpoint = _s(j, 'endpoint'),
      instance = _s(j, 'instance'),
      model = _s(j, 'model'),
      credentialRef = _s(j, 'credential_ref'),
      notes = _s(j, 'notes'),
      status = _s(j, 'status'),
      moduleName = _s(j, 'module_name'),
      kind = _s(j, 'kind'),
      monthlyCost = _n(j, 'monthly_cost'),
      provides = _l(j['provides']),
      needs = _l(j['needs']);
}

class BizOffer {
  final String updatedAt;
  final String id, name, description, category, positioning, personality, headline, expandedPromise, pricingModel, guarantee, status, notes, strategyName, marketName, infrastructureName;
  final String? strategyId, marketId, infrastructureId;
  final double price;
  final List<String> deliverables, bonuses;
  final List<Map<String, dynamic>> plans;
  final Map<String, dynamic> oneSentenceOffer;

  BizOffer.fromJson(Map<String, dynamic> j)
    : id = _s(j, 'id'),
      updatedAt = _s(j, 'updated_at'),
      strategyId = j['strategy_id']?.toString(),
      marketId = j['market_id']?.toString(),
      infrastructureId = j['infrastructure_id']?.toString(),
      name = _s(j, 'name'),
      description = _s(j, 'description'),
      category = _s(j, 'category').isEmpty ? 'servico' : _s(j, 'category'),
      positioning = _s(j, 'positioning'),
      personality = _s(j, 'personality'),
      headline = _s(j, 'headline'),
      expandedPromise = _s(j, 'expanded_promise'),
      price = _n(j, 'price'),
      pricingModel = _s(j, 'pricing_model').isEmpty ? 'recorrente_mensal' : _s(j, 'pricing_model'),
      deliverables = _l(j['deliverables']),
      guarantee = _s(j, 'guarantee'),
      bonuses = _l(j['bonuses']),
      plans = [for (final p in (j['plans'] as List? ?? const [])) if (p is Map) Map<String, dynamic>.from(p)],
      status = _s(j, 'status').isEmpty ? 'ativa' : _s(j, 'status'),
      notes = _s(j, 'notes'),
      strategyName = _s(j, 'strategy_name'),
      marketName = _s(j, 'market_name'),
      infrastructureName = _s(j, 'infrastructure_name'),
      oneSentenceOffer = j['one_sentence_offer'] is Map ? Map<String, dynamic>.from(j['one_sentence_offer'] as Map) : const {};

  String get offerTarget => '${oneSentenceOffer['target'] ?? ''}';
  String get offerProblem => '${oneSentenceOffer['problem'] ?? ''}';
  String get offerMechanism => '${oneSentenceOffer['mechanism'] ?? ''}';
  String get offerResult => '${oneSentenceOffer['result'] ?? ''}';
  String get offerOldMethod => '${oneSentenceOffer['old_method'] ?? ''}';

  Map<String, dynamic> get valueEquation =>
      oneSentenceOffer['value_equation'] is Map
          ? Map<String, dynamic>.from(oneSentenceOffer['value_equation'] as Map)
          : const {};
  String get problemEliminated => '${valueEquation['problem_eliminated'] ?? ''}';
  String get resultCreated => '${valueEquation['result_created'] ?? ''}';
  String get financialImpact => '${valueEquation['financial_impact'] ?? ''}';
  String get whyNow => '${valueEquation['why_now'] ?? ''}';

  Map<String, dynamic> get monetization =>
      oneSentenceOffer['monetization'] is Map
          ? Map<String, dynamic>.from(oneSentenceOffer['monetization'] as Map)
          : const {};
  String get setupFee => '${monetization['setup_fee'] ?? ''}';
  String get fulfillmentCost => '${monetization['fulfillment_cost'] ?? ''}';
  String get targetCac => '${monetization['target_cac'] ?? ''}';
  String get managementRetainer => '${monetization['management_retainer'] ?? ''}';
  String get grossMargin => '${monetization['gross_margin'] ?? ''}';

  Map<String, dynamic> get roiLogic =>
      oneSentenceOffer['roi_logic'] is Map
          ? Map<String, dynamic>.from(oneSentenceOffer['roi_logic'] as Map)
          : const {};
  String get resultsToBreakeven => '${roiLogic['results_to_breakeven'] ?? ''}';
  String get newClientValue => '${roiLogic['new_client_value'] ?? ''}';
  String get problemValue => '${roiLogic['problem_value'] ?? ''}';
  String get whyObvious => '${roiLogic['why_obvious'] ?? ''}';

  Map<String, dynamic> get metaMath =>
      oneSentenceOffer['meta_math'] is Map
          ? Map<String, dynamic>.from(oneSentenceOffer['meta_math'] as Map)
          : const {};
  String get metaSetupMedio => '${metaMath['setup_medio'] ?? '3000'}';
  String get metaMrrMedio => '${metaMath['mrr_medio'] ?? '1200'}';
  String get metaNovosClientes => '${metaMath['novos_clientes'] ?? '2'}';
  String get metaClientesRecorrentes => '${metaMath['clientes_recorrentes'] ?? '15'}';

  double get parsedSetupMedio => double.tryParse(metaSetupMedio.replaceAll(RegExp(r'[^0-9.]'), '')) ?? 3000.0;
  double get parsedMrrMedio => double.tryParse(metaMrrMedio.replaceAll(RegExp(r'[^0-9.]'), '')) ?? 1200.0;
  int get parsedNovosClientes => int.tryParse(metaNovosClientes.replaceAll(RegExp(r'[^0-9]'), '')) ?? 2;
  int get parsedClientesRecorrentes => int.tryParse(metaClientesRecorrentes.replaceAll(RegExp(r'[^0-9]'), '')) ?? 15;

  double get totalSetup => parsedNovosClientes * parsedSetupMedio;
  double get totalMrr => parsedClientesRecorrentes * parsedMrrMedio;
  double get totalReceitaCenario => totalSetup + totalMrr;
  double get pctMeta100k => ((totalReceitaCenario / 100000.0) * 100.0);

  Map<String, dynamic> get aiFirstData =>
      oneSentenceOffer['ai_first'] is Map
          ? Map<String, dynamic>.from(oneSentenceOffer['ai_first'] as Map)
          : const {};
  String get aiFirstNicho => '${aiFirstData['meu_nicho'] ?? offerTarget}';
  String get aiFirstIcp => '${aiFirstData['meu_icp'] ?? offerTarget}';
  String get aiFirstProblema1 => '${aiFirstData['meu_problema_1'] ?? offerProblem}';
  String get aiFirstInfra => '${aiFirstData['minha_infraestrutura'] ?? infrastructureName}';
  String get aiFirstMecanismo => '${aiFirstData['meu_mecanismo'] ?? offerMechanism}';
  String get aiFirstPromessa => '${aiFirstData['minha_promessa'] ?? fullSentence}';
  String get aiFirstSetup => '${aiFirstData['meu_setup'] ?? setupFee}';
  String get aiFirstMrr => '${aiFirstData['meu_mrr'] ?? managementRetainer}';
  String get aiFirstMetaClientes => '${aiFirstData['meta_clientes'] ?? '15 a 30'}';

  Map<String, bool> get aiFirstChecklist {
    final raw = aiFirstData['checklist'];
    if (raw is Map) {
      return raw.map((k, v) => MapEntry(k.toString(), v == true));
    }
    return const {};
  }
  /// Folha do corretor (ImobGrowth): o que só existe no documento de uma página, mais as premissas internas.
  Map<String, dynamic> get clientPage =>
      oneSentenceOffer['client_page'] is Map
          ? Map<String, dynamic>.from(oneSentenceOffer['client_page'] as Map)
          : const {};
  String _sheet(String key) => '${clientPage[key] ?? ''}'.trim();
  String get sheetPlanName => _sheet('plan_name').isEmpty ? 'Parceiro' : _sheet('plan_name');
  String get differentiator => _sheet('differentiator');
  String get usageLimit => _sheet('usage_limit');
  String get oneSaleMath => _sheet('one_sale_math');
  List<String> get howToStart => _lines(_sheet('how_to_start'));
  List<String> get assumptions => _lines(_sheet('assumptions'));
  static List<String> _lines(String v) => [for (final l in v.split('\n')) if (l.trim().isNotEmpty) l.trim()];

  /// Plano que vai na folha; com um só plano cadastrado, é ele.
  Map<String, dynamic>? get sheetPlan {
    for (final p in plans) {
      if ('${p['name']}'.trim().toLowerCase() == sheetPlanName.toLowerCase()) return p;
    }
    return plans.length == 1 ? plans.first : null;
  }

  /// Até 5 itens: mais que isso atrapalha a venda.
  List<String> get sheetItems => deliverables.take(5).toList();

  /// Um bônus só: o checklist, se houver.
  String get sheetBonus =>
      bonuses.where((b) => b.toLowerCase().contains('checklist')).firstOrNull ?? bonuses.firstOrNull ?? '';

  String get fullSentence {
    final s = '${oneSentenceOffer['sentence'] ?? ''}'.trim();
    if (s.isNotEmpty) return s;
    if (offerTarget.isNotEmpty && (offerResult.isNotEmpty || offerProblem.isNotEmpty) && offerMechanism.isNotEmpty) {
      final res = offerResult.isNotEmpty ? offerResult : offerProblem;
      final old = offerOldMethod.isNotEmpty ? ' sem depender de $offerOldMethod' : '';
      return 'Nós ajudamos $offerTarget a $res por meio do $offerMechanism$old.';
    }
    if (offerTarget.isEmpty && offerProblem.isEmpty && offerMechanism.isEmpty) return headline;
    final parts = <String>[];
    if (offerTarget.isNotEmpty) parts.add(offerTarget);
    if (offerProblem.isNotEmpty) parts.add('a $offerProblem');
    if (offerMechanism.isNotEmpty) parts.add('através de $offerMechanism');
    if (offerResult.isNotEmpty) parts.add('gerando $offerResult');
    if (parts.isEmpty) return headline;
    return 'Nós ajudamos ${parts.join(', ')}.';
  }
}

const List<String> kAiFirstChecklistQuestions = [
  'Estou em um mercado grande o suficiente?',
  'Existe crescimento e dinheiro nesse mercado?',
  'Meu ICP tem capacidade real de pagamento?',
  'É fácil encontrar essas empresas?',
  'Consigo gerar reuniões com esse público?',
  'Resolvo um problema específico?',
  'Esse problema tem impacto financeiro?',
  'Entendi claramente o "Old Way"?',
  'Mapeei as consequências do problema?',
  'Existe evidência real da dor?',
  'Minha IA fecha um gap de negócio?',
  'O resultado pode ser mensurado?',
  'Minha infraestrutura é replicável?',
  'O mecanismo possui identidade própria?',
  'Minha solução foge da commoditização?',
  'Meu setup é justificável pelo valor criado?',
  'Existe lógica clara de ROI?',
  'Consigo explicar minha oferta em uma frase?',
  'A matemática permite chegar a R\$100K/mês?',
];

class BizStrategy {
  final String id, name, niche, icpDescription, notes, status;
  final List<String> buyingTriggers, objections, limitingBeliefs, communicationChannels, conversionPoints;
  final List<BizOffer> offers;
  final int offerCount;

  BizStrategy.fromJson(Map<String, dynamic> j)
    : id = _s(j, 'id'),
      name = _s(j, 'name'),
      niche = _s(j, 'niche'),
      icpDescription = _s(j, 'icp_description'),
      buyingTriggers = _l(j['buying_triggers']),
      objections = _l(j['objections']),
      limitingBeliefs = _l(j['limiting_beliefs']),
      communicationChannels = _l(j['communication_channels']),
      conversionPoints = _l(j['conversion_points']),
      notes = _s(j, 'notes'),
      status = _s(j, 'status').isEmpty ? 'ativa' : _s(j, 'status'),
      offers = [for (final o in (j['offers'] as List? ?? const [])) BizOffer.fromJson(Map<String, dynamic>.from(o as Map))],
      offerCount = (j['offer_count'] as num?)?.toInt() ?? 0;
}

class BizAgentMetric {
  final String id, name, target, unit;
  const BizAgentMetric({
    required this.id,
    required this.name,
    this.target = '',
    this.unit = '',
  });

  factory BizAgentMetric.fromJson(Map<String, dynamic> j) => BizAgentMetric(
    id: (j['id'] ?? '').toString(),
    name: (j['name'] ?? '').toString(),
    target: (j['target'] ?? '').toString(),
    unit: (j['unit'] ?? '').toString(),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'target': target,
    'unit': unit,
  };
}

class BizAgent {
  final String id, name, roleDescription, status, notes, strategyId, moduleId;
  final String strategyName, moduleName;
  final List<String> functions;
  final List<BizAgentMetric> performanceMetrics;
  final List<String> contextInputs;

  BizAgent.fromJson(Map<String, dynamic> j)
    : id = _s(j, 'id'),
      name = _s(j, 'name'),
      roleDescription = _s(j, 'role_description'),
      status = _s(j, 'status').isEmpty ? 'ativo' : _s(j, 'status'),
      notes = _s(j, 'notes'),
      strategyId = _s(j, 'strategy_id'),
      moduleId = _s(j, 'module_id'),
      strategyName = _s(j, 'strategy_name'),
      moduleName = _s(j, 'module_name'),
      functions = _l(j['functions']),
      contextInputs = _l(j['context_inputs']),
      performanceMetrics = [
        for (final m in (j['performance_metrics'] as List? ?? const []))
          if (m is Map)
            BizAgentMetric.fromJson(Map<String, dynamic>.from(m))
          else if (m is String && m.isNotEmpty)
            BizAgentMetric(id: 'm_${m.hashCode}', name: m),
      ];
}

class BizAgentInsight {
  final String agentId, agentKey, lastStatus;
  final int totalRuns, completedRuns, failedRuns, skippedRuns;
  final int? successRate;
  final DateTime? lastRunAt;
  final List<Map<String, dynamic>> recentRuns;

  const BizAgentInsight({
    required this.agentId,
    required this.agentKey,
    required this.totalRuns,
    required this.completedRuns,
    required this.failedRuns,
    required this.skippedRuns,
    required this.recentRuns,
    this.successRate,
    this.lastRunAt,
    this.lastStatus = '',
  });

  factory BizAgentInsight.fromJson(Map<String, dynamic> json) => BizAgentInsight(
    agentId: _s(json, 'agent_id'),
    agentKey: _s(json, 'agent_key'),
    totalRuns: (json['total_runs'] as num?)?.toInt() ?? 0,
    completedRuns: (json['completed_runs'] as num?)?.toInt() ?? 0,
    failedRuns: (json['failed_runs'] as num?)?.toInt() ?? 0,
    skippedRuns: (json['skipped_runs'] as num?)?.toInt() ?? 0,
    successRate: (json['success_rate'] as num?)?.toInt(),
    lastStatus: _s(json, 'last_status'),
    lastRunAt: DateTime.tryParse(_s(json, 'last_run_at')),
    recentRuns: [
      for (final item in (json['recent_runs'] as List? ?? const []))
        if (item is Map) Map<String, dynamic>.from(item),
    ],
  );
}

class BizPersona {
  final String id, infrastructureId, infrastructureName, name, profile, characteristics;
  final String mindsetPains, centralProblem, inactionCost, desires, aspirations;
  final String transformation, languageQuotes, objections, status, notes;
  final String triggers, channels, communicationCare, updatedAt;

  BizPersona.fromJson(Map<String, dynamic> j)
      : id = _s(j, 'id'),
        infrastructureId = _s(j, 'infrastructure_id'),
        infrastructureName = _s(j, 'infrastructure_name'),
        name = _s(j, 'name'),
        profile = _s(j, 'profile'),
        characteristics = _s(j, 'characteristics'),
        mindsetPains = _s(j, 'mindset_pains'),
        centralProblem = _s(j, 'central_problem'),
        inactionCost = _s(j, 'inaction_cost'),
        desires = _s(j, 'desires'),
        aspirations = _s(j, 'aspirations'),
        transformation = _s(j, 'transformation'),
        languageQuotes = _s(j, 'language_quotes'),
        objections = _s(j, 'objections'),
        triggers = _s(j, 'triggers'),
        channels = _s(j, 'channels'),
        communicationCare = _s(j, 'communication_care'),
        updatedAt = _s(j, 'updated_at'),
        status = _s(j, 'status').isEmpty ? 'ativa' : _s(j, 'status'),
        notes = _s(j, 'notes');
}

class BizBrand {
  final String id, infrastructureId, infrastructureName, name, logoUrl, voiceTone, personality;
  final String keywords, serviceTerms, avoidTerms, masterMessage, commercialMessage, status, notes;
  final String updatedAt;

  BizBrand.fromJson(Map<String, dynamic> j)
      : id = _s(j, 'id'),
        infrastructureId = _s(j, 'infrastructure_id'),
        infrastructureName = _s(j, 'infrastructure_name'),
        name = _s(j, 'name'),
        logoUrl = _s(j, 'logo_url'),
        voiceTone = _s(j, 'voice_tone'),
        personality = _s(j, 'personality'),
        keywords = _s(j, 'keywords'),
        serviceTerms = _s(j, 'service_terms'),
        avoidTerms = _s(j, 'avoid_terms'),
        masterMessage = _s(j, 'master_message'),
        commercialMessage = _s(j, 'commercial_message'),
        updatedAt = _s(j, 'updated_at'),
        status = _s(j, 'status').isEmpty ? 'ativa' : _s(j, 'status'),
        notes = _s(j, 'notes');
}

/// Manuais da infra: o que sai da Marca (vendas, onboarding, suporte e jurídico).
class BizManual {
  final String id, infrastructureId, salesScript, onboardingPlan, supportManual, legalChecklist, updatedAt;

  BizManual.fromJson(Map<String, dynamic> j)
      : id = _s(j, 'id'),
        infrastructureId = _s(j, 'infrastructure_id'),
        salesScript = _s(j, 'sales_script'),
        onboardingPlan = _s(j, 'onboarding_plan'),
        supportManual = _s(j, 'support_manual'),
        legalChecklist = _s(j, 'legal_checklist'),
        updatedAt = _s(j, 'updated_at');
}

class BusinessData {
  final Map<String,List<Map<String,dynamic>>> growth;
  final List<BizInfra> infrastructures;
  final List<BizModule> modules;
  final List<BizConnection> connections;
  final List<BizTool> tools;
  final List<BizStrategy> strategies;
  final List<BizOffer> offers;
  final List<BizAgent> agents;
  final List<BizPersona> personas;
  final List<BizBrand> brands;
  final List<BizSystem> systems;
  final List<BizManual> manuals;
  const BusinessData(
    this.infrastructures,
    this.modules,
    this.connections, [
    this.tools = const [],
    this.strategies = const [],
    this.offers = const [],
    this.agents = const [],
    this.systems = const [],
    this.personas = const [],
    this.brands = const [],
    this.growth = const {},
    this.manuals = const [],
  ]);

  List<BizConnection> connectionsOf(String infraId) => [
    for (final c in connections)
      if (c.infrastructureId == infraId) c,
  ];

  BizModule? module(String id) {
    for (final m in modules) {
      if (m.id == id) return m;
    }
    return null;
  }

  /// Módulos do banco que entregam [capability] (para sugerir o próximo encaixe).
  List<BizModule> providersOf(String capability) => [
    for (final m in modules)
      if (m.provides.contains(capability)) m,
  ];

  double get receitaTotal => infrastructures.where((i) => i.status == 'ativa').fold(0.0, (a, i) => a + i.revenue);
  double get custoTotal => infrastructures.where((i) => i.status == 'ativa').fold(0.0, (a, i) => a + i.monthlyCost);
}

class BusinessRepository {
  final ConvexClient client;
  BusinessRepository(this.client);

  Future<BusinessData> listar() async {
    final r = Map<String, dynamic>.from(await client.query('alinhamento:listBusiness', {}) as Map);
    List<T> rows<T>(String k, T Function(Map<String, dynamic>) f) => [
      for (final e in (r[k] as List? ?? const [])) f(Map<String, dynamic>.from(e as Map)),
    ];
    return BusinessData(
      rows('infrastructures', BizInfra.fromJson),
      rows('modules', BizModule.fromJson),
      rows('connections', BizConnection.fromJson),
      rows('tools', BizTool.fromJson),
      rows('strategies', BizStrategy.fromJson),
      rows('offers', BizOffer.fromJson),
      rows('agents', BizAgent.fromJson),
      rows('systems', BizSystem.fromJson),
      rows('personas', BizPersona.fromJson),
      rows('brands', BizBrand.fromJson),
      {for(final key in ['clients','journeys','proposals','results','finance','financial_periods','system_links','audit'])key:rows<Map<String,dynamic>>(key,(row)=>row)},
      rows('manuals', BizManual.fromJson),
    );
  }

  Future<String> salvar(String entity, Map<String, dynamic> data, {String? id}) async {
    final r = await client.mutation('alinhamento:saveBusiness', {'entity': entity, 'id': ?id, ...data}) as Map;
    return r['id'].toString();
  }

  /// Salva só uma camada da infraestrutura (plano e/ou inventário), sem reenviar o resto.
  Future<void> saveInfraLayer(
    String infraId,
    String layerId, {
    BizLayerPlan? plan,
    List<BizLayerItem>? items,
  }) async {
    await client.mutation('alinhamento:saveBusinessInfraLayer', {
      'id': infraId,
      'layer': layerId,
      if (plan != null)
        'plan': {'status': plan.status, 'plan': plan.plan, 'owner': plan.owner, 'evidence': plan.evidence},
      if (items != null) 'items': [for (final i in items) i.toJson()],
    });
  }

  Future<Map<String,dynamic>> growthAction(String action,Map<String,dynamic> data) async => Map<String,dynamic>.from(await client.mutation('alinhamento:$action',data) as Map);

  /// [force] só vale para módulos: desconecta das infraestruturas antes de excluir.
  Future<void> remover(String entity, String id, {bool force = false}) async {
    await client.mutation('alinhamento:removeBusiness', {'entity': entity, 'id': id, if (force) 'force': true});
  }

  Future<void> iniciar() async {
    await client.mutation('alinhamento:startBusiness', {});
  }

  Future<String> clonar(String id, String name) async {
    final r = await client.mutation('alinhamento:cloneBusiness', {'id': id, 'name': name}) as Map;
    return r['id'].toString();
  }

  Future<Map<String, dynamic>> agentInsights() async => Map<String, dynamic>.from(
    await client.query('alinhamento:agentInsights', {}) as Map,
  );
}

final businessRepositoryProvider = Provider((ref) => BusinessRepository(ref.watch(convexClientProvider)));
final businessProvider = FutureProvider.autoDispose((ref) => ref.watch(businessRepositoryProvider).listar());
final businessAgentInsightsProvider = FutureProvider.autoDispose<Map<String, dynamic>>(
  (ref) => ref.watch(businessRepositoryProvider).agentInsights(),
);

/// Payload completo para salvar a infraestrutura mexendo só em [commercial].
///
/// O servidor faz UPDATE de todos os campos e exige Mercado, Nicho, Dores, Mecanismo e Oferta
/// preenchidos; por isso reenviamos tudo o que já existe (camadas, arquitetura, KPI, receita) e
/// completamos a fundação vazia com um texto-base, em vez de apagar ou recusar o salvamento.
///
/// Sem [commercial], reenvia o atual. [mechanism] e [primaryKpi] substituem os valores existentes.
Map<String, dynamic> bizInfraPayload(
  BizInfra infra, {
  Map<String, dynamic>? commercial,
  String? mechanism,
  Map<String, dynamic>? primaryKpi,
}) {
  final f = infra.foundation.values;
  String keep(String k, String fallback) => (f[k] ?? '').trim().isNotEmpty ? f[k]!.trim() : fallback;
  return {
    'id': infra.id,
    ...f,
    'market': keep('market', 'Geral'),
    'niche': keep('niche', 'Operação AI-First'),
    'pains': keep('pains', 'Gargalos manuais e perda de clientes'),
    'mechanism': (mechanism ?? '').trim().isNotEmpty ? mechanism!.trim() : keep('mechanism', infra.name),
    'offer_definition': keep('offer_definition', '${infra.name} · Oferta Comercial'),
    'name': infra.name,
    'description': infra.description,
    'client': infra.client,
    'environment': infra.environment,
    'status': infra.status,
    'revenue': infra.revenue,
    'architecture': infra.rawArchitecture,
    'layers': {for (final e in infra.layers.entries) e.key: e.value.toJson()},
    'primary_kpi': primaryKpi ?? infra.primaryKpi,
    'commercial': commercial ??
        {
          'pricing_model': infra.commercial.pricingModel,
          'setup': infra.commercial.setup,
          'monthly': infra.commercial.monthly,
          'fee_percent': infra.commercial.feePercent,
          ...infra.commercial.growth,
        },
  };
}
