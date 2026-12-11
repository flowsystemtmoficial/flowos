import 'dart:convert';

import 'business_market.dart';
import 'imob_market_map.dart' show extractAiJson;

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
const kImobPainSections = ['money_gap', 'opportunity', 'gap_analysis', 'solution'];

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
  };

  Map<String, int> get counts => {for (final s in sections) _labels[s] ?? s: _filledLeaves(json[s])};

  MarketNiche applyTo(MarketNiche niche, {bool replace = false}) =>
      applyNicheJson(niche, json, sections, replace: replace);

  /// Aceita o objeto do nicho direto ou dentro de `{"nicho": {...}}`.
  static ImobNicheImport parse(String text, List<String> sections) {
    var json = extractAiJson(text);
    if (json['nicho'] is Map) json = Map<String, dynamic>.from(json['nicho'] as Map);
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
  ('central_problem', 'Problema central'),
  ('inaction_cost', 'Custo da inação'),
  ('desires', 'Desejos'),
  ('aspirations', 'Aspirações'),
  ('transformation', 'Transformação'),
  ('language_quotes', 'Como ela fala (uma frase por linha)'),
  ('objections', 'Objeções (uma por linha)'),
  ('notes', 'Observações'),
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

// ───────────────────────────── Prompts ─────────────────────────────

String _ctx({required String infraName, String mechanism = '', String offer = '', String marketSummary = ''}) {
  String line(String label, String v) => v.trim().isEmpty ? '' : '- $label: ${v.trim()}\n';
  return '''INFRAESTRUTURA
- Nome: $infraName
- Setor: mercado imobiliário brasileiro (corretores autônomos e imobiliárias)
${line('Mecanismo', mechanism)}${line('Oferta', offer)}${line('Panorama do mercado', marketSummary)}- O que o produto já faz: app do corretor para cadastrar imóveis, site-catálogo com a marca do corretor, contato pelo WhatsApp e painel com os imóveis.
''';
}

const _rules = '''REGRAS
- Dados do Brasil, com fonte e ano quando houver número. Se não der para comprovar, diga que é estimativa.
- Português do Brasil, direto e específico para o setor imobiliário.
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
      'why_now': 'Por que agora.',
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
        'potencial_economico': 'Resumo do potencial em R\$.',
      },
      'score': {for (final (k, _, _) in kImobScoreCriteria) k: 3},
    };

const _marketDataHelp = '''MARKET DATA (só números nas faixas, sem "R\$" nem "%"):
- num_empresas_min/max: quantidade de negócios do nicho no Brasil ou na região
- crescimento_min/max: crescimento anual em % a.a.
- capacidade_min/max: clientes/atendimentos que um negócio atende por mês
- receita_min/max: faturamento anual típico de um negócio do nicho
- ltv_min/max: valor que um cliente do ImobGrowth gera ao longo da retenção
- tickets: o que eles pagariam (type: Único, Mensal ou Anual)
''';

/// Prompt para descobrir/mapear vários nichos do setor de uma vez.
String buildImobNichesPrompt({
  required String infraName,
  String mechanism = '',
  String offer = '',
  String marketSummary = '',
  List<String> existingNiches = const [],
}) {
  final example = const JsonEncoder.withIndent('  ').convert({
    'nichos': [_nicheDataExample('Corretor autônomo de imóveis usados')],
  });
  final existing = existingNiches.isEmpty
      ? ''
      : 'Nichos que já mapeei (atualize-os pelo mesmo nome e sugira novos):\n${existingNiches.map((n) => '- $n').join('\n')}\n\n';
  return '''Você é um analista de mercado sênior do setor imobiliário brasileiro e especialista em IA aplicada a vendas.

Mapeie de 4 a 8 NICHOS dentro do setor imobiliário para a infraestrutura abaixo e dê o Market Data e o Niche Score de cada um.

${_ctx(infraName: infraName, mechanism: mechanism, offer: offer, marketSummary: marketSummary)}
$existing$_marketDataHelp
$_scoreHelp
$_rules
$example
''';
}

/// Prompt de Market Data + Niche Score de um nicho.
String buildImobNichePrompt(
  MarketNiche niche, {
  required String infraName,
  String mechanism = '',
  String offer = '',
}) {
  final example = const JsonEncoder.withIndent('  ').convert(_nicheDataExample(niche.name));
  return '''Você é um analista de mercado sênior do setor imobiliário brasileiro e especialista em IA aplicada a vendas.

Levante o MARKET DATA e o NICHE SCORE do nicho "${niche.name}"${niche.description.isEmpty ? '' : ' (${niche.description})'} para a infraestrutura abaixo.

${_ctx(infraName: infraName, mechanism: mechanism, offer: offer)}
$_marketDataHelp
$_scoreHelp
$_rules
$example
''';
}

/// Prompt das Dores do nicho: Money Gap, Oportunidade, Gap Analysis e Solução.
String buildImobPainsPrompt(
  MarketNiche niche, {
  required String infraName,
  String mechanism = '',
  String offer = '',
}) {
  final example = const JsonEncoder.withIndent('  ').convert({
    'money_gap': {
      'onde_dinheiro_perdido': '...',
      'como_geram_clientes_hoje': '...',
      'onde_perda_oportunidade': '...',
      'o_que_depende_manual': '...',
      'onde_leads_receita_escapam': '...',
      'problema_aparece_repetidamente': '...',
      'problema_mais_caro': 'o problema que mais custa, com estimativa em R\$',
    },
    'opportunity': {
      'thesis': 'tese da oportunidade em 1 frase',
      'value_losses': [
        {'title': 'onde perde valor', 'business_effect': 'efeito no negócio', 'ai_investigation': 'onde a IA investiga/atua'},
      ],
      'stakeholders': [
        {'role': 'quem precisa enxergar esse valor', 'perception': 'o que essa pessoa percebe'},
      ],
    },
    'gap_analysis': {
      'problem_attack': 'qual problema atacar primeiro',
      'problem_moment': 'em que momento ele aparece',
      'problem_loss': 'o que se perde',
      'problem_market_today': 'como o mercado resolve hoje',
      'problem_insufficient': 'por que isso é insuficiente',
      'old_method': 'o jeito antigo',
      'old_inefficiency': 'a ineficiência',
      'old_financial_impact': 'impacto financeiro',
      'chain_first': 'efeito 1',
      'chain_second': 'efeito 2 (consequência do 1)',
      'chain_third': 'efeito 3 (consequência do 2)',
      'proof_data': 'dado que prova',
      'proof_case': 'caso real ou exemplo',
      'proof_evidence': 'evidência/fonte',
    },
    'solution': {
      'what_to_sell': 'o que vender',
      'start_with_cut': 'por onde começar (o recorte)',
      'track_result': 'como medir o resultado',
      'operation_steps': [
        {'code': '01', 'title': 'CONTEXTO', 'description': '...'},
        {'code': '02', 'title': 'QUALIFICAÇÃO', 'description': '...'},
        {'code': '03', 'title': 'PRÓXIMO PASSO', 'description': '...'},
        {'code': '04', 'title': 'ACOMPANHAMENTO', 'description': '...'},
        {'code': '05', 'title': 'CONTINUIDADE', 'description': '...'},
      ],
      'first_conversation_questions': ['pergunta para a primeira conversa'],
    },
  });
  return '''Você é um consultor sênior de vendas e operação no setor imobiliário brasileiro, especialista em IA.

Mapeie as DORES do nicho "${niche.name}"${niche.description.isEmpty ? '' : ' (${niche.description})'} e a solução com a infraestrutura abaixo: onde o dinheiro escapa (Money Gap), a oportunidade, a análise do gap e a solução.

${_ctx(infraName: infraName, mechanism: mechanism, offer: offer)}
$_rules
$example
''';
}

/// Prompt da persona única do ImobGrowth.
String buildImobPersonaPrompt({
  required String infraName,
  String mechanism = '',
  String offer = '',
  String focusNiche = '',
}) {
  final example = const JsonEncoder.withIndent('  ').convert({
    for (final (k, label) in kImobPersonaFields) k: label,
  });
  return '''Você é um estrategista de marketing especializado no mercado imobiliário brasileiro.

Defina a PERSONA (cliente ideal) da infraestrutura abaixo: uma pessoa só, concreta, com nome fictício, contexto, dores, desejos e o jeito que ela fala.
${focusNiche.isEmpty ? '' : 'O nicho em foco é: $focusNiche.\n'}
${_ctx(infraName: infraName, mechanism: mechanism, offer: offer)}
Campos em lista (características, frases, objeções): uma por linha no mesmo texto, ou um array de textos.

$_rules
$example
''';
}
