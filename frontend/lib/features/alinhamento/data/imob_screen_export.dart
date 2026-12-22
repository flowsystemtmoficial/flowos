import 'dart:convert';

import '../../imobgrowth/data/imob_plan_catalog.dart';
import 'bu_odisseia_io.dart' show kOdisseiaAlvos, odisseiaAlvos;
import 'business.dart';
import 'business_layers.dart';
import 'business_market.dart';
import 'company_map.dart';
import 'imob_market_map.dart';
import 'imob_niche_export.dart';
import 'imob_niche_map.dart';
import 'imob_playbook_builder.dart';
import 'infra_competitors.dart';
import 'meses.dart' show AnoRegistro;

/// O que uma tela exporta. O [json] volta pelo "Importar resposta" da própria tela.
class ImobExportDoc {
  final String title;

  /// Começo do nome do arquivo (ex.: `corretores_dores`).
  final String name;
  final String markdown;
  final String json;
  const ImobExportDoc({required this.title, required this.name, required this.markdown, required this.json});

  /// Ex.: corretores_dores_2026-12-21.pdf
  String fileName(DateTime now, String ext) {
    String two(int v) => v.toString().padLeft(2, '0');
    final slug = name
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9à-ÿ]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    return '${slug.isEmpty ? 'exportacao' : slug}_${now.year}-${two(now.month)}-${two(now.day)}.$ext';
  }
}

String _encode(Object? v) => const JsonEncoder.withIndent('  ').convert(v);

/// Documento com o título em `#` e o corpo; null quando não há nada preenchido.
ImobExportDoc? _doc(String title, String name, String body, Object? json) => body.trim().isEmpty
    ? null
    : ImobExportDoc(title: title, name: name, markdown: '# $title\n\n${body.trim()}\n', json: _encode(json));

String _section(ImobPlaybook playbook, String id) => playbook.sections.firstWhere((s) => s.id == id).body;

/// Dores do nicho em foco ([market] é a linha do mercado).
ImobExportDoc? imobPainsExport(CompanyRow market, MarketNiche niche, {required String label}) {
  final base = niche.toJson();
  return _doc(
    '$label · Dores · ${niche.name}',
    '${niche.name}_dores',
    _section(buildImobPlaybook(market: market, infra: null), 'dores'),
    {
      // Só o que a tela mostra; o restante do nicho não entra.
      'pain_map': base['pain_map'],
      'account': base['account'],
      'opportunity': {'stakeholders': (base['opportunity'] as Map)['stakeholders']},
      'solution': {
        'first_conversation_questions': (base['solution'] as Map)['first_conversation_questions'],
      },
    },
  );
}

Map<String, dynamic> _personaJson(BizPersona persona) => {
  'name': persona.name,
  'profile': persona.profile,
  'characteristics': persona.characteristics,
  'mindset_pains': persona.mindsetPains,
  'central_problem': persona.centralProblem,
  'inaction_cost': persona.inactionCost,
  'desires': persona.desires,
  'aspirations': persona.aspirations,
  'transformation': persona.transformation,
  'language_quotes': persona.languageQuotes,
  'objections': persona.objections,
  'triggers': persona.triggers,
  'channels': persona.channels,
  'communication_care': persona.communicationCare,
  'notes': persona.notes,
};

ImobExportDoc? imobPersonaExport(BizInfra infra, BizPersona? persona, {required String label}) {
  if (persona == null) return null;
  return _doc(
    '$label · Persona',
    '${label}_persona',
    _section(buildImobPlaybook(market: null, infra: infra, personas: [persona]), 'persona'),
    {
      'persona': _personaJson(persona),
    },
  );
}

ImobExportDoc? imobBrandExport(BizInfra infra, BizBrand? brand, {required String label}) {
  if (brand == null) return null;
  return _doc(
    '$label · Marca',
    '${label}_marca',
    _section(buildImobPlaybook(market: null, infra: infra, brands: [brand]), 'marca'),
    {
      'marca': {
        'name': brand.name,
        'voice_tone': brand.voiceTone,
        'personality': brand.personality,
        'keywords': brand.keywords,
        'service_terms': brand.serviceTerms,
        'avoid_terms': brand.avoidTerms,
        'master_message': brand.masterMessage,
        'commercial_message': brand.commercialMessage,
        'notes': brand.notes,
      },
    },
  );
}

