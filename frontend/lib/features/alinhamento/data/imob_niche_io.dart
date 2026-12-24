import 'dart:convert';

import 'package:flow_os/features/imobgrowth/data/imob_plan_catalog.dart';

import 'business_layers.dart';
import 'business_market.dart';
import 'imob_infra_layer_catalog.dart';
import 'imob_market_map.dart' show extractAiJson;
import 'infra_connections.dart';
import 'infra_sector.dart';

part 'imob_connections_io.dart';
part 'imob_data_layer_io.dart';
part 'imob_modules_io.dart';
part 'imob_plans_io.dart';

/// Prompt e importação (via IA externa) dos Nichos, Dores e Persona do ImobGrowth.
///
/// A IA responde no mesmo formato JSON (chaves em snake_case) que os modelos de
/// `business_market.dart` já gravam, então importar é mesclar JSON e reconstruir o modelo.

/// Os 10 critérios do Niche Score (chave do JSON, rótulo, pergunta).
const kImobScoreCriteria = <(String, String, String)>[
  ('mercado_grande', 'Mercado grande', 'Há muitos negócios nesse nicho?'),
  ('mercado_crescendo', 'Mercado crescendo', 'O nicho está crescendo?'),
  ('capacidade_financeira', 'Capacidade financeira', 'Tem caixa para setup + assinatura?'),
  ('dor_frequente', 'Dor frequente', 'O problema aparece toda semana?'),
  ('dor_relevante', 'Dor relevante', 'Resolver gera ou economiza dinheiro de verdade?'),
  ('facil_encontrar', 'Fácil de encontrar', 'Dá para listar e achar esses negócios?'),
  ('facil_reunioes', 'Fácil de marcar reunião', 'Chega no decisor com facilidade?'),
  ('valor_mensuravel', 'Valor mensurável', 'O ganho aparece em números?'),
  ('ia_fecha_gap', 'IA fecha o gap', 'A IA resolve o problema central?'),
  ('potencial_recorrencia', 'Recorrência', 'Vira assinatura mensal?'),
];

int imobScoreOf(MarketNicheScore s, String key) => (s.toJson()[key] as int?) ?? 0;

String imobScoreLabel(int total) => total >= 40
    ? 'Excelente'
    : total >= 30
        ? 'Bom'
        : total >= 20
            ? 'Moderado'
            : total > 0
                ? 'Fraco'
                : 'Sem nota';

// ───────────────────────────── Mescla genérica de JSON ─────────────────────────────

bool _isBlank(Object? v) {
  if (v == null) return true;
  if (v is String) return v.trim().isEmpty;
  if (v is num) return v == 0;
  if (v is bool) return !v;
  if (v is List) return v.every(_isBlank);
  if (v is Map) return v.values.every(_isBlank);
  return false;
}

bool _isStepList(Object? v) => v is List && v.isNotEmpty && v.every((e) => e is Map && e.containsKey('code'));

/// Mescla [incoming] em [mine].
/// - Mesclar: mantém o que já está preenchido e só completa o vazio.
/// - Substituir: o que vier preenchido em [incoming] vence.
Object? mergeAiJson(Object? mine, Object? incoming, {bool replace = false}) {
  if (_isBlank(incoming)) return mine;
  if (mine is Map && incoming is Map) {
    return {
      ...mine,
      for (final e in incoming.entries) e.key: mergeAiJson(mine[e.key], e.value, replace: replace),
    };
  }
  // Etapas da operação (01..05): mescla por posição, preservando código e título.
  if (_isStepList(mine) && incoming is List) {
    final a = mine as List;
    return [
      for (var i = 0; i < a.length; i++)
        i < incoming.length && incoming[i] is Map
            ? mergeAiJson(a[i], {...(incoming[i] as Map)}..remove('code'), replace: replace)
            : a[i],
    ];
  }
  if (replace) return incoming;
  return _isBlank(mine) ? incoming : mine;
}

int _filledLeaves(Object? v) {
  if (v is Map) return v.values.fold(0, (s, e) => s + _filledLeaves(e));
  if (v is List) return v.fold(0, (s, e) => s + _filledLeaves(e));
  return _isBlank(v) ? 0 : 1;
}

/// Aplica as [sections] de [incoming] no nicho, mantendo id, status e o resto.
MarketNiche applyNicheJson(
  MarketNiche niche,
  Map<String, dynamic> incoming,
  List<String> sections, {
  bool replace = false,
}) {
  final base = niche.toJson();
  for (final key in sections) {
    if (incoming.containsKey(key)) base[key] = mergeAiJson(base[key], incoming[key], replace: replace);
  }
  base['id'] = niche.id;
  base['status'] = niche.status;
  return MarketNiche.fromJson(base);
}

// ───────────────────────────── Nicho: Market Data + Score ─────────────────────────────

const kImobNicheDataSections = ['description', 'why_market', 'why_now', 'market_data', 'score'];
const kImobPainSections = ['pain_map', 'account', 'opportunity', 'solution'];

/// Resultado de importação de um nicho (Market Data + Score, ou Dores).
class ImobNicheImport {
  final Map<String, dynamic> json;
  final List<String> sections;
  const ImobNicheImport(this.json, this.sections);

  static const _labels = {
    'description': 'Descrição',
    'why_market': 'Por que este mercado',
    'why_now': 'Por que agora',
    'market_data': 'Market Data',
    'score': 'Niche Score',
    'money_gap': 'Money Gap',
    'opportunity': 'Oportunidade',
    'gap_analysis': 'Gap Analysis',
    'solution': 'Solução',
    'pain_map': 'Dores',
    'account': 'Conta',
  };

  /// Nas Dores, `opportunity` traz só quem decide e `solution` só as perguntas.
  static const _painLabels = {'opportunity': 'Quem decide', 'solution': 'Perguntas'};

  Map<String, int> get counts {
    final pains = sections.contains('pain_map');
    return {
      for (final s in sections) (pains ? _painLabels[s] : null) ?? _labels[s] ?? s: _filledLeaves(json[s]),
    };
  }

  MarketNiche applyTo(MarketNiche niche, {bool replace = false}) =>
      applyNicheJson(niche, json, sections, replace: replace);

  /// Aceita o objeto do nicho direto ou dentro de `{"nicho": {...}}`.
  static ImobNicheImport parse(String text, List<String> sections) {
    var json = extractAiJson(text);
    if (json['nicho'] is Map) json = Map<String, dynamic>.from(json['nicho'] as Map);
    final account = json['account'];
    if (account is Map) {
      // "R$ 5.000" viraria zero no modelo e apagaria o número salvo.
      json['account'] = {
        for (final e in account.entries)
          '${e.key}': switch ('${e.key}') {
            'conversion_improvement_percent' => _cleanMoney(e.value) > 100 ? 100 : _cleanMoney(e.value),
            'monthly_opportunities' || 'contribution_margin_per_sale' => _cleanMoney(e.value),
            _ => e.value,
          },
      };
    }
    final result = ImobNicheImport(json, sections);
    if (result.counts.values.every((v) => v == 0)) {
      throw const FormatException('O JSON não tem nenhum campo esperado. Confira se a IA seguiu o formato do prompt.');
    }
    return result;
  }
}

/// Importação de vários nichos: atualiza os existentes (pelo nome) e cria os novos.
class ImobNichesImport {
  final List<Map<String, dynamic>> items;
  const ImobNichesImport(this.items);

  static ImobNichesImport parse(String text) {
    final json = extractAiJson(text);
    final raw = json['nichos'] ?? json['niches'];
    final items = [
      for (final e in (raw is List ? raw : const []))
        if (e is Map && '${e['name'] ?? ''}'.trim().isNotEmpty) Map<String, dynamic>.from(e),
    ];
    if (items.isEmpty) {
      throw const FormatException('Não encontrei a lista "nichos" com pelo menos um nicho com "name".');
    }
    return ImobNichesImport(items);
  }

