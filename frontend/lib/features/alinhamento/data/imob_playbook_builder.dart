import 'dart:convert';

import 'business.dart';
import 'business_layers.dart';
import 'business_market.dart';
import 'company_map.dart';
import 'imob_market_map.dart';
import 'infra_connections.dart' show userAttrs;

/// Uma seção do Playbook ImobGrowth (Mercado, Nichos, Dores…), já em Markdown.
class ImobPlaybookSection {
  final String id, title;

  /// Corpo em Markdown, sem o título. Vazio quando a seção ainda não foi preenchida.
  final String body;
  const ImobPlaybookSection(this.id, this.title, this.body);

  bool get isEmpty => body.trim().isEmpty;
}

/// Playbook consolidado do ImobGrowth: todas as seções do menu numa peça só,
/// pronta para exportar (Markdown/PDF) ou colar numa IA.
class ImobPlaybook {
  final String title;
  final String generatedAt;
  final List<ImobPlaybookSection> sections;
  const ImobPlaybook({required this.title, required this.generatedAt, required this.sections});

  int get filledCount => sections.where((s) => !s.isEmpty).length;

  /// Markdown completo. [only] limita às seções escolhidas (ids); seções vazias
  /// aparecem como "_Ainda não preenchido._" para a IA saber o que falta.
  String toMarkdown({Set<String>? only, bool includeEmpty = true}) {
    final b = StringBuffer('# $title\n\n_Gerado em $generatedAt._\n');
    var n = 0;
    for (final s in sections) {
      if (only != null && !only.contains(s.id)) continue;
      if (s.isEmpty && !includeEmpty) continue;
      n++;
      b.write('\n## $n. ${s.title}\n\n');
      b.write(s.isEmpty ? '_Ainda não preenchido._\n' : '${s.body.trim()}\n');
    }
    return b.toString();
  }

  /// Instrução curta para colar no topo quando o conteúdo for enviado a uma IA.
  static const aiPreamble =
      'Você é meu estrategista de crescimento. Abaixo está o Playbook completo do ImobGrowth '
      '(mercado, nichos, dores, persona, marca, mecanismo/oferta, infraestrutura e precificação). '
      'Use SOMENTE estes dados como base, aponte lacunas e responda em português (pt-BR).\n\n---\n\n';

  /// Versão estruturada, útil para ferramentas que preferem JSON.
  String toJson({Set<String>? only}) => const JsonEncoder.withIndent('  ').convert({
        'titulo': title,
        'gerado_em': generatedAt,
        'secoes': [
          for (final s in sections)
            if (only == null || only.contains(s.id)) {'id': s.id, 'titulo': s.title, 'conteudo_markdown': s.body.trim()},
        ],
      });
}

const _kHiddenKeys = {'id', 'revision', 'persona_ids', 'infrastructure_ids', 'last_mapped_at', 'atualizado_em'};
const _kTitleKeys = ['name', 'nome', 'titulo', 'title', 'label', 'rotulo', 'etapa'];

String _today() {
  final d = DateTime.now();
  String p(int v) => v.toString().padLeft(2, '0');
  return '${p(d.day)}/${p(d.month)}/${d.year} ${p(d.hour)}:${p(d.minute)}';
}

String _label(String key) {
  final t = key.replaceAll('_', ' ').trim();
  return t.isEmpty ? key : t[0].toUpperCase() + t.substring(1);
}

bool _isBlank(Object? v) {
  if (v == null) return true;
  if (v is String) {
    final t = v.trim();
    return t.isEmpty || t == '—' || t == '-';
  }
  if (v is Iterable) return v.every(_isBlank);
  if (v is Map) return v.entries.every((e) => _kHiddenKeys.contains('${e.key}') || _isBlank(e.value));
  return false;
}

String _scalar(Object? v) {
  if (v is bool) return v ? 'Sim' : 'Não';
  if (v is num) return v == v.roundToDouble() ? v.round().toString() : v.toString();
  return '$v'.trim().replaceAll(RegExp(r'\s*\n\s*'), ' / ');
}