String imobSheetBrl(Object? v) {
  final n = v is num ? v : num.tryParse('${v ?? ''}') ?? 0;
  final parts = n.toStringAsFixed(n % 1 == 0 ? 0 : 2).split('.');
  final intPart = parts[0].replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.');
  return 'R\$ $intPart${parts.length > 1 ? ',${parts[1]}' : ''}';
}

/// Preço da folha do corretor: o do plano oferecido ou, sem plano, o da oferta.
String imobSheetPrice(BizOffer o) {
  final plan = o.sheetPlan;
  if (plan == null) return o.price > 0 ? '${imobSheetBrl(o.price)} por mês' : '';
  final setup = num.tryParse('${plan['setup_price'] ?? 0}') ?? 0;
  final monthly = num.tryParse('${plan['monthly_price'] ?? 0}') ?? 0;
  return [
    if (setup > 0) '${imobSheetBrl(setup)} de entrada',
    if (monthly > 0) '${imobSheetBrl(monthly)} por mês',
  ].join(' + ');
}

String _bullets(Iterable<String> items) => items.map((i) => '- $i').join('\n');

String _labeled(List<(String, String)> pairs) =>
    [for (final (label, v) in pairs) if (v.trim().isNotEmpty) '- **$label:** ${v.trim()}'].join('\n');

/// Só `###`: `##` abre página nova no PDF, e a folha do corretor precisa caber em uma.
String _blocks(List<(String, String)> blocks) =>
    [for (final (title, body) in blocks) if (body.trim().isNotEmpty) '### $title\n\n${body.trim()}'].join('\n\n');

/// Folha de uma página que o corretor lê. Nada de custo, margem, CAC ou premissa; sem JSON.
/// [offers] já na ordem da tela: vale a primeira (a principal).
ImobExportDoc? imobOfferExport(BizInfra infra, List<BizOffer> offers, {required String label}) {
  final o = offers.firstOrNull;
  if (o == null) return null;
  final body = _offerSheet(o);
  if (body.isEmpty) return null;
  final title = o.name.isEmpty ? infra.name : o.name;
  return ImobExportDoc(title: title, name: '${label}_oferta', markdown: '# $title\n\n$body\n', json: '');
}

String _offerSheet(BizOffer o) => _blocks([
    (
      'Para quem é',
      [o.offerTarget, if (o.offerProblem.isNotEmpty) 'O problema: ${o.offerProblem}']
          .where((s) => s.isNotEmpty)
          .join('\n\n'),
    ),
    ('A promessa', [o.headline, o.differentiator].where((s) => s.isNotEmpty).join('\n\n')),
    (
      'O que está incluído',
      [_bullets(o.sheetItems), _labeled([('Bônus', o.sheetBonus)])].where((s) => s.isNotEmpty).join('\n'),
    ),
    (
      'Preço e garantia',
      _labeled([('Preço', imobSheetPrice(o)), ('Garantia', o.guarantee), ('Limite de uso', o.usageLimit)]),
    ),
    ('A conta de uma venda por ano', o.oneSaleMath),
    ('Como começar', _bullets(o.howToStart)),
  ]);

/// Documento interno: custos, lógica dos planos, premissas, mecanismo e piloto.
/// O JSON é o completo, que volta pelo "Importar" da tela.
ImobExportDoc? imobOfferEconomicsExport(BizInfra infra, List<BizOffer> offers,
    {MarketNiche? niche, required String label}) {
  final o = offers.firstOrNull;
  final solution = niche == null ? '' : imobSolutionMarkdown(niche);
  final mech = infra.uniqueMechanismData;
  String m(String k) => '${mech[k] ?? ''}';
  final body = [
    _blocks([
      if (o != null) ...[
        (
          'Custo, margem e aquisição',
          _labeled([
            ('Custo de entrega', o.fulfillmentCost),
            ('Margem bruta', o.grossMargin),
            ('CAC alvo', o.targetCac),
            ('Setup', o.setupFee),
            ('Mensalidade', o.managementRetainer),
          ]),
        ),
        (
          'A conta do retorno',
          _labeled([
            ('Resultados para se pagar', o.resultsToBreakeven),
            ('Quanto vale um novo cliente', o.newClientValue),
            ('Por que o retorno é óbvio', o.whyObvious),
          ]),
        ),
        (
          'Lógica dos planos',
          [
            for (final p in o.plans)
              '- **${p['name']}** (${p['model']}): ${imobSheetBrl(p['setup_price'])} de setup + '
                  '${imobSheetBrl(p['monthly_price'])} por mês. ${p['headline'] ?? ''}'
                  '${identical(p, o.sheetPlan) ? ' **Na oferta.**' : ''}',
          ].join('\n'),
        ),
        ('Premissas a validar', _bullets(o.assumptions)),
      ],
      (
        'Mecanismo',
        _labeled([
          ('Usa', m('one_liner_what')),
          ('Entra', m('one_liner_input')),
          ('Sai', m('one_liner_output')),
          ('Sem depender de', m('one_liner_old_way')),
        ]),
      ),
    ]),
    solution,
  ].where((s) => s.isNotEmpty).join('\n\n');
  return _doc('$label · Economia da oferta', '${label}_oferta_economia', body, {
    if (solution.isNotEmpty)
      'solucao': {
        for (final k in const ['what_to_sell', 'operation_steps', 'start_with_cut', 'track_result'])
          k: niche!.solution.toJson()[k],
      },
    'mecanismo': mech,
    if (o != null)
      'oferta': {
        'name': o.name,
        'description': o.description,
        'positioning': o.positioning,
        'personality': o.personality,
        'headline': o.headline,
        'expanded_promise': o.expandedPromise,
        'guarantee': o.guarantee,
        'pricing_model': o.pricingModel,
        'price': o.price,
        'deliverables': o.deliverables,
        'bonuses': o.bonuses,
        'one_sentence_offer': o.oneSentenceOffer,
        'plans': o.plans,
      },
  });
}