  Map<String, int> countsAgainst(List<MarketNiche> current) {
    final names = current.map((n) => n.name.trim().toLowerCase()).toSet();
    final existing = items.where((i) => names.contains('${i['name']}'.trim().toLowerCase())).length;
    return {'Nichos novos': items.length - existing, 'Nichos atualizados': existing};
  }

  List<MarketNiche> applyTo(List<MarketNiche> current, {bool replace = false}) {
    final out = [...current];
    var seq = DateTime.now().microsecondsSinceEpoch;
    for (final item in items) {
      final name = '${item['name']}'.trim();
      final idx = out.indexWhere((n) => n.name.trim().toLowerCase() == name.toLowerCase());
      if (idx >= 0) {
        out[idx] = applyNicheJson(out[idx], item, kImobNicheDataSections, replace: replace);
      } else {
        final created = MarketNiche.createDefault(name: name).copyWith(id: 'niche_${seq++}');
        out.add(applyNicheJson(created, item, kImobNicheDataSections, replace: true));
      }
    }
    return out;
  }
}

/// Só um nicho pode estar em foco: marcar [focusId] devolve os outros "foco" para "ativo".
List<MarketNiche> setImobFocus(List<MarketNiche> niches, String focusId) => [
      for (final n in niches)
        n.id == focusId
            ? n.copyWith(status: 'foco')
            : (n.isEmFoco ? n.copyWith(status: 'ativo') : n),
    ];

// ───────────────────────────── Persona ─────────────────────────────

const kImobPersonaFields = <(String, String)>[
  ('name', 'Nome da persona'),
  ('profile', 'Perfil / cliente ideal'),
  ('characteristics', 'Características (uma por linha)'),
  ('mindset_pains', 'Mentalidade e dores'),
  ('central_problem', 'Problema central (uma linha)'),
  ('inaction_cost', 'Custo da inação (uma linha)'),
  ('desires', '3 desejos práticos (um por linha)'),
  ('aspirations', '1 ambição maior (uma linha)'),
  ('transformation', 'Transformação'),
  ('language_quotes', 'Como ela fala (uma frase por linha)'),
  ('objections', 'Objeções (uma por linha)'),
  ('triggers', 'Gatilhos de compra (um por linha)'),
  ('channels', 'Canais para alcançar a persona (um por linha)'),
  ('communication_care', 'Cuidados de comunicação (um por linha)'),
  ('notes', 'Observações (fontes e o que ainda é estimativa)'),
];

class ImobPersonaImport {
  final Map<String, String> values;
  const ImobPersonaImport(this.values);

  static String _text(Object? v) =>
      v is List ? v.map((e) => '$e'.trim()).where((e) => e.isNotEmpty).join('\n') : (v == null ? '' : '$v'.trim());

  static ImobPersonaImport parse(String text) {
    var json = extractAiJson(text);
    if (json['persona'] is Map) json = Map<String, dynamic>.from(json['persona'] as Map);
    final values = {for (final (k, _) in kImobPersonaFields) k: _text(json[k])};
    if (values.values.every((v) => v.isEmpty)) {
      throw const FormatException('O JSON não tem nenhum campo da persona. Confira se a IA seguiu o formato do prompt.');
    }
    return ImobPersonaImport(values);
  }

  Map<String, int> get counts => {'Campos preenchidos': values.values.where((v) => v.isNotEmpty).length};

  Map<String, String> applyTo(Map<String, String> current, {bool replace = false}) => {
        for (final (k, _) in kImobPersonaFields)
          k: replace
              ? ((values[k] ?? '').isNotEmpty ? values[k]! : (current[k] ?? ''))
              : ((current[k] ?? '').isNotEmpty ? current[k]! : (values[k] ?? '')),
      };
}

// ───────────────────────────── Marca ─────────────────────────────

/// Campos da marca (chave do JSON/banco, rótulo). Os de lista aceitam uma linha por item.
const kImobBrandFields = <(String, String)>[
  ('name', 'Nome da marca'),
  ('voice_tone', 'Tom de voz'),
  ('personality', 'Personalidade (uma por linha)'),
  ('keywords', 'Palavras que falam com o cliente (uma por linha)'),
  ('service_terms', 'Palavras que descrevem o serviço (uma por linha)'),
  ('avoid_terms', 'Palavras a evitar (uma por linha)'),
  ('master_message', 'Mensagem-mestra'),
  ('commercial_message', 'Mensagem comercial'),
  ('notes', 'Observações internas'),
];

class ImobBrandImport {
  final Map<String, String> values;

  /// Cor primária do app da infra (hex de 6 dígitos, sem #). Não faz parte do texto da marca; vazio = não veio.
  final String primaryColor;
  const ImobBrandImport(this.values, {this.primaryColor = ''});

  static String _hex(Object? v) {
    final hex = '${v ?? ''}'.trim().replaceFirst('#', '').toUpperCase();
    return RegExp(r'^[0-9A-F]{6}$').hasMatch(hex) ? hex : '';
  }

  static String _text(Object? v) =>
      v is List ? v.map((e) => '$e'.trim()).where((e) => e.isNotEmpty).join('\n') : (v == null ? '' : '$v'.trim());

  /// Aceita o objeto direto ou dentro de `{"marca": {...}}` / `{"brand": {...}}`.
  static ImobBrandImport parse(String text) {
    var json = extractAiJson(text);
    for (final wrapper in const ['marca', 'brand']) {
      if (json[wrapper] is Map) json = Map<String, dynamic>.from(json[wrapper] as Map);
    }
    final values = {for (final (k, _) in kImobBrandFields) k: _text(json[k])};
    final color = _hex(json['primary_color']);
    if (color.isEmpty && values.values.every((v) => v.isEmpty)) {
      throw const FormatException('O JSON não tem nenhum campo da marca. Confira se a IA seguiu o formato do prompt.');
    }
    return ImobBrandImport(values, primaryColor: color);
  }

  Map<String, int> get counts => {
        'Campos preenchidos': values.values.where((v) => v.isNotEmpty).length,
        if (primaryColor.isNotEmpty) 'Cor': 1,
      };

  /// Mesclar mantém o que já está preenchido; substituir deixa o que veio da IA vencer.
  /// O nome é exceção: o que vier da IA sempre vence.
  Map<String, String> applyTo(Map<String, String> current, {bool replace = false}) => {
        for (final (k, _) in kImobBrandFields)
          k: replace || k == 'name'
              ? ((values[k] ?? '').isNotEmpty ? values[k]! : (current[k] ?? ''))
              : ((current[k] ?? '').isNotEmpty ? current[k]! : (values[k] ?? '')),
      };
}

// ───────────────────────────── Manuais ─────────────────────────────

/// Os quatro manuais (chave do JSON/banco, rótulo). Cada um é um item por linha.
const kImobManualFields = <(String, String)>[
  ('sales_script', 'Roteiro de vendas'),
  ('onboarding_plan', 'Plano de onboarding'),
  ('support_manual', 'Manual de suporte'),
  ('legal_checklist', 'Checklist jurídico'),
];

/// Limite do servidor para cada manual.
const _kManualMaxLength = 10000;

class ImobManualImport {
  final Map<String, String> values;
  const ImobManualImport(this.values);

  static String _lines(Object? v) => _cleanText(v).split('\n').map((e) => e.trim()).where((e) => e.isNotEmpty).join('\n');