/// JSON → linhas de Markdown (lista com negrito nos rótulos). Pula vazios e ids internos.
List<String> _lines(Object? v, int depth) {
  final ind = '  ' * depth;
  final out = <String>[];
  if (v is Map) {
    for (final e in v.entries) {
      final k = '${e.key}';
      if (_kHiddenKeys.contains(k) || _isBlank(e.value)) continue;
      final val = e.value;
      if (val is Map || val is Iterable) {
        out.add('$ind- **${_label(k)}:**');
        out.addAll(_lines(val, depth + 1));
      } else {
        out.add('$ind- **${_label(k)}:** ${_scalar(val)}');
      }
    }
  } else if (v is Iterable) {
    var i = 0;
    for (final item in v) {
      if (_isBlank(item)) continue;
      i++;
      if (item is Map) {
        final titleKey = _kTitleKeys.where((k) => !_isBlank(item[k])).firstOrNull;
        final rest = {...item}..remove(titleKey);
        out.add('$ind- **${titleKey == null ? 'Item $i' : _scalar(item[titleKey])}**');
        out.addAll(_lines(rest, depth + 1));
      } else if (item is Iterable) {
        out.addAll(_lines(item, depth));
      } else {
        out.add('$ind- ${_scalar(item)}');
      }
    }
  } else if (!_isBlank(v)) {
    out.add('$ind- ${_scalar(v)}');
  }
  return out;
}

String _md(Object? v) => _lines(v, 0).join('\n');

/// JSON → lista Markdown, pulando vazios e ids internos.
String imobJsonMarkdown(Object? v) => _md(v);

/// Dores no formato enxuto; nicho ainda sem `pain_map` sai com o texto antigo.
String _painsMarkdown(MarketNiche n) {
  if (!n.painMap.hasContent) {
    final j = n.toJson();
    final old = [
      for (final k in const ['money_gap', 'opportunity', 'gap_analysis'])
        if (!_isBlank(j[k])) '### ${_label(k)}\n\n${_md(j[k])}',
    ];
    return old.isEmpty ? '' : ['_Nicho em foco: ${n.name}_', ...old].join('\n\n');
  }

  final a = n.account;
  final loss = a.additionalContributionPerMonth;
  final cost = [
    if (loss > 0)
      '- **Perda estimada por mês:** R\$ ${loss.round()}\n'
          '- **Conta:** ${_scalar(a.monthlyOpportunities)} leads × ${_scalar(a.conversionImprovementPercent)}% perdidos'
          ' × R\$ ${_scalar(a.contributionMarginPerSale)} de margem',
    if (n.painMap.premises.isNotEmpty) '- **Premissas:** ${_scalar(n.painMap.premises)}',
  ].join('\n');
  final talk = [
    for (final q in n.solution.firstConversationQuestions) '- $q',
    for (final d in n.opportunity.stakeholders)
      '- **Quem decide — ${d.role}**${d.perception.isEmpty ? '' : ': ${d.perception}'}',
  ].join('\n');

  return [
    '_Nicho em foco: ${n.name}_',
    '### As dores do lead',
    for (final p in n.painMap.pains)
      '#### ${p.title}\n\n${_fields([
        ('Quando acontece', p.moment),
        ('Como resolve hoje', p.today),
        ('O que se perde', p.loss),
      ])}',
    if (cost.isNotEmpty) '### Quanto custa\n\n$cost',
    if (talk.isNotEmpty) '### Primeira conversa\n\n$talk',
  ].join('\n\n');
}

/// Solução e piloto do nicho (saem junto de Mecanismo / Oferta).
String imobSolutionMarkdown(MarketNiche n) {
  final s = n.solution;
  final solution = [
    _fields([('O que vender', s.whatToSell)]),
    for (final step in s.operationSteps)
      if (step.description.isNotEmpty) '- **${step.code} · ${step.title}:** ${_scalar(step.description)}',
    for (final l in n.opportunity.valueLosses)
      if (l.aiInvestigation.isNotEmpty) '- **Ideia de IA (${l.title}):** ${_scalar(l.aiInvestigation)}',
  ].where((t) => t.isNotEmpty).join('\n');
  final pilot = _fields([('Recorte inicial', s.startWithCut), ('Como medir', s.trackResult)]);
  return [
    if (solution.isNotEmpty) '### Solução · ${n.name}\n\n$solution',
    if (pilot.isNotEmpty) '### Piloto · ${n.name}\n\n$pilot',
  ].join('\n\n');
}

Map<String, dynamic> _details(CompanyRow? market) {
  final raw = market?['details'];
  if (raw is String) {
    try {
      return companyRow(jsonDecode(raw));
    } catch (_) {
      return {};
    }
  }
  return companyRow(raw);
}

String _fields(Iterable<(String, String)> pairs) => [
      for (final (label, value) in pairs)
        if (!_isBlank(value)) '- **$label:** ${_scalar(value)}',
    ].join('\n');