/// Modelo de cobrança salvo, mais "A conta" e os "Custos" do nicho em foco. Sem modelo salvo não há o que exportar.
ImobExportDoc? imobPricingExport(BizInfra infra, MarketNiche? focus, {required String label}) {
  final c = infra.commercial;
  if (c.pricingModel.isEmpty) return null;
  final account = focus?.account;
  final costs = focus?.costs.items ?? const <MarketCostItem>[];
  final hasAccount = account != null &&
      (account.monthlyOpportunities > 0 ||
          account.conversionImprovementPercent > 0 ||
          account.contributionMarginPerSale > 0);
  final body = [
    _section(buildImobPlaybook(market: null, infra: infra), 'precificacao'),
    if (hasAccount)
      '## A conta do nicho\n\n${imobJsonMarkdown({
            'oportunidades_por_mes': account.monthlyOpportunities,
            'melhora_de_conversao_percent': account.conversionImprovementPercent,
            'margem_por_venda': account.contributionMarginPerSale,
            'implantacao': account.implementationDescription,
            'recorrencia': account.recurrenceDescription,
          })}',
    if (costs.isNotEmpty)
      '## Custos do nicho\n\n${[
        for (final i in costs) '- **${i.name}** (${i.category}, ${i.recurrence}): R\$ ${i.amount.toStringAsFixed(2)}',
      ].join('\n')}',
  ].join('\n\n');
  return _doc('$label · Precificação', '${label}_precificacao', body, {
    'modelo_recomendado': c.pricingModel,
    'modelos': {
      c.pricingModel: {
        'setup': c.setup,
        'monthly': c.monthly,
        'fee_percent': c.feePercent,
        if ((c.growth['metric'] ?? '').isNotEmpty) 'metric': c.growth['metric'],
      },
    },
    if (hasAccount)
      'conta_do_nicho': {
        'oportunidades_mes': account.monthlyOpportunities,
        'melhora_conversao_percent': account.conversionImprovementPercent,
        'margem_por_venda': account.contributionMarginPerSale,
        'implantacao': account.implementationDescription,
        'recorrencia': account.recurrenceDescription,
      },
    if (costs.isNotEmpty)
      'custos': [
        for (final i in costs) {'categoria': i.category, 'nome': i.name, 'valor': i.amount, 'recorrencia': i.recurrence},
      ],
  });
}

ImobExportDoc? imobCompetitorsExport(CompetitorMap map, {required String label}) {
  if (map.concorrentes.isEmpty) return null;
  final json = map.toJson();
  return _doc('$label · Concorrentes', '${label}_concorrentes', imobJsonMarkdown(json), json);
}

/// Uma camada da infraestrutura: plano e inventário.
ImobExportDoc? imobLayerExport(BizInfra infra, String layerId, BizLayerPlan plan, {required String label}) {
  if (plan.plan.isEmpty && plan.items.isEmpty) return null;
  final layer = bizLayers.firstWhere((l) => l.id == layerId).name;
  return _doc(
    '$label · $layer',
    '${label}_$layerId',
    _section(buildImobPlaybook(market: null, infra: infra, onlyLayer: layerId), 'infra'),
    {
      'plano': {'texto': plan.plan, 'responsavel': plan.owner, 'evidencia': plan.evidence},
      'itens': [
        for (final i in plan.items)
          {
            'tipo': i.type,
            'nome': i.name,
            'descricao': i.description,
            'responsavel': i.owner,
            'status': i.status,
            'atributos': i.attrs,
          },
      ],
    },
  );
}