  /// Aceita o objeto direto ou dentro de `{"manuais": {...}}` / `{"manual": {...}}`.
  static ImobManualImport parse(String text) {
    var json = extractAiJson(text);
    for (final wrapper in const ['manuais', 'manual']) {
      if (json[wrapper] is Map) json = Map<String, dynamic>.from(json[wrapper] as Map);
    }
    final values = {for (final (k, _) in kImobManualFields) k: _lines(json[k])};
    if (values.values.every((v) => v.isEmpty)) {
      throw const FormatException('O JSON não tem nenhum dos manuais. Confira se a IA seguiu o formato do prompt.');
    }
    for (final (k, label) in kImobManualFields) {
      if (values[k]!.length > _kManualMaxLength) {
        throw FormatException('"$label" passou de $_kManualMaxLength caracteres. Peça à IA uma versão mais curta.');
      }
    }
    return ImobManualImport(values);
  }

  /// Itens (linhas) que vieram em cada manual.
  Map<String, int> get counts => {
        for (final (k, label) in kImobManualFields) label: values[k]!.isEmpty ? 0 : values[k]!.split('\n').length,
      };

  /// Mesclar mantém o manual já preenchido; substituir deixa o que veio da IA vencer.
  Map<String, String> applyTo(Map<String, String> current, {bool replace = false}) => {
        for (final (k, _) in kImobManualFields)
          k: replace
              ? ((values[k] ?? '').isNotEmpty ? values[k]! : (current[k] ?? ''))
              : ((current[k] ?? '').isNotEmpty ? current[k]! : (values[k] ?? '')),
      };
}

// ───────────────────────────── Mecanismo Único + Oferta ─────────────────────────────

const _kMechanismKeys = [
  'name_options',
  'chosen_name',
  'chosen_suffix',
  'why_different_new_approach',
  'why_different_hard_to_compare',
  'why_different_not_just_automation',
  'one_liner_mechanism',
  'one_liner_what',
  'one_liner_input',
  'one_liner_output',
  'one_liner_old_way',
];

const _kOfferScalarKeys = [
  'name',
  'description',
  'positioning',
  'personality',
  'headline',
  'expanded_promise',
  'guarantee',
];

const _kOfferPricingModels = {
  'recorrente_mensal', 'unico', 'setup_mais_mensal', 'por_performance', 'outro',
};

const _kOfferTextLimits = {'headline': 255, 'guarantee': 255, 'name': 160, 'positioning': 1000, 'personality': 1000};

String _cleanText(Object? v) =>
    v is List ? v.map((e) => '$e'.trim()).where((e) => e.isNotEmpty).join('\n') : (v == null ? '' : '$v'.trim());

List<String> _cleanList(Object? v) {
  final items = v is List ? v.map((e) => '$e') : '${v ?? ''}'.split(RegExp(r'[\n;]+'));
  return [for (final e in items) if (e.replaceFirst(RegExp(r'^\s*[-•*]\s*'), '').trim().isNotEmpty) e.replaceFirst(RegExp(r'^\s*[-•*]\s*'), '').trim()];
}

num _cleanMoney(Object? v) {
  if (v is num) return v < 0 ? 0 : v;
  final s = '${v ?? ''}'.replaceAll(RegExp(r'[^0-9,.\-]'), '');
  if (s.isEmpty) return 0;
  // "1.500,00" (pt-BR) ou "1500.50".
  // "9.000" (milhar pt-BR, sem vírgula) também é 9000.
  final thousands = RegExp(r'^\d{1,3}(\.\d{3})+$').hasMatch(s);
  final normalized = s.contains(',') ? s.replaceAll('.', '').replaceAll(',', '.') : (thousands ? s.replaceAll('.', '') : s);
  final n = num.tryParse(normalized) ?? 0;
  return n < 0 ? 0 : n;
}