/// Monta o Playbook a partir do que já está salvo no sistema. Função pura (sem rede):
/// quem chama entrega o mercado, a infra e as listas já carregadas.
ImobPlaybook buildImobPlaybook({
  required CompanyRow? market,
  required BizInfra? infra,
  List<BizPersona> personas = const [],
  List<BizBrand> brands = const [],
  List<BizOffer> offers = const [],
  List<BizManual> manuals = const [],
  String? generatedAt,
  String? onlyLayer, // limita a seção "infra" a uma camada
}) {
  final details = _details(market);
  final niches = market == null
      ? <MarketNiche>[]
      : (MarketStructuredData.fromDetails(details).niches.where((n) => !n.isArquivado).toList()
        ..sort((a, b) => a.isEmFoco == b.isEmFoco ? 0 : (a.isEmFoco ? -1 : 1)));
  final focus = niches.where((n) => n.isEmFoco).firstOrNull;

  // 1. Mercado
  final marketJson = ImobMarketMap.fromDetails(details).toJson();
  final updated = '${marketJson['atualizado_em'] ?? ''}'.trim();
  final marketBody = [
    if (updated.isNotEmpty) '_Atualizado em $updated._',
    _md(marketJson),
  ].where((s) => s.trim().isNotEmpty).join('\n\n');

  // 2. Nichos
  const painKeys = ['money_gap', 'opportunity', 'gap_analysis', 'solution', 'pain_map'];
  final nichesBody = niches.map((n) {
    final j = n.toJson();
    if (n.isEmFoco) {
      for (final k in painKeys) {
        j.remove(k);
      }
    }
    j.remove('status');
    return '### ${n.name}${n.isEmFoco ? ' (NICHO EM FOCO)' : ''}\n\n${_md(j)}';
  }).join('\n\n');

  // 3. Dores (nicho em foco)
  final painsBody = focus == null ? '' : _painsMarkdown(focus);

  // 4. Persona
  final infraId = infra?.id;
  bool mine(String id) => infraId == null || id == infraId;
  final persona = personas.where((p) => mine(p.infrastructureId) && p.status != 'arquivada').firstOrNull;
  final personaBody = persona == null
      ? ''
      : _fields([
          ('Nome', persona.name),
          ('Perfil', persona.profile),
          ('Características', persona.characteristics),
          ('Mentalidade e dores', persona.mindsetPains),
          ('Problema central', persona.centralProblem),
          ('Custo da inação', persona.inactionCost),
          ('Desejos', persona.desires),
          ('Aspirações', persona.aspirations),
          ('Transformação', persona.transformation),
          ('Linguagem (falas reais)', persona.languageQuotes),
          ('Objeções', persona.objections),
          ('Gatilhos de compra', persona.triggers),
          ('Canais', persona.channels),
          ('Cuidados de comunicação', persona.communicationCare),
          ('Notas', persona.notes),
        ]);

  // 5. Marca
  final brand = brands.where((b) => mine(b.infrastructureId) && b.status != 'arquivada').firstOrNull;
  final brandBody = brand == null
      ? ''
      : _fields([
          ('Nome', brand.name),
          ('Tom de voz', brand.voiceTone),
          ('Personalidade', brand.personality),
          ('Palavras que falam com o cliente', brand.keywords),
          ('Palavras que descrevem o serviço', brand.serviceTerms),
          ('Termos a evitar', brand.avoidTerms),
          ('Mensagem-mestra', brand.masterMessage),
          ('Mensagem comercial', brand.commercialMessage),
          ('Notas', brand.notes),
        ]);

  // Manuais: vendas, onboarding, suporte e jurídico
  final manual = manuals.where((m) => mine(m.infrastructureId)).firstOrNull;
  final manualBody = manual == null
      ? ''
      : [
          for (final (title, text) in [
            ('Roteiro de vendas', manual.salesScript),
            ('Plano de onboarding', manual.onboardingPlan),
            ('Manual de suporte', manual.supportManual),
            ('Checklist jurídico', manual.legalChecklist),
          ])
            if (!_isBlank(text))
              '### $title\n\n${text.split('\n').where((l) => !_isBlank(l)).map((l) => '- ${l.trim()}').join('\n')}',
        ].join('\n\n');

  // 6. Mecanismo / Oferta
  final mech = infra == null ? const <String, dynamic>{} : infra.uniqueMechanismData;
  final mechBody = _md(mech);
  final offerList = offers.where((o) => infraId == null || o.infrastructureId == infraId).toList()
    ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  final offerBody = offerList.map((o) {
    final fields = _fields([
      ('Categoria', o.category),
      ('Descrição', o.description),
      ('Posicionamento', o.positioning),
      ('Promessa (headline)', o.headline),
      ('Promessa expandida', o.expandedPromise),
      ('Preço', o.price > 0 ? 'R\$ ${_scalar(o.price)} (${o.pricingModel})' : ''),
      ('Garantia', o.guarantee),
      ('Notas', o.notes),
    ]);
    final extra = [
      if (o.deliverables.isNotEmpty) '- **Entregáveis:**\n${o.deliverables.map((e) => '  - $e').join('\n')}',
      if (o.bonuses.isNotEmpty) '- **Bônus:**\n${o.bonuses.map((e) => '  - $e').join('\n')}',
      if (o.plans.isNotEmpty) '- **Planos:**\n${_md(o.plans).split('\n').map((l) => '  $l').join('\n')}',
      if (!_isBlank(o.oneSentenceOffer)) '- **Oferta em uma frase:**\n${_lines(o.oneSentenceOffer, 1).join('\n')}',
    ];
    return '### ${o.name}\n\n${[fields, ...extra].where((s) => s.isNotEmpty).join('\n')}';
  }).join('\n\n');
  final offerFinal = [
    if (mechBody.isNotEmpty) '### Mecanismo único\n\n$mechBody',
    if (offerBody.isNotEmpty) offerBody,
    if (focus != null) imobSolutionMarkdown(focus),
  ].where((s) => s.isNotEmpty).join('\n\n');

  // 7. Infraestrutura (5 camadas)
  final infraBody = infra == null
      ? ''
      : bizLayers
          .where((spec) => onlyLayer == null || spec.id == onlyLayer)
          .map((spec) {
            final plan = infra.layers[spec.id];
            if (plan == null) return '';
            final head = _fields([
              ('Status', plan.status),
              ('Plano', plan.plan),
              ('Responsável', plan.owner),
              ('Evidência', plan.evidence),
            ]);
            final items = plan.items.map((i) {
              final attrs = _lines(userAttrs(i.attrs), 1).join('\n');
              final line = '- **${i.name}** (${i.type}, ${i.status})'
                  '${i.owner.isEmpty ? '' : ' — resp.: ${i.owner}'}'
                  '${i.description.isEmpty ? '' : ': ${_scalar(i.description)}'}';
              return attrs.isEmpty ? line : '$line\n$attrs';
            }).join('\n');
            if (head.isEmpty && items.isEmpty) return '';
            return '### ${spec.name}\n\n_${spec.purpose} — ${spec.principle}_\n\n${[head, if (items.isNotEmpty) '**Inventário:**\n$items'].where((s) => s.isNotEmpty).join('\n\n')}';
          })
          .where((s) => s.isNotEmpty)
          .join('\n\n');

  // 8. Precificação
  final c = infra?.commercial;
  final pricingBody = c == null || c.pricingModel.isEmpty && c.setup == 0 && c.monthly == 0 && c.feePercent == 0
      ? ''
      : [
          _fields([
            ('Modelo', c.pricingModelLabel),
            ('Setup', c.setup > 0 ? 'R\$ ${_scalar(c.setup)}' : ''),
            ('Mensalidade', c.monthly > 0 ? 'R\$ ${_scalar(c.monthly)}' : ''),
            ('Fee de performance', c.feePercent > 0 ? '${_scalar(c.feePercent)}%' : ''),
            ('Primeiro ano (fixo)', c.firstYearFixed > 0 ? 'R\$ ${_scalar(c.firstYearFixed)}' : ''),
          ]),
          _md(c.growth),
        ].where((s) => s.isNotEmpty).join('\n');

  return ImobPlaybook(
    title: 'Playbook ImobGrowth',
    generatedAt: generatedAt ?? _today(),
    sections: [
      ImobPlaybookSection('mercado', 'Mercado', marketBody),
      ImobPlaybookSection('nichos', 'Nichos', nichesBody),
      ImobPlaybookSection('dores', 'Dores', painsBody),
      ImobPlaybookSection('persona', 'Persona', personaBody),
      ImobPlaybookSection('marca', 'Marca', brandBody),
      ImobPlaybookSection('manuais', 'Manuais', manualBody),
      ImobPlaybookSection('oferta', 'Oferta', offerFinal),
      ImobPlaybookSection('infra', 'Infraestrutura', infraBody),
      ImobPlaybookSection('precificacao', 'Precificação', pricingBody),
    ],
  );
}