/// Banco de Módulos. Reimportar na mesma infra ignora os nomes que já existem; serve para levar a outra.
ImobExportDoc? imobModulesExport(List<BizModule> modules, {required String label}) {
  final items = [
    for (final m in modules)
      {
        'nome': m.name,
        'camada': m.layer,
        'tipo': m.kind,
        'descricao': m.description,
        'provedor': m.provider,
        'versao': m.version,
        'entregaveis': m.deliverables,
        'entrega': m.provides,
        'precisa': m.needs,
      },
  ];
  if (items.isEmpty) return null;
  return _doc('$label · Banco de Módulos', '${label}_modulos', imobJsonMarkdown(items), {'modulos': items});
}

/// Planos do site, como estão no rascunho da tela.
ImobExportDoc? imobSitePlansExport(ImobPlanCatalog catalog, {required String label}) {
  if (catalog.plans.isEmpty) return null;
  final json = {
    'desconto_anual_percent': (catalog.yearlyDiscount * 100).round(),
    'planos': [
      for (final p in catalog.plans)
        {
          'nome': p.name,
          'publico': p.audience,
          'mensalidade': p.monthlyPrice,
          'implantacao': p.setupPrice,
          'nota_implantacao': p.setupNote,
          'mais_popular': p.popular,
        },
    ],
    'recursos': [
      for (final r in catalog.rows)
        {
          'nome': r.label,
          'modulo_id': r.moduleId,
          'planos': {for (final p in catalog.plans) p.name: p.value(r.id).toJson()},
        },
    ],
    'adicionais': [
      for (final a in catalog.addons)
        {
          'nome': a.label,
          'descricao': a.description,
          'preco': a.price,
          'cobranca': a.billing,
          'icone': a.icon,
          'modulo_id': a.moduleId,
        },
    ],
  };
  return _doc('$label · Planos do site', '${label}_planos', imobJsonMarkdown(json), json);
}

/// Edição do nicho: o mesmo documento da tela do nicho, com o que está na tela (inclusive não salvo).
ImobExportDoc imobNicheDoc(CompanyRow market, MarketNiche niche, {required String label}) {
  final raw = market['details'];
  var details = <String, dynamic>{};
  try {
    details = companyRow(raw is String ? jsonDecode(raw) : raw);
  } catch (_) {
    // Sem detalhes legíveis: exporta só o que está no nicho.
  }
  final map = ImobNicheMap.fromDetails(details, niche.id);
  return ImobExportDoc(
    title: '$label · ${niche.name}',
    name: '${niche.name}_nicho',
    markdown: buildImobNicheMarkdown(niche, map, infraLabel: label),
    json: buildImobNicheJson(niche, map),
  );
}

/// Odisseia de uma BU/produto. [anos] = um item por ano a partir de [anoInicial] (null = não carregou).
ImobExportDoc? imobOdisseiaExport(List<AnoRegistro?> anos, {required int anoInicial, required String label}) {
  final out = <Map<String, dynamic>>[];
  for (var i = 0; i < anos.length; i++) {
    final a = anos[i];
    if (a == null) continue;
    final d = a.m('temasTrimestres');
    String s(String k) => '${d[k] ?? ''}'.trim();
    final trimestres = [
      for (var q = 1; q <= 4; q++)
        if (s('$q').isNotEmpty || kOdisseiaAlvos.any((t) => odisseiaAlvos(d, t.$1, q).isNotEmpty))
          {
            'trimestre': q,
            'tema': s('$q'),
            'papel': s('papel_$q'),
            'foco': s('foco_$q'),
            for (final (tipo, _) in kOdisseiaAlvos)
              if (odisseiaAlvos(d, tipo, q).isNotEmpty) tipo: odisseiaAlvos(d, tipo, q),
          },
    ];
    final meses = [
      for (var m = 1; m <= 12; m++)
        if ([s('mes_${m}_tema'), s('mes_${m}_marco'), s('mes_${m}_revisao')].any((v) => v.isNotEmpty))
          {'mes': m, 'tema': s('mes_${m}_tema'), 'marco': s('mes_${m}_marco'), 'revisao': s('mes_${m}_revisao')},
    ];
    final semanas = [
      for (var w = 1; w <= 53; w++)
        if (s('sem_${w}_alvo').isNotEmpty) {'semana': w, 'alvo': s('sem_${w}_alvo')},
    ];
    final tema = (a.s('palavra') ?? '').trim();
    if (tema.isEmpty && s('dir_ano').isEmpty && trimestres.isEmpty && meses.isEmpty && semanas.isEmpty) continue;
    out.add({
      'ano': anoInicial + i,
      'tema': tema,
      'direcao': s('dir_ano'),
      'trimestres': trimestres,
      'meses': meses,
      'semanas': semanas,
    });
  }
  if (out.isEmpty) return null;
  final body = [for (final a in out) '## ${a['ano']}\n\n${imobJsonMarkdown({...a}..remove('ano'))}'].join('\n\n');
  return _doc('Odisseia · $label', 'odisseia_$label', body, {'anos': out});
}