Map<String, dynamic> _asMap(Object? v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

/// Resultado da importação do Mecanismo Único e da Oferta (uma resposta da IA com as duas partes).
class ImobMechanismOfferImport {
  final Map<String, dynamic> mechanism;
  final Map<String, dynamic> offer;

  /// Solução e piloto do nicho em foco (chaves de `MarketNicheSolution`).
  final Map<String, dynamic> solution;
  const ImobMechanismOfferImport(this.mechanism, this.offer, [this.solution = const {}]);

  /// Aceita `{"mecanismo": {...}, "oferta": {...}}` (também `mechanism`/`offer`).
  static ImobMechanismOfferImport parse(String text) {
    final json = extractAiJson(text);
    final rawMech = _asMap(json['mecanismo'] ?? json['mechanism'] ?? json['unique_mechanism']);
    final rawOffer = _asMap(json['oferta'] ?? json['offer']);

    final mech = <String, dynamic>{};
    for (final k in _kMechanismKeys) {
      if (k == 'name_options') {
        final list = _cleanList(rawMech[k]).take(5).toList();
        if (list.isNotEmpty) mech[k] = [...list, for (var i = list.length; i < 5; i++) ''];
      } else {
        final t = _cleanText(rawMech[k]);
        if (t.isNotEmpty) mech[k] = t;
      }
    }

    final offer = <String, dynamic>{};
    for (final k in _kOfferScalarKeys) {
      var t = _cleanText(rawOffer[k]);
      final limit = _kOfferTextLimits[k];
      if (limit != null && t.length > limit) t = t.substring(0, limit).trim();
      if (t.isNotEmpty) offer[k] = t;
    }
    var model = _cleanText(rawOffer['pricing_model']);
    if (model == 'mensal') model = 'recorrente_mensal';
    if (_kOfferPricingModels.contains(model)) offer['pricing_model'] = model;
    final price = _cleanMoney(rawOffer['price']);
    if (price > 0) offer['price'] = price;
    for (final k in const ['deliverables', 'bonuses']) {
      final l = _cleanList(rawOffer[k]);
      if (l.isNotEmpty) offer[k] = l;
    }
    final one = _asMap(rawOffer['one_sentence_offer']);
    final oneClean = <String, dynamic>{};
    for (final k in const ['target', 'problem', 'mechanism', 'result', 'old_method']) {
      final t = _cleanText(one[k]);
      if (t.isNotEmpty) oneClean[k] = t;
    }
    for (final (group, keys) in const [
      ('value_equation', ['problem_eliminated', 'result_created', 'financial_impact', 'why_now']),
      ('monetization', ['setup_fee', 'fulfillment_cost', 'target_cac', 'management_retainer', 'gross_margin']),
      ('roi_logic', ['results_to_breakeven', 'new_client_value', 'problem_value', 'why_obvious']),
    ]) {
      final src = _asMap(one[group]);
      final out = <String, dynamic>{};
      for (final k in keys) {
        final t = _cleanText(src[k]);
        if (t.isNotEmpty) out[k] = t;
      }
      if (out.isNotEmpty) oneClean[group] = out;
    }
    final rawPage = _asMap(one['client_page']);
    final page = <String, dynamic>{};
    for (final k in const ['plan_name', 'differentiator', 'usage_limit', 'one_sale_math', 'how_to_start', 'assumptions']) {
      final t = _cleanText(rawPage[k]);
      if (t.isNotEmpty) page[k] = t;
    }
    if (page.isNotEmpty) oneClean['client_page'] = page;
    if (oneClean.isNotEmpty) offer['one_sentence_offer'] = oneClean;

    final plans = <Map<String, dynamic>>[];
    for (final p in (rawOffer['plans'] is List ? rawOffer['plans'] as List : const [])) {
      final m = _asMap(p);
      final name = _cleanText(m['name']);
      if (name.isEmpty) continue;
      final pm = _cleanText(m['model']).toUpperCase();
      plans.add({
        'name': name.length > 120 ? name.substring(0, 120) : name,
        'model': const {'DIY', 'DWY', 'DFY'}.contains(pm) ? pm : 'DIY',
        'headline': _cleanText(m['headline']),
        'bullets': _cleanList(m['bullets']),
        'setup_price': _cleanMoney(m['setup_price']),
        'monthly_price': _cleanMoney(m['monthly_price']),
      });
    }
    if (plans.isNotEmpty) offer['plans'] = plans.take(12).toList();

    final rawSolution = _asMap(json['solucao'] ?? json['solution']);
    final solution = <String, dynamic>{};
    for (final k in const ['what_to_sell', 'start_with_cut', 'track_result']) {
      final t = _cleanText(rawSolution[k]);
      if (t.isNotEmpty) solution[k] = t;
    }
    final steps = rawSolution['operation_steps'];
    if (steps is List && steps.isNotEmpty) solution['operation_steps'] = steps;

    if (mech.isEmpty && offer.isEmpty && solution.isEmpty) {
      throw const FormatException(
          'O JSON não tem "mecanismo" nem "oferta". Confira se a IA seguiu o formato do prompt.');
    }
    return ImobMechanismOfferImport(mech, offer, solution);
  }

  Map<String, int> get counts => {
        'Mecanismo': _filledLeaves(mechanism),
        'Oferta': _filledLeaves(offer),
        'Planos': (offer['plans'] as List?)?.length ?? 0,
        'Solução e piloto': _filledLeaves(solution),
      };

  /// Mesclar mantém o que já está preenchido; substituir deixa o que veio da IA vencer.
  Map<String, dynamic> mergeMechanism(Map<String, dynamic> current, {bool replace = false}) =>
      Map<String, dynamic>.from(mergeAiJson(current, mechanism, replace: replace) as Map);

  /// [current] deve trazer as chaves do banco (snake_case), inclusive `one_sentence_offer` e `plans`.
  Map<String, dynamic> mergeOffer(Map<String, dynamic> current, {bool replace = false}) {
    final merged = Map<String, dynamic>.from(mergeAiJson(current, offer, replace: replace) as Map);
    // Planos: lista nova substitui a antiga só em "substituir"; senão só entra se não havia nenhum.
    final mine = current['plans'];
    if (!replace && mine is List && mine.isNotEmpty) merged['plans'] = mine;
    return merged;
  }
}

// ───────────────────────────── Prompts ─────────────────────────────

String _ctx({
  required String infraName,
  String mechanism = '',
  String offer = '',
  String marketSummary = '',
  bool basicOnly = false,
  InfraSector sector = kImobSector,
}) {
  if (basicOnly) {
    return '''INFRAESTRUTURA
- Nome: $infraName
- Setor: ${sector.sectorLine}
''';
  }
  String line(String label, String v) => v.trim().isEmpty ? '' : '- $label: ${v.trim()}\n';
  return '''INFRAESTRUTURA
- Nome: $infraName
- Setor: ${sector.sectorLine}
${line('Mecanismo', mechanism)}${line('Oferta', offer)}${line('Panorama do mercado', marketSummary)}- O que o produto já faz: ${sector.productDoes}
''';
}

String _rules(InfraSector sector) => '''REGRAS
- Dados do Brasil, com fonte e ano quando houver número. Se não der para comprovar, diga que é estimativa.
- Português do Brasil, direto e específico para o ${sector.sectorBr}.
- Responda SOMENTE com um JSON válido, sem texto antes ou depois, com exatamente as chaves do formato abaixo.
''';

const _scoreHelp = '''NICHE SCORE: nota inteira de 0 a 5 em cada critério (0 = não sei):
- mercado_grande: há muitos negócios nesse nicho?
- mercado_crescendo: o nicho está crescendo?
- capacidade_financeira: tem caixa para setup + assinatura?
- dor_frequente: o problema aparece toda semana?
- dor_relevante: resolver gera ou economiza dinheiro de verdade?
- facil_encontrar: dá para listar e achar esses negócios?
- facil_reunioes: chega no decisor com facilidade?
- valor_mensuravel: o ganho aparece em números?
- ia_fecha_gap: a IA resolve o problema central?
- potencial_recorrencia: vira assinatura mensal?
''';

Map<String, dynamic> _nicheDataExample(String name) => {
      'name': name,
      'description': 'O problema central do nicho em 1 a 2 frases.',
      'why_market': 'Por que este nicho vale a pena.',
      'why_now': 'Por que agora, em no máximo 2 frases.',
      'market_data': {
        'cidade_foco': 'Brasil (ou cidade/região)',
        'num_empresas_min': '10000',
        'num_empresas_max': '15000',
        'crescimento_min': '3',
        'crescimento_max': '6',
        'capacidade_min': '20',
        'capacidade_max': '60',
        'receita_min': '200000',
        'receita_max': '900000',
        'ltv_min': '1500',
        'ltv_max': '6000',
        'tickets': [
          {'label': 'Assinatura do serviço', 'type': 'Mensal', 'min': '99', 'max': '299'},
        ],
        'facilidade_encontrar': 'Onde e como achar esses negócios.',
        'facilidade_reunioes': 'Como chegar no decisor.',
        'potencial_economico': 'Quanto UM cliente do nicho ganha, em R\$.',
      },
      'score': {for (final (k, _, _) in kImobScoreCriteria) k: 3},
    };

const _marketDataHelp = '''MARKET DATA (só números nas faixas, sem "R\$" nem "%"):
- num_empresas_min/max: quantidade de negócios do nicho no Brasil ou na região
- crescimento_min/max: crescimento anual em % a.a.
- capacidade_min/max: clientes/atendimentos que um negócio atende por mês
- receita_min/max: faturamento anual típico de um negócio do nicho
- ltv_min/max: valor que um cliente da infraestrutura gera ao longo da retenção
- tickets: o preço que NÓS vamos cobrar, não o que eles já gastam (type: Único, Mensal ou Anual)
- potencial_economico: só o ganho do cliente, sem projeção do nosso faturamento
- why_now: no máximo 2 frases, sem macroeconomia (juros, crédito, portais), que já está no relatório de mercado
''';

/// Prompt para descobrir/mapear vários nichos do setor de uma vez.
///
/// Foca só nos nichos: não envia Mecanismo, Oferta, Panorama do mercado nem
/// "O que o produto já faz" (os parâmetros ficam só por compatibilidade).
String buildImobNichesPrompt({
  required String infraName,
  String mechanism = '',
  String offer = '',
  String marketSummary = '',
  List<String> existingNiches = const [],
  InfraSector sector = kImobSector,
}) {
  final example = const JsonEncoder.withIndent('  ').convert({
    'nichos': [_nicheDataExample(sector.nicheExample)],
  });
  final existing = existingNiches.isEmpty
      ? ''
      : 'Nichos que já mapeei (atualize-os pelo mesmo nome e sugira novos):\n${existingNiches.map((n) => '- $n').join('\n')}\n\n';
  return '''Você é um analista de mercado sênior do ${sector.sectorBr} e especialista em IA aplicada a vendas.

Mapeie de 4 a 8 NICHOS dentro do ${sector.sectorBr} e dê o Market Data e o Niche Score de cada um. Foque exclusivamente nos nichos (quem são, quantos são, quanto faturam e quanto pagariam), sem se prender a nenhum produto específico.

CONTEXTO
- Infraestrutura: $infraName
- Setor: ${sector.sectorLine}

$existing$_marketDataHelp
$_scoreHelp
${_rules(sector)}
$example
''';
}


/// Prompt de Market Data + Niche Score de um nicho.
String buildImobNichePrompt(
  MarketNiche niche, {
  required String infraName,
  String mechanism = '',
  String offer = '',
  InfraSector sector = kImobSector,
}) {
  final example = const JsonEncoder.withIndent('  ').convert(_nicheDataExample(niche.name));
  return '''Você é um analista de mercado sênior do ${sector.sectorBr} e especialista em IA aplicada a vendas.

Levante o MARKET DATA e o NICHE SCORE do nicho "${niche.name}"${niche.description.isEmpty ? '' : ' (${niche.description})'} para a infraestrutura abaixo.

${_ctx(infraName: infraName, mechanism: mechanism, offer: offer, sector: sector)}
$_marketDataHelp
$_scoreHelp
${_rules(sector)}
$example
''';
}

/// Prompt das Dores do nicho: as dores do atendimento ao lead, quanto custam e a primeira conversa.
String buildImobPainsPrompt(
  MarketNiche niche, {
  required String infraName,
  String mechanism = '',
  String offer = '',
  InfraSector sector = kImobSector,
}) {
  final example = const JsonEncoder.withIndent('  ').convert({
    'pain_map': {
      'pains': [
        {
          'title': 'a dor, em poucas palavras',
          'moment': 'quando ela acontece',
          'today': 'como o ${sector.customer} resolve hoje',
          'loss': 'o que se perde',
        },
      ],
      'premises': 'de onde vem cada número da conta, um por linha (fonte e ano, ou "estimativa")',
    },
    'account': {
      'monthly_opportunities': sector.exampleOpportunities,
      'conversion_improvement_percent': 10,
      'contribution_margin_per_sale': sector.exampleSaleMargin,
    },
    'opportunity': {
      'stakeholders': [
        {'role': 'quem decide a compra', 'perception': 'o que essa pessoa percebe'},
      ],
    },
    'solution': {
      'first_conversation_questions': ['pergunta para a primeira conversa'],
    },
  });
  return '''Você é um consultor sênior de vendas e operação no ${sector.sectorBr}.

Mapeie as DORES do nicho "${niche.name}"${niche.description.isEmpty ? '' : ' (${niche.description})'}: o que dá errado no atendimento ao lead, quanto isso custa por mês e o que perguntar na primeira conversa.

${_ctx(infraName: infraName, mechanism: mechanism, offer: offer, basicOnly: true, sector: sector)}
O QUE ENTRA
- Só dores ligadas ao atendimento do lead: resposta tardia, qualificação improvisada, falta de retomada e visita ou atendimento marcado que não acontece.
- Cada dor aparece UMA vez, em um item de "pains". Não repita a mesma dor com outras palavras.
- "account" é a conta da perda por mês: monthly_opportunities = ${sector.opportunityUnit} que UM ${sector.customer} recebe por mês; conversion_improvement_percent = percentual desses que vira venda perdida por causa das dores; contribution_margin_per_sale = quanto ele ganha (${sector.saleMarginHint}) por venda, em R\$. Só números, sem "R\$", "%" nem separador de milhar. Seja conservador.
- "stakeholders": só quem decide a compra, ou seja, o próprio ${sector.customer} e, se ele for associado a uma empresa, o dono dela.

O QUE NÃO ENTRA
- Solução, etapas, ideias de IA, piloto ou métricas.
- Dor que pede outro produto (ex.: preço na captação).
- Banco, proprietário, comprador ou outros que não decidem a compra.
- Caso de concorrente como prova: mostra que há concorrência, não que o ${sector.customer} sente a dor.

${_rules(sector)}
$example
''';
}

/// Prompt do Mecanismo Único + Oferta do ImobGrowth.
String buildImobMechanismOfferPrompt({
  required String infraName,
  String focusNiche = '',
  String personaSummary = '',
  String painSummary = '',
  String currentMechanism = '',
  InfraSector sector = kImobSector,
}) {
  final example = const JsonEncoder.withIndent('  ').convert({
    'mecanismo': {
      'name_options': [],
      'chosen_name': infraName,
      'chosen_suffix': '',
      'why_different_new_approach': 'o que existe de novo nessa abordagem',
      'why_different_hard_to_compare': 'por que é difícil de comparar com outras soluções',
      'why_different_not_just_automation': 'por que não é só automação',
      'one_liner_mechanism': infraName,
      'one_liner_what': 'o que o mecanismo usa (a tecnologia/método)',
      'one_liner_input': 'o que entra (a matéria-prima: ${sector.inputExample})',
      'one_liner_output': 'o que sai (o resultado concreto)',
      'one_liner_old_way': 'o método antigo de que o ${sector.customer} deixa de depender',
    },
    'oferta': {
      'name': 'nome da oferta',
      'description': 'o que é a oferta em 1 a 2 frases',
      'positioning': 'posicionamento em 1 a 2 frases (até 1000 caracteres)',
      'personality': 'personalidade da oferta (até 1000 caracteres)',
      'headline': 'promessa central em 1 frase (até 255 caracteres)',
      'expanded_promise': 'a promessa expandida, em um parágrafo',
      'pricing_model': 'setup_mais_mensal (ou: recorrente_mensal, unico, por_performance, outro)',
      'price': 297,
      'guarantee': 'garantia em 1 frase (até 255 caracteres)',
      'deliverables': ['o que o cliente recebe, um por item'],
      'bonuses': ['bônus, um por item'],
      'one_sentence_offer': {
        'target': 'para quem',
        'problem': 'qual problema',
        'mechanism': 'o próprio $infraName',
        'result': 'com qual resultado',
        'old_method': 'sem depender de quê',
        'value_equation': {
          'problem_eliminated': 'problema que deixa de existir',
          'result_created': 'resultado criado',
          'financial_impact': 'impacto financeiro em R\$',
          'why_now': 'por que agora',
        },
        'monetization': {
          'setup_fee': 'R\$ ...',
          'fulfillment_cost': 'R\$ ... por cliente/mês',
          'target_cac': 'R\$ ...',
          'management_retainer': 'R\$ ... por mês',
          'gross_margin': '... %',
        },
        'roi_logic': {
          'results_to_breakeven': 'quantos resultados pagam o investimento',
          'new_client_value': 'quanto vale um novo cliente para o ${sector.customer}',
          'problem_value': 'quanto o problema custa hoje',
          'why_obvious': 'por que o retorno é óbvio',
        },
        'client_page': {
          'plan_name': 'nome do único plano oferecido agora',
          'differentiator': 'uma frase curta: o que os outros fazem e o que a gente faz',
          'usage_limit': 'limite de uso do plano oferecido',
          'one_sale_math': 'custo do 1º ano contra uma venda a mais, em até 3 frases',
          'how_to_start': ['passo 1', 'passo 2', 'passo 3'],
          'assumptions': ['premissa interna que ainda precisa ser validada'],
        },
      },
      'plans': [
        {
          'name': 'Essencial',
          'model': 'DIY',
          'headline': 'para quem quer fazer sozinho',
          'bullets': ['o que está incluído'],
          'setup_price': 0,
          'monthly_price': 97,
        },
      ],
    },
    'solucao': {
      'what_to_sell': 'o que vender',
      'operation_steps': [
        for (final s in kEmptyOperationSteps) {'code': s.code, 'title': s.title, 'description': '...'},
      ],
      'start_with_cut': 'piloto: o recorte inicial',
      'track_result': 'piloto: as métricas que mostram o resultado',
    },
  });
  String line(String label, String v) => v.trim().isEmpty ? '' : '- $label: ${v.trim()}\n';
  return '''Você é um estrategista de ofertas e produto especializado em SaaS de IA para o ${sector.marketAnalyst}.

Defina o MECANISMO ÚNICO e a OFERTA da infraestrutura abaixo. O mecanismo é o "como" proprietário (nome comercial, frase de uma linha e por que é diferente). A oferta empacota a promessa, a equação de valor, a monetização, o ROI e os planos para vender ao ${sector.customer}.

${_ctx(infraName: infraName, basicOnly: true, sector: sector)}${line('Nicho em foco', focusNiche)}${line('Persona (cliente ideal)', personaSummary)}${line('Dores principais', painSummary)}${line('Mecanismo já definido', currentMechanism)}
DIRETRIZES
- O mecanismo É o próprio "$infraName". Não invente nome comercial nem sufixo (OS, SYSTEM, ENGINE…): use "$infraName" como nome e deixe name_options vazio.
- A frase do mecanismo segue: "O $infraName utiliza [o quê] para transformar [input] em [resultado], sem depender de [método antigo]".
- Preços em R\$ realistas para ${sector.customerSmall}; compare com o que o mercado cobra e explique a margem.
- Planos: modelo DIY (faz sozinho), DWY (feito junto) ou DFY (feito para o cliente). De 2 a 3 planos. Valores dos planos só em número, sem "R\$".
- A oferta vira uma folha de uma página para o ${sector.customer}: UMA só promessa (headline), sem repeti-la com outras palavras; "deliverables" com no máximo 5 itens; "bonuses" com no máximo 1, que ajude direto a vender; obrigação legal (LGPD) é parte do serviço, não bônus.
- Na folha não entram juros, crédito ou outro dado macroeconômico, nem estimativa de quanto o ${sector.customer} perde. Custo, margem e CAC ficam só em "monetization".
- "solucao": a operação de ponta a ponta nas cinco etapas, o recorte do piloto e como medi-lo.
- Não invente dados; quando for estimativa, diga que é estimativa.

${_rules(sector)}
$example
''';
}

/// Prompt da marca do ImobGrowth: tom de voz, personalidade, palavras e mensagens.
String buildImobBrandPrompt({
  required String infraName,
  String mechanism = '',
  String offer = '',
  String focusNiche = '',
  String personaSummary = '',
  InfraSector sector = kImobSector,
  /// Cor atual do app da infra (hex). Nulo = infra sem app: o prompt não pede cor.
  String? currentColor,
}) {
  final example = const JsonEncoder.withIndent('  ').convert({
    'name': infraName,
    if (currentColor != null) 'primary_color': 'hex de 6 dígitos, ex.: 1A2B3C',
    'voice_tone': 'Como a marca fala, em 2 a 4 linhas (formalidade, postura, o que nunca faz).',
    'personality': ['exatamente 3 traços da marca, um por item'],
    'keywords': ['3 a 5 expressões que falam com o ${sector.customer} e só esta marca diria'],
    'service_terms': ['3 a 6 palavras que descrevem o serviço'],
    'avoid_terms': ['4 a 8 palavras, clichês e promessas que a marca evita'],
    'master_message': 'A frase que resume a marca e a transformação, em 1 frase.',
    'commercial_message': 'Pitch de 2 a 4 linhas para o ${sector.customer}: o ganho concreto e o que deixa de fazer à mão.',
    'notes': 'Só princípios de relação e transparência com o cliente final, um por linha.',
  });
  String line(String label, String v) => v.trim().isEmpty ? '' : '- $label: ${v.trim()}\n';
  return '''Você é um estrategista de branding especializado no ${sector.marketAnalyst} e em produtos de IA para ${sector.customer}.

Defina a MARCA da infraestrutura abaixo: ${currentColor == null ? '' : 'cor primária, '}tom de voz, personalidade, palavras que usa e evita, mensagem-mestra e mensagem comercial. Vale para o site, o comercial, o WhatsApp e o Playbook, e é o que o ${sector.customer} leva consigo para falar com o cliente dele.

${_ctx(infraName: infraName, mechanism: mechanism, offer: offer, basicOnly: true, sector: sector)}${line('Nicho em foco', focusNiche)}${line('Persona (cliente ideal)', personaSummary)}
DIRETRIZES
- Marca para ${sector.customer}: confiável, prática e sem jargão de tecnologia.
- A IA ajuda o ${sector.customer} a vender mais; ela não o substitui. Evite promessas milagrosas.
- Palavras a evitar devem ser termos que baratearam a marca ou geram desconfiança neste setor.
- Listas (personalidade, palavras que falam com o cliente, que descrevem o serviço e a evitar): um array de textos, ou um por linha no mesmo texto.
- Não coloque em "notes" roteiro de vendas, onboarding, suporte nem regras jurídicas: isso fica nos Manuais.
- Nome: repita exatamente "$infraName". Não invente outro nome nem acrescente sufixo.
${currentColor == null ? '' : '- Cor primária (primary_color): a cor de destaque do app, em hex de 6 dígitos sem "#", que combine com a marca e o setor e seja legível sobre fundo escuro.${currentColor.trim().isEmpty ? '' : ' Cor atual: ${currentColor.trim()}.'}\n'}
${_rules(sector)}
$example
''';
}

/// Prompt dos manuais da infra: vendas, onboarding, suporte e jurídico numa resposta só.
/// [current] traz o texto salvo (chaves de [kImobManualFields]) para a IA melhorar em vez de recomeçar.
String buildImobManualsPrompt({
  required String infraName,
  String mechanism = '',
  String offer = '',
  String focusNiche = '',
  String personaSummary = '',
  String brandVoice = '',
  String masterMessage = '',
  String avoidTerms = '',
  Map<String, String> current = const {},
  InfraSector sector = kImobSector,
}) {
  final example = const JsonEncoder.withIndent('  ').convert({
    'sales_script': [
      'Abertura: a pergunta que faz o ${sector.customer} contar o problema',
      'Conta do ganho: como mostrar o retorno com os números dele',
      'Não prometer: o que o vendedor nunca garante',
    ],
    'onboarding_plan': ['Dia 1: o que é configurado e quem faz', 'Fim da semana 1: o que o painel já mostra'],
    'support_manual': ['Quando acontecer X: o que responder, o que verificar e quando escalar'],
    'legal_checklist': ['Regra que todo canal precisa respeitar (marque "validar" quando depender de advogado)'],
  });
  String line(String label, String v) => v.trim().isEmpty ? '' : '- $label: ${v.trim().replaceAll('\n', '; ')}\n';
  final saved = [
    for (final (k, label) in kImobManualFields)
      if ((current[k] ?? '').trim().isNotEmpty) '$label:\n${current[k]!.trim()}',
  ].join('\n\n');
  return '''Você é um especialista em vendas, sucesso do cliente e operação de SaaS de IA para o ${sector.marketAnalyst}.

Escreva os MANUAIS da infraestrutura abaixo: roteiro de vendas, plano de onboarding, manual de suporte e checklist jurídico. São usados pela equipe no dia a dia com o ${sector.customer}.

${_ctx(infraName: infraName, mechanism: mechanism, offer: offer, sector: sector)}${line('Nicho em foco', focusNiche)}${line('Persona (cliente ideal)', personaSummary)}${line('Tom de voz da marca', brandVoice)}${line('Mensagem-mestra', masterMessage)}${line('Palavras que a marca evita', avoidTerms)}${saved.isEmpty ? '' : '\nMANUAIS ATUAIS (melhore e complete, mantendo o que já funciona)\n$saved\n'}
DIRETRIZES
- Cada manual é uma lista: um item por texto do array, curto e acionável (o que fazer ou dizer), em ordem de execução. De 5 a 12 itens por manual.
- Roteiro de vendas: pergunta de abertura, diagnóstico, conta do ganho, objeções comuns, próximo passo e o que não prometer.
- Plano de onboarding: a primeira semana, dia a dia, o que o ${sector.customer} precisa enviar e o que o painel mostra.
- Manual de suporte: como atender, prazo de resposta, o que fazer quando cada coisa falha e quando escalar.
- Checklist jurídico: LGPD, consentimento, mensagens automáticas e regras do setor. Não invente lei, artigo ou número; o que depender de advogado termina com "(validar)".
- Só afirme o que o produto já faz; o resto vai em "o que não prometer".

${_rules(sector)}
$example
''';
}

/// Prompt da persona única do ImobGrowth.
String buildImobPersonaPrompt({
  required String infraName,
  String mechanism = '',
  String offer = '',
  String focusNiche = '',
  InfraSector sector = kImobSector,
}) {
  final example = const JsonEncoder.withIndent('  ').convert({
    for (final (k, label) in kImobPersonaFields)
      if (k != 'transformation') k: label, // juntada com desejos e ambição
  });
  return '''Você é um estrategista de marketing especializado no ${sector.marketAnalyst}.

Defina a PERSONA (cliente ideal) da infraestrutura abaixo: uma pessoa só, concreta, com nome fictício, contexto, dores, desejos e o jeito que ela fala.
${focusNiche.isEmpty ? '' : 'O nicho em foco é: $focusNiche.\n'}
${_ctx(infraName: infraName, mechanism: mechanism, offer: offer, basicOnly: true, sector: sector)}
Campos em lista (características, desejos, frases, objeções, gatilhos, canais, cuidados): um item por linha no mesmo texto, ou um array de textos.

FICHA CURTA
- Exatamente 3 desejos práticos e 1 ambição maior.
- Problema central e custo da inação: uma linha cada (o detalhe já está no mapa de dores).
- Descreva a pessoa, não o mercado: nada de estatísticas nacionais (juros, total de profissionais do setor, tempo médio de venda).
- Idade e família só entram se mudarem a mensagem de venda.

${_rules(sector)}
$example
''';
}

// ───────────────────────────── Precificação ─────────────────────────────

/// Os 4 modelos de monetização da Precificação (id gravado em `commercial.pricing_model`, rótulo).
const kImobPricingModels = <(String, String)>[
  ('projeto', 'Projeto'),
  ('setup_recorrencia', 'Setup + recorrência'),
  ('recorrencia_pura', 'Recorrência pura'),
  ('fixo_performance', 'Fixo + performance'),
];

String imobPricingModelLabel(String id) =>
    kImobPricingModels.where((m) => m.$1 == id).map((m) => m.$2).firstOrNull ?? id;

/// Resultado da importação da Precificação: modelo recomendado + valores de cada um dos 4 modelos.
class ImobPricingImport {
  final String recommended;
  final String rationale;
  final String metric;
  final Map<String, Map<String, num>> models; // id → {setup, monthly, fee_percent}
  final Map<String, String> notes; // id → justificativa
  final MarketNicheAccount? account; // "A conta" do nicho em foco
  final List<MarketCostItem> costs; // "Custos" do nicho em foco
  const ImobPricingImport({
    required this.recommended,
    required this.rationale,
    required this.metric,
    required this.models,
    required this.notes,
    this.account,
    this.costs = const [],
  });

  static MarketNicheAccount? _parseAccount(Object? raw) {
    final m = _asMap(raw);
    if (m.isEmpty) return null;
    var conv = _cleanMoney(m['melhora_conversao_percent'] ?? m['conversion_improvement_percent']).toDouble();
    if (conv > 100) conv = 100;
    final a = MarketNicheAccount(
      monthlyOpportunities: _cleanMoney(m['oportunidades_mes'] ?? m['monthly_opportunities']).toDouble(),
      conversionImprovementPercent: conv,
      contributionMarginPerSale: _cleanMoney(m['margem_por_venda'] ?? m['contribution_margin_per_sale']).toDouble(),
      implementationDescription: _cleanText(m['implantacao'] ?? m['implementation_description']),
      recurrenceDescription: _cleanText(m['recorrencia'] ?? m['recurrence_description']),
    );
    final empty = a.monthlyOpportunities <= 0 &&
        a.conversionImprovementPercent <= 0 &&
        a.contributionMarginPerSale <= 0 &&
        a.implementationDescription.isEmpty &&
        a.recurrenceDescription.isEmpty;
    return empty ? null : a;
  }

  static List<MarketCostItem> _parseCosts(Object? raw) {
    if (raw is! List) return const [];
    final out = <MarketCostItem>[];
    for (final e in raw.whereType<Map>()) {
      final m = _asMap(e);
      final amount = _cleanMoney(m['valor'] ?? m['amount']).toDouble();
      if (amount <= 0) continue;
      final cat = _cleanText(m['categoria'] ?? m['category']);
      final rec = _cleanText(m['recorrencia'] ?? m['recurrence']).toLowerCase();
      out.add(MarketCostItem(
        id: '${DateTime.now().microsecondsSinceEpoch}_${out.length}',
        category: kCostCategories.contains(cat) ? cat : 'Outros',
        name: _cleanText(m['nome'] ?? m['name']),
        amount: amount,
        recurrence: rec.startsWith('uni') || rec.startsWith('pont') ? 'unico' : 'mensal',
      ));
    }
    return out;
  }

  bool get hasNicheData => account != null || costs.isNotEmpty;

  /// Aplica "A conta" e os "Custos" ao nicho em foco.
  /// Mesclar: só preenche o que o nicho ainda não tem. Substituir: a IA vence.
  MarketNiche applyToNiche(MarketNiche niche, {bool replace = false}) {
    final a = niche.account;
    final accountEmpty = a.monthlyOpportunities <= 0 &&
        a.conversionImprovementPercent <= 0 &&
        a.contributionMarginPerSale <= 0;
    final useAccount = account != null && (replace || accountEmpty);
    final useCosts = costs.isNotEmpty && (replace || !niche.costs.hasContent);
    return niche.copyWith(
      account: useAccount ? account : null,
      costs: useCosts ? MarketNicheCosts(costs) : null,
    );
  }

  static ImobPricingImport parse(String text) {
    final json = extractAiJson(text);
    final rawModels = _asMap(json['modelos'] ?? json['models']);
    final ids = {for (final m in kImobPricingModels) m.$1};

    final models = <String, Map<String, num>>{};
    final notes = <String, String>{};
    for (final id in ids) {
      final m = _asMap(rawModels[id]);
      if (m.isEmpty) continue;
      final setup = _cleanMoney(m['setup']);
      final monthly = _cleanMoney(m['monthly'] ?? m['mensal']);
      var fee = _cleanMoney(m['fee_percent'] ?? m['performance_percent']);
      if (fee > 100) fee = 100;
      // Cada modelo só usa os campos que fazem sentido para ele.
      final values = switch (id) {
        'projeto' => <String, num>{'setup': setup, 'monthly': 0, 'fee_percent': 0},
        'setup_recorrencia' => <String, num>{'setup': setup, 'monthly': monthly, 'fee_percent': 0},
        'recorrencia_pura' => <String, num>{'setup': 0, 'monthly': monthly, 'fee_percent': 0},
        _ => <String, num>{'setup': 0, 'monthly': monthly, 'fee_percent': fee},
      };
      if (values['setup']! <= 0 && values['monthly']! <= 0) continue;
      models[id] = values;
      final why = _cleanText(m['justificativa'] ?? m['rationale']);
      if (why.isNotEmpty) notes[id] = why;
    }

    var recommended = _cleanText(json['modelo_recomendado'] ?? json['recommended_model']);
    if (!models.containsKey(recommended)) recommended = models.keys.firstOrNull ?? '';

    if (models.isEmpty) {
      throw const FormatException(
          'O JSON não tem valores em "modelos". Confira se a IA seguiu o formato do prompt.');
    }
    return ImobPricingImport(
      recommended: recommended,
      rationale: _cleanText(json['justificativa'] ?? json['rationale']),
      metric: _cleanText(_asMap(rawModels['fixo_performance'])['metric'] ?? _asMap(rawModels['fixo_performance'])['metrica']),
      models: models,
      notes: notes,
      account: _parseAccount(json['conta_do_nicho'] ?? json['account']),
      costs: _parseCosts(json['custos'] ?? json['costs']),
    );
  }

  Map<String, int> get counts => {
        'Modelos com valores': models.length,
        'Modelo recomendado': recommended.isEmpty ? 0 : 1,
        'Justificativas': notes.length + (rationale.isEmpty ? 0 : 1),
        'A conta do nicho': account == null ? 0 : 1,
        'Custos do nicho': costs.length,
      };

  /// Monta o `commercial` da infraestrutura com o modelo recomendado.
  /// Mesclar: não mexe se a infra já tem modelo definido. Substituir: a IA vence.
  /// Devolve null quando não há o que alterar.
  Map<String, dynamic>? applyTo(Map<String, dynamic> current, {bool replace = false}) {
    final hasModel = '${current['pricing_model'] ?? ''}'.isNotEmpty;
    if (hasModel && !replace) return null;
    final v = models[recommended]!;
    final setup = v['setup']!.toDouble();
    final monthly = v['monthly']!.toDouble();
    final fee = v['fee_percent']!.toDouble();
    String brl(double n) => 'R\$ ${n.round()}';
    final parts = [
      if (setup > 0) 'Setup ${brl(setup)}',
      if (monthly > 0) 'Recorrência ${brl(monthly)}/mês',
      if (fee > 0) '${fee.toStringAsFixed(fee % 1 == 0 ? 0 : 1)}% performance',
    ];
    final why = [notes[recommended] ?? '', rationale].where((e) => e.isNotEmpty).join(' ');
    return {
      ...current,
      'pricing_model': recommended,
      'setup': setup,
      'monthly': monthly,
      'fee_percent': fee,
      'growth_goal': 'Modelo ${imobPricingModelLabel(recommended).toUpperCase()}: ${parts.join(' + ')}.${why.isEmpty ? '' : ' $why'}',
      if (recommended == 'fixo_performance' && metric.isNotEmpty) 'metric': metric,
    };
  }
}

/// Prompt da Precificação: recomenda um dos 4 modelos e dá os valores de cada um.
String buildImobPricingPrompt({
  required String infraName,
  String mechanism = '',
  String offer = '',
  String focusNiche = '',
  String nicheEconomics = '',
  String currentPricing = '',
  String modules = '',
  String sitePlans = '',
  String foundation = '',
  String clientsRevenue = '',
  InfraSector sector = kImobSector,
}) {
  final example = const JsonEncoder.withIndent('  ').convert({
    'modelo_recomendado': 'setup_recorrencia (ou: projeto, recorrencia_pura, fixo_performance)',
    'justificativa': 'por que este modelo é o melhor para este nicho agora, em 2 a 4 frases',
    'modelos': {
      'projeto': {'setup': 9000, 'justificativa': 'por que esse valor'},
      'setup_recorrencia': {'setup': 3000, 'monthly': 497, 'justificativa': 'por que esses valores'},
      'recorrencia_pura': {'monthly': 797, 'justificativa': 'por que esse valor'},
      'fixo_performance': {
        'monthly': 297,
        'fee_percent': 5,
        'metric': 'a variável que a infraestrutura controla (ex.: ${sector.performanceExample})',
        'justificativa': 'por que esses valores',
      },
    },
    'conta_do_negocio': {
      'custo_operacao_cliente_mes': 'R\$ ... para operar um cliente por mês (IA, hospedagem, suporte)',
      'margem_bruta_percent': '... %',
      'cac_alvo': 'R\$ ...',
      'payback_meses': '... meses para recuperar o CAC',
      'clientes_para_meta': 'quantos clientes para chegar a R\$ 10 mil/mês de recorrência',
    },
    'faixa_de_mercado': 'o que concorrentes e soluções parecidas cobram (com fonte; se for estimativa, diga)',
    'conta_do_nicho': {
      'oportunidades_mes': sector.exampleOpportunities,
      'melhora_conversao_percent': 10,
      'margem_por_venda': sector.exampleSaleMargin,
      'implantacao': 'o que é feito na implantação para este nicho',
      'recorrencia': 'o que é entregue todo mês para este nicho',
    },
    'custos': [
      {'categoria': 'Equipe (ou: Aluguel / estrutura, Equipamentos, Marketing, Outros)', 'nome': 'Suporte e acompanhamento', 'valor': 400, 'recorrencia': 'mensal (ou: unico)'},
    ],
  });
  String line(String label, String v) => v.trim().isEmpty ? '' : '- $label: ${v.trim()}\n';
  final builtLines = '${line('Módulos ativos (Banco de Módulos)', modules)}${line('Planos e adicionais já montados no site', sitePlans)}'
      '${line('Fundação (mercado, nicho e dores)', foundation)}${line('Clientes e receita hoje', clientsRevenue)}';
  final built = builtLines.isEmpty ? '' : '\nO QUE JÁ ESTÁ CONSTRUÍDO\n$builtLines';
  return '''Você é um estrategista de precificação de SaaS e serviços de IA para o ${sector.marketAnalyst}.

Precifique a infraestrutura abaixo. Compare os 4 MODELOS DE MONETIZAÇÃO, ESCOLHA UM (o melhor para mim agora) e dê os valores de cada um, pensando em ${sector.customerSmall}. Considere capacidade de pagamento do nicho, o valor que a infraestrutura gera para o cliente, o custo de operar e a margem do fundador.

${_ctx(infraName: infraName, basicOnly: true, sector: sector)}${line('Mecanismo', mechanism)}${line('Oferta', offer)}${line('Nicho em foco', focusNiche)}${line('Conta e mercado do nicho', nicheEconomics)}${line('Precificação atual', currentPricing)}${built}
OS 4 MODELOS
- projeto: o cliente paga a implantação uma vez, sem mensalidade. Só "setup" (faixa típica ${sector.projectSetupRange}, ajuste ao porte do ${sector.customer}).
- setup_recorrencia: implantação + mensalidade. "setup" e "monthly".
- recorrencia_pura: sem setup, a implantação está na oferta. Só "monthly".
- fixo_performance: base fixa mensal + percentual do resultado. "monthly", "fee_percent" (5 a 30) e "metric".

DIRETRIZES
- Valores em R\$ realistas para o ${sector.customer}; compare com o que o mercado cobra e explique a margem.
- Valores dos campos setup, monthly e fee_percent: só número, sem "R\$" nem "%".
- Escolha UM modelo em "modelo_recomendado" e justifique com base no que já está construído (módulos, planos, clientes, receita). Preencha os 4 só como comparação curta.
- conta_do_nicho: o ganho mensal que a infraestrutura gera para UM cliente do nicho em foco. oportunidades_mes = ${sector.opportunityUnit} que ele recebe por mês; melhora_conversao_percent = quanto a infra aumenta o fechamento (só número); margem_por_venda = quanto ele ganha (${sector.saleMarginHint}) em cada venda fechada, em R\$. Use números conservadores e diga que são estimativas na justificativa.
- custos: o que custa operar um cliente deste nicho (IA, hospedagem, suporte, ferramentas). Cada item com categoria (Equipe, Aluguel / estrutura, Equipamentos, Marketing ou Outros), nome, valor em R\$ (só número) e recorrencia (mensal ou unico).
- Não invente dados; quando for estimativa, diga que é estimativa.

${_rules(sector)}
$example
''';
}
