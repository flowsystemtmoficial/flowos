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
import 'infra_connections.dart' show userAttrs;
import 'market_dossier.dart';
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
            'atributos': userAttrs(i.attrs),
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
ImobExportDoc? imobSitePlansExport(ImobPlanCatalog catalog, {required String label, String rationale = ''}) {
  if (catalog.plans.isEmpty) return null;
  final json = {
    'tipo_de_cobranca': catalog.plans.length == 1 ? 'preco_fixo' : 'planos',
    if (rationale.trim().isNotEmpty) 'justificativa': rationale.trim(),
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
  return _doc('$label · Precificação', '${label}_precificacao', imobJsonMarkdown(json), json);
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

/// Dossiê de mercado (Visão geral do Mapeamento): veredito, mercado, concorrentes, nichos, dores,
/// persona e fontes num documento só. As partes vazias saem marcadas como não preenchidas; sem
/// nenhuma, devolve null. O JSON é para leitura (ou IA): a tela não reimporta.
/// [withVerdict] falso deixa o veredito de fora: é o que vai no prompt que pede o veredito.
ImobExportDoc? imobMappingExport(CompanyRow market, BizPersona? persona,
    {required String label, bool withVerdict = true}) {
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
  final niches = MarketStructuredData.fromDetails(details).niches.where((n) => !n.isArquivado).toList()
    ..sort((a, b) => b.score.totalScore.compareTo(a.score.totalScore));
  final focus = niches.where((n) => n.isEmFoco).firstOrNull;
  final nicheMap = focus == null ? null : ImobNicheMap.fromDetails(details, focus.id);
  final dossier = MarketDossier.fromDetails(details);
  final playbook = buildImobPlaybook(
    market: {...market, 'details': details},
    infra: null,
    personas: [if (persona != null) persona],
  );
  // As fontes saem juntas no fim.
  final marketBody = imobJsonMarkdown({...marketJson}..remove('fontes'));
  final sections = [
    ('Mercado', marketBody),
    ('Concorrentes', _competitorsReport(competitors)),
    ('Nichos comparados', _nichesTable(niches)),
    ('Nicho em foco', focus == null ? '' : _focusChapters(focus, nicheMap!, label)),
    ('Dores e quanto custam', _section(playbook, 'dores')),
    ('Persona', _section(playbook, 'persona')),
  ];
  if (sections.every((s) => s.$2.trim().isEmpty)) return null;
  final all = [
    if (withVerdict) ('Veredito', _verdictReport(map.teseUmaLinha, dossier)),
    ...sections,
    ('Fontes', _sources([...map.fontes, ...?nicheMap?.fontes])),
    ('O que falta validar', _toValidate(map, focus, nicheMap, persona, withVerdict ? dossier.aValidar : const [])),
  ];
  var n = 0;
  return _doc(
    '$label · Dossiê de mercado',
    '${label}_dossie_de_mercado',
    [for (final s in all) '## ${++n}. ${s.$1}\n\n${s.$2.trim().isEmpty ? '_Ainda não preenchido._' : s.$2.trim()}']
        .join('\n\n'),
    {
      if (withVerdict && !dossier.isEmpty) 'veredito': dossier.toJson(),
      'mercado': marketJson,
      'concorrentes': competitors.toJson(),
      if (niches.isNotEmpty) 'nichos': [for (final n in niches) n.toJson()],
      if (nicheMap != null && !nicheMap.isEmpty) 'nicho_em_foco': nicheMap.toJson(),
      if (persona != null) 'persona': _personaJson(persona),
    },
  );
}

String _verdictReport(String thesis, MarketDossier d) {
  String list(String title, List<String> items) =>
      items.isEmpty ? '' : '### $title\n\n${items.map((e) => '- $e').join('\n')}';
  return [
    if (thesis.isNotEmpty) '- **Tese:** $thesis',
    if (d.verdictLabel.isNotEmpty)
      '- **Decisão:** ${d.verdictLabel}${d.atualizadoEm.isEmpty ? '' : ' (${d.atualizadoEm})'}',
    if (d.porQue.isNotEmpty) '- **Por quê:** ${d.porQue}',
    list('Riscos', d.riscos),
    list('Próximos passos', d.proximosPassos),
  ].where((s) => s.isNotEmpty).join('\n\n');
}

/// Tabela em Markdown (o PDF também desenha).
String _table(List<String> header, List<List<String>> rows) {
  String cell(String v) {
    final t = v.replaceAll('|', '/').replaceAll(RegExp(r'\s*\n\s*'), ' ').trim();
    return t.isEmpty ? '—' : t;
  }

  String line(List<String> cells) => '| ${cells.map(cell).join(' | ')} |';
  return [line(header), '|${'---|' * header.length}', for (final r in rows) line(r)].join('\n');
}

/// Quem tem, quem tem em parte e quem não tem a funcionalidade. Vazio quando ninguém foi avaliado.
String _featureLine(CompetitorFeature f, List<Competitor> list) {
  final key = f.nome.trim().toLowerCase();
  final parts = <String>[
    for (final (state, title) in const [('sim', 'Têm'), ('parcial', 'Parcial'), ('nao', 'Não têm')])
      if (list.any((c) => c.funcionalidades[key] == state))
        '$title: ${[for (final c in list) if (c.funcionalidades[key] == state) c.nome].join(', ')}',
    if (f.nos.isNotEmpty) 'Nós: ${kFeatureStates[f.nos]}',
  ];
  return parts.isEmpty ? '' : '- **${f.nome}:** ${parts.join(' · ')}';
}

String _competitorsReport(CompetitorMap map) {
  final list = map.concorrentes;
  if (list.isEmpty) return '';
  final features = [for (final f in map.funcionalidades) _featureLine(f, list)].where((s) => s.isNotEmpty).toList();
  final complaints = [
    for (final c in list)
      for (final r in c.reclamacoes)
        '- **${c.nome}:** ${[r.texto, r.fonte, r.url].where((e) => e.isNotEmpty).join(' · ')}',
  ];
  return [
    _table(
      ['Concorrente', 'A partir de', 'Ponto fraco', 'Brecha'],
      [for (final c in list) [c.nome, c.menorPreco, c.fraqueza, c.brecha]],
    ),
    if (features.isNotEmpty) '### Funcionalidades\n\n${features.join('\n')}',
    if (complaints.isNotEmpty) '### Reclamações dos clientes deles\n\n${complaints.join('\n')}',
  ].join('\n\n');
}

String _nichesTable(List<MarketNiche> niches) {
  if (niches.isEmpty) return '';
  String range(String a, String b) => [a.trim(), b.trim()].where((e) => e.isNotEmpty).toSet().join('–');
  return _table(
    ['Nicho', 'Score', 'Negócios', 'Vou cobrar (R\$)'],
    [
      for (final n in niches)
        [
          n.isEmFoco ? '${n.name} (em foco)' : n.name,
          n.score.evaluatedCount > 0 ? '${n.score.totalScore}/50' : '',
          range(n.marketData.numEmpresasMin, n.marketData.numEmpresasMax),
          [
            for (final t in n.marketData.tickets)
              if (t.min.isNotEmpty || t.max.isNotEmpty) '${range(t.min, t.max)} (${t.type})',
          ].join('; '),
        ],
    ],
  );
}

/// O documento do nicho sem o título, um nível abaixo e sem as fontes (saem no fim do dossiê).
String _focusChapters(MarketNiche niche, ImobNicheMap map, String label) {
  final lines = buildImobNicheMarkdown(niche, map, infraLabel: label).split('\n').skip(1);
  final out = <String>[];
  for (final line in lines) {
    if (RegExp(r'^## \d+\. Fontes$').hasMatch(line)) break;
    out.add(line.startsWith('## ') || line.startsWith('### ') ? '#$line' : line);
  }
  return '### ${niche.name}\n\n${out.join('\n').trim()}';
}

String _sources(List<ImobSource> sources) {
  final seen = <String>{};
  return [
    for (final f in sources)
      if (seen.add((f.url.isNotEmpty ? f.url : f.titulo).toLowerCase()))
        '- ${[f.titulo, f.ano, f.url].where((e) => e.isNotEmpty).join(' · ')}',
  ].join('\n');
}

/// Os itens do veredito mais o que o próprio cadastro mostra como estimativa ou sem prova.
String _toValidate(ImobMarketMap map, MarketNiche? focus, ImobNicheMap? nicheMap, BizPersona? persona,
    List<String> fromVerdict) {
  bool weak(String source) => source.trim().isEmpty || source.toLowerCase().contains('estimativa');
  return [
    for (final item in fromVerdict) '- $item',
    for (final s in map.contextoSetor)
      if (!s.isPlaceholder && weak(s.fonte)) '- Número sem fonte firme: ${s.valor} ${s.rotulo}',
    for (final g in nicheMap?.gastosHoje ?? const <ImobNicheSpend>[])
      if (weak(g.fonte)) '- Gasto atual sem fonte firme: ${g.item} ${g.valor}',
    for (final p in nicheMap?.dores ?? const <ImobNichePain>[])
      if (weak(p.evidencia)) '- Dor sem prova: ${p.titulo}',
    if (focus != null && focus.account.additionalContributionPerMonth > 0)
      '- A conta da perda por mês: confirmar volume, percentual e margem com clientes',
    if (persona != null) '- Persona, falas e objeções: confirmar em conversa com clientes',
  ].join('\n');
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