/// Visão geral do Mapeamento: mercado, concorrentes, nichos, dores e persona num documento só.
/// As partes vazias saem marcadas como não preenchidas; sem nenhuma, devolve null.
/// O JSON é para leitura (ou IA): a tela não reimporta.
ImobExportDoc? imobMappingExport(CompanyRow market, BizPersona? persona, {required String label}) {
  final raw = market['details'];
  var details = <String, dynamic>{};
  try {
    details = companyRow(raw is String ? jsonDecode(raw) : raw);
  } catch (_) {
    // Sem detalhes legíveis: o documento sai só com a persona.
  }
  final map = ImobMarketMap.fromDetails(details);
  final marketJson = map.toJson()..['jornada'] = [for (final s in map.jornada) if (!s.isEmpty) s.toJson()];
  final competitors = CompetitorMap.fromDetails(details);
  // Como na tela: só o nicho em foco entra.
  final structured = MarketStructuredData.fromDetails(details);
  final focus = structured.niches.where((n) => n.isEmFoco).toList();
  final playbook = buildImobPlaybook(
    market: {...market, 'details': {...details, ...structured.copyWith(niches: focus).toDetailsFields()}},
    infra: null,
    personas: [if (persona != null) persona],
  );
  final sections = [
    ('Mercado', imobJsonMarkdown(marketJson)),
    ('Concorrentes', competitors.concorrentes.isEmpty ? '' : imobJsonMarkdown(competitors.toJson())),
    ('Nicho em foco', _section(playbook, 'nichos')),
    ('Dores', _section(playbook, 'dores')),
    ('Persona', _section(playbook, 'persona')),
  ];
  if (sections.every((s) => s.$2.trim().isEmpty)) return null;
  return _doc(
    '$label · Mapeamento',
    '${label}_mapeamento',
    [for (final s in sections) '## ${s.$1}\n\n${s.$2.trim().isEmpty ? '_Ainda não preenchido._' : s.$2.trim()}'].join('\n\n'),
    {
      'mercado': marketJson,
      'concorrentes': competitors.toJson(),
      if (focus.isNotEmpty) 'nicho_em_foco': focus.first.toJson(),
      if (persona != null) 'persona': _personaJson(persona),
    },
  );
}

/// Visão geral do Posicionamento: marca, manuais e a folha da oferta num documento só (sem custo, margem
/// ou premissa). As partes vazias saem marcadas como não preenchidas; sem nenhuma, devolve null.
/// O JSON é para leitura (ou IA): a tela não reimporta.
ImobExportDoc? imobPositioningExport(BizInfra infra, BizBrand? brand, BizManual? manual, BizOffer? offer,
    {required String label}) {
  final playbook = buildImobPlaybook(
    market: null,
    infra: infra,
    brands: [if (brand != null) brand],
    manuals: [if (manual != null) manual],
  );
  final sections = [
    ('Marca', _section(playbook, 'marca')),
    ('Manuais', _section(playbook, 'manuais')),
    ('Oferta', offer == null ? '' : _offerSheet(offer)),
  ];
  if (sections.every((s) => s.$2.trim().isEmpty)) return null;
  return _doc(
    '$label · Posicionamento',
    '${label}_posicionamento',
    [for (final s in sections) '## ${s.$1}\n\n${s.$2.trim().isEmpty ? '_Ainda não preenchido._' : s.$2.trim()}'].join('\n\n'),
    {for (final s in sections) s.$1.toLowerCase(): s.$2.trim()},
  );
}
