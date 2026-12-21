import 'dart:convert';

import 'infra_sector.dart';

/// Mapa de mercado do ImobGrowth.
///
/// O formato é o mesmo JSON (chaves em português) que o prompt pede para a IA devolver, então
/// importar é só `ImobMarketMap.fromAiText`. Fica gravado no `details` do mercado do sistema:
/// - `market_map_json`: tudo menos a jornada;
/// - `ai_journey_json`: a jornada com IA;
/// - e espelhado nos campos antigos (`description`, `tese_*`, perguntas, `sector_context_json`,
///   `value_chain_json`) para Nichos, Playbook e o Mercado de Negócio continuarem lendo.

String _s(Object? v) => v == null ? '' : '$v'.trim();
Map<String, dynamic> _m(Object? v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
List<Map<String, dynamic>> _lm(Object? v) => [
      for (final e in (v is List ? v : const [])) if (e is Map) Map<String, dynamic>.from(e),
    ];
List<String> _ls(Object? v) => [
      for (final e in (v is List ? v : const []))
        if (e is! Map && e is! List && _s(e).isNotEmpty) _s(e),
    ];
Object? _decode(Object? v) {
  if (v is String && v.trim().isNotEmpty) {
    try {
      return jsonDecode(v);
    } catch (_) {
      return null;
    }
  }
  return v;
}

String _pick(String mine, String other, bool replace) => replace
    ? (other.isNotEmpty ? other : mine)
    : (mine.isNotEmpty ? mine : other);

/// Junta listas sem duplicar pela chave (nome/rótulo em minúsculas).
List<T> _mergeList<T>(List<T> mine, List<T> other, String Function(T) key, bool replace) {
  if (replace && other.isNotEmpty) return other;
  final seen = mine.map((e) => key(e).toLowerCase()).toSet();
  return [...mine, ...other.where((e) => key(e).isNotEmpty && seen.add(key(e).toLowerCase()))];
}

class ImobSectorStat {
  final String valor, rotulo, fonte, ano;
  const ImobSectorStat({this.valor = '', this.rotulo = '', this.fonte = '', this.ano = ''});
  factory ImobSectorStat.fromJson(Map<String, dynamic> j) => ImobSectorStat(
        valor: _s(j['valor'] ?? j['value']),
        rotulo: _s(j['rotulo'] ?? j['label']),
        fonte: _s(j['fonte'] ?? j['source']),
        ano: _s(j['ano'] ?? j['year']),
      );
  Map<String, dynamic> toJson() => {'valor': valor, 'rotulo': rotulo, 'fonte': fonte, 'ano': ano};
  bool get isPlaceholder => valor.isEmpty || valor == '—';
}

class ImobSize {
  final String valor, conta;
  const ImobSize({this.valor = '', this.conta = ''});
  factory ImobSize.fromJson(Map<String, dynamic> j) => ImobSize(valor: _s(j['valor']), conta: _s(j['conta']));
  Map<String, dynamic> toJson() => {'valor': valor, 'conta': conta};
  bool get isEmpty => valor.isEmpty && conta.isEmpty;
  ImobSize merge(ImobSize o, bool r) => ImobSize(valor: _pick(valor, o.valor, r), conta: _pick(conta, o.conta, r));
}

class ImobSegment {
  final String nome, quantidade, ticket, dorPrincipal, canal;
  const ImobSegment({this.nome = '', this.quantidade = '', this.ticket = '', this.dorPrincipal = '', this.canal = ''});
  factory ImobSegment.fromJson(Map<String, dynamic> j) => ImobSegment(
        nome: _s(j['nome']),
        quantidade: _s(j['quantidade']),
        ticket: _s(j['ticket']),
        dorPrincipal: _s(j['dor_principal']),
        canal: _s(j['canal']),
      );
  Map<String, dynamic> toJson() =>
      {'nome': nome, 'quantidade': quantidade, 'ticket': ticket, 'dor_principal': dorPrincipal, 'canal': canal};
}

class ImobPlayer {
  final String nome, tipo, preco, forca, fraqueza, brecha;
  const ImobPlayer({
    this.nome = '',
    this.tipo = '',
    this.preco = '',
    this.forca = '',
    this.fraqueza = '',
    this.brecha = '',
  });
  factory ImobPlayer.fromJson(Map<String, dynamic> j) => ImobPlayer(
        nome: _s(j['nome']),
        tipo: _s(j['tipo']),
        preco: _s(j['preco']),
        forca: _s(j['forca']),
        fraqueza: _s(j['fraqueza']),
        brecha: _s(j['brecha']),
      );
  Map<String, dynamic> toJson() =>
      {'nome': nome, 'tipo': tipo, 'preco': preco, 'forca': forca, 'fraqueza': fraqueza, 'brecha': brecha};
}

class ImobSource {
  final String titulo, url, ano;
  const ImobSource({this.titulo = '', this.url = '', this.ano = ''});
  factory ImobSource.fromJson(Map<String, dynamic> j) =>
      ImobSource(titulo: _s(j['titulo']), url: _s(j['url']), ano: _s(j['ano']));
  Map<String, dynamic> toJson() => {'titulo': titulo, 'url': url, 'ano': ano};
}

const kImobJourneyStages = <(String, String)>[
  ('atrai', 'Atrai'),
  ('captura', 'Captura'),
  ('converte', 'Converte'),
  ('entrega', 'Entrega'),
  ('fideliza', 'Fideliza'),
];
const kImobAiIntensities = {'baixa': 'Baixa', 'media': 'Média', 'alta': 'Alta'};

String _normIntensity(String v) {
  final s = v.toLowerCase().replaceAll('é', 'e');
  return kImobAiIntensities.containsKey(s) ? s : '';
}

class ImobJourneyStage {
  final String etapa, hoje, perda, kpi, intensidadeIa;
  final List<String> pontosDeContato, iaEntra;
  const ImobJourneyStage({
    required this.etapa,
    this.hoje = '',
    this.perda = '',
    this.kpi = '',
    this.intensidadeIa = '',
    this.pontosDeContato = const [],
    this.iaEntra = const [],
  });

  String get titulo => kImobJourneyStages.firstWhere((e) => e.$1 == etapa, orElse: () => (etapa, etapa)).$2;
  bool get isEmpty =>
      hoje.isEmpty && perda.isEmpty && kpi.isEmpty && intensidadeIa.isEmpty && pontosDeContato.isEmpty && iaEntra.isEmpty;

  factory ImobJourneyStage.fromJson(Map<String, dynamic> j) => ImobJourneyStage(
        etapa: _s(j['etapa']).toLowerCase(),
        hoje: _s(j['hoje']),
        perda: _s(j['perda']),
        kpi: _s(j['kpi']),
        intensidadeIa: _normIntensity(_s(j['intensidade_ia'])),
        pontosDeContato: _ls(j['pontos_de_contato']),
        iaEntra: _ls(j['ia_entra']),
      );
  Map<String, dynamic> toJson() => {
        'etapa': etapa,
        'hoje': hoje,
        'perda': perda,
        'pontos_de_contato': pontosDeContato,
        'ia_entra': iaEntra,
        'kpi': kpi,
        'intensidade_ia': intensidadeIa,
      };

  ImobJourneyStage merge(ImobJourneyStage o, bool r) => ImobJourneyStage(
        etapa: etapa,
        hoje: _pick(hoje, o.hoje, r),
        perda: _pick(perda, o.perda, r),
        kpi: _pick(kpi, o.kpi, r),
        intensidadeIa: _pick(intensidadeIa, o.intensidadeIa, r),
        pontosDeContato: _mergeList(pontosDeContato, o.pontosDeContato, (e) => e, r),
        // Ao substituir, uma etapa importada com conteúdo vale mesmo sem ideias: é assim que se cortam.
        iaEntra: r && !o.isEmpty ? o.iaEntra : _mergeList(iaEntra, o.iaEntra, (e) => e, r),
      );
}

const kImobThesisKeys = <(String, String)>[
  ('mercado', 'Mercado · quem já investe'),
  ('problema', 'Problema · o que perdem hoje'),
  ('causa', 'Causa raiz'),
  ('mecanismo', 'Mecanismo · infraestrutura/IA'),
  ('resultado', 'Resultado · ganho direto'),
];
const kImobQuestionKeys = <(String, String)>[
  ('onde_dinheiro_perdido', 'Onde o dinheiro está sendo perdido?'),
  ('como_conseguem_cliente', 'Como conseguem cliente hoje?'),
  ('top_player_vs_mediano', 'O que o top player faz que o mediano não faz?'),
  ('ticket_e_fechamento', 'Ticket médio e taxa de fechamento'),
];

class ImobMarketMap {
  final String resumo, teseUmaLinha, atualizadoEm;
  final List<ImobSectorStat> contextoSetor;
  final ImobSize tam, sam, som;
  final List<ImobSegment> segmentos;
  final List<ImobJourneyStage> jornada; // sempre as 5 etapas, na ordem
  final List<ImobPlayer> players;
  final List<String> tendencias, regulacao;
  final Map<String, String> teses, perguntas;
  final List<ImobSource> fontes;

  const ImobMarketMap({
    this.resumo = '',
    this.teseUmaLinha = '',
    this.atualizadoEm = '',
    this.contextoSetor = const [],
    this.tam = const ImobSize(),
    this.sam = const ImobSize(),
    this.som = const ImobSize(),
    this.segmentos = const [],
    this.jornada = const [],
    this.players = const [],
    this.tendencias = const [],
    this.regulacao = const [],
    this.teses = const {},
    this.perguntas = const {},
    this.fontes = const [],
  });

  static List<ImobJourneyStage> _fullJourney(List<ImobJourneyStage> raw) => [
        for (final (key, _) in kImobJourneyStages)
          raw.where((s) => s.etapa == key).firstOrNull ?? ImobJourneyStage(etapa: key),
      ];

  /// Lê o JSON no formato do prompt (o mesmo gravado em `market_map_json` + `ai_journey_json`).
  factory ImobMarketMap.fromJson(Map<String, dynamic> j) {
    final tamanho = _m(j['tamanho']);
    return ImobMarketMap(
      resumo: _s(j['resumo']),
      teseUmaLinha: _s(j['tese_uma_linha']),
      atualizadoEm: _s(j['atualizado_em']),
      contextoSetor: _lm(j['contexto_setor']).map(ImobSectorStat.fromJson).where((e) => e.rotulo.isNotEmpty).toList(),
      tam: ImobSize.fromJson(_m(tamanho['tam'])),
      sam: ImobSize.fromJson(_m(tamanho['sam'])),
      som: ImobSize.fromJson(_m(tamanho['som'])),
      segmentos: _lm(j['segmentos']).map(ImobSegment.fromJson).where((e) => e.nome.isNotEmpty).toList(),
      jornada: _fullJourney(_lm(j['jornada']).map(ImobJourneyStage.fromJson).toList()),
      players: _lm(j['players']).map(ImobPlayer.fromJson).where((e) => e.nome.isNotEmpty).toList(),
      tendencias: _ls(j['tendencias']),
      regulacao: _ls(j['regulacao']),
      teses: {for (final (k, _) in kImobThesisKeys) k: _s(_m(j['teses'])[k])},
      perguntas: {for (final (k, _) in kImobQuestionKeys) k: _s(_m(j['perguntas'])[k])},
      fontes: _lm(j['fontes']).map(ImobSource.fromJson).where((e) => e.titulo.isNotEmpty || e.url.isNotEmpty).toList(),
    );
  }

  Map<String, dynamic> toJson() => {
        'resumo': resumo,
        'tese_uma_linha': teseUmaLinha,
        'atualizado_em': atualizadoEm,
        'contexto_setor': [for (final e in contextoSetor) e.toJson()],
        'tamanho': {'tam': tam.toJson(), 'sam': sam.toJson(), 'som': som.toJson()},
        'segmentos': [for (final e in segmentos) e.toJson()],
        'jornada': [for (final e in jornada) e.toJson()],
        'players': [for (final e in players) e.toJson()],
        'tendencias': tendencias,
        'regulacao': regulacao,
        'teses': teses,
        'perguntas': perguntas,
        'fontes': [for (final e in fontes) e.toJson()],
      };

  /// Lê o mapa do `details` do mercado, com fallback para os campos antigos.
  factory ImobMarketMap.fromDetails(Map<String, dynamic> details) {
    final map = _m(_decode(details['market_map_json']));
    final journeyRaw = _decode(details['ai_journey_json']);
    if (journeyRaw is List) map['jornada'] = journeyRaw;
    final base = ImobMarketMap.fromJson(map);

    // Campos antigos (Mercado de Negócio, Nichos, Playbook).
    final legacyStats = _lm(_decode(details['sector_context_json'])).map(ImobSectorStat.fromJson).toList();
    final chain = _decode(details['value_chain_json']);
    final chainItems = <String, List<String>>{};
    if (chain is Map) {
      for (final e in chain.entries) {
        chainItems['${e.key}'] = _ls(e.value);
      }
    } else if (chain is List) {
      for (final e in chain.whereType<Map>()) {
        chainItems[_s(e['key'])] = _ls(e['items']);
      }
    }
    return ImobMarketMap(
      resumo: base.resumo.isNotEmpty ? base.resumo : _s(details['description']),
      teseUmaLinha: base.teseUmaLinha,
      atualizadoEm: base.atualizadoEm,
      contextoSetor: base.contextoSetor.isNotEmpty
          ? base.contextoSetor
          : legacyStats.where((e) => e.rotulo.isNotEmpty).toList(),
      tam: base.tam,
      sam: base.sam,
      som: base.som,
      segmentos: base.segmentos,
      jornada: [
        for (final s in base.jornada)
          s.pontosDeContato.isEmpty && (chainItems[s.etapa]?.isNotEmpty ?? false)
              ? ImobJourneyStage(
                  etapa: s.etapa,
                  hoje: s.hoje,
                  perda: s.perda,
                  kpi: s.kpi,
                  intensidadeIa: s.intensidadeIa,
                  iaEntra: s.iaEntra,
                  pontosDeContato: chainItems[s.etapa]!,
                )
              : s,
      ],
      players: base.players,
      tendencias: base.tendencias,
      regulacao: base.regulacao,
      teses: {for (final (k, _) in kImobThesisKeys) k: _pick(base.teses[k] ?? '', _s(details['tese_$k']), false)},
      perguntas: {
        for (final (k, _) in kImobQuestionKeys) k: _pick(base.perguntas[k] ?? '', _s(details[k]), false),
      },
      fontes: base.fontes,
    );
  }

  /// Campos de `details` a gravar (mescle por cima do `details` atual antes de salvar).
  Map<String, dynamic> toDetailsFields() {
    final json = toJson();
    final journey = json.remove('jornada');
    return {
      'market_map_json': jsonEncode(json),
      'ai_journey_json': jsonEncode(journey),
      'description': resumo,
      for (final (k, _) in kImobThesisKeys) 'tese_$k': teses[k] ?? '',
      for (final (k, _) in kImobQuestionKeys) k: perguntas[k] ?? '',
      'sector_context_json': jsonEncode([
        for (final s in contextoSetor) {'value': s.valor, 'label': s.rotulo},
      ]),
      'value_chain_json': jsonEncode({for (final s in jornada) s.etapa: s.pontosDeContato}),
    };
  }

  /// Junta [other] neste mapa. Mesclar: só preenche o vazio e acrescenta itens novos.
  /// Substituir: o que vier preenchido em [other] vence.
  ImobMarketMap merge(ImobMarketMap other, {bool replace = false, String? atualizadoEm}) => ImobMarketMap(
        resumo: _pick(resumo, other.resumo, replace),
        teseUmaLinha: _pick(teseUmaLinha, other.teseUmaLinha, replace),
        atualizadoEm: atualizadoEm ?? _pick(this.atualizadoEm, other.atualizadoEm, replace),
        contextoSetor: _mergeList(
          contextoSetor.where((e) => !e.isPlaceholder).toList(),
          other.contextoSetor,
          (e) => e.rotulo,
          replace,
        ),
        tam: tam.merge(other.tam, replace),
        sam: sam.merge(other.sam, replace),
        som: som.merge(other.som, replace),
        segmentos: _mergeList(segmentos, other.segmentos, (e) => e.nome, replace),
        jornada: [
          for (final (key, _) in kImobJourneyStages)
            stage(key).merge(other.stage(key), replace),
        ],
        players: _mergeList(players, other.players, (e) => e.nome, replace),
        tendencias: _mergeList(tendencias, other.tendencias, (e) => e, replace),
        regulacao: _mergeList(regulacao, other.regulacao, (e) => e, replace),
        teses: {for (final (k, _) in kImobThesisKeys) k: _pick(teses[k] ?? '', other.teses[k] ?? '', replace)},
        perguntas: {
          for (final (k, _) in kImobQuestionKeys) k: _pick(perguntas[k] ?? '', other.perguntas[k] ?? '', replace),
        },
        fontes: _mergeList(fontes, other.fontes, (e) => e.url.isNotEmpty ? e.url : e.titulo, replace),
      );

  ImobJourneyStage stage(String key) =>
      jornada.where((s) => s.etapa == key).firstOrNull ?? ImobJourneyStage(etapa: key);

  /// Seções do mapa e se estão preenchidas (para o medidor de completude).
  Map<String, bool> get sections => {
        'Resumo': resumo.isNotEmpty || teseUmaLinha.isNotEmpty,
        'Contexto do setor': contextoSetor.any((e) => !e.isPlaceholder),
        'Tamanho do mercado': !(tam.isEmpty && sam.isEmpty && som.isEmpty),
        'Quem compra': segmentos.isNotEmpty,
        'Jornada com IA': jornada.any((s) => s.iaEntra.isNotEmpty),
        'Players': players.isNotEmpty,
        'Tendências e regulação': tendencias.isNotEmpty || regulacao.isNotEmpty,
        'Teses': teses.values.any((v) => v.isNotEmpty),
        'Fontes': fontes.isNotEmpty,
      };

  double get completeness {
    final s = sections.values;
    return s.where((v) => v).length / s.length;
  }

  /// Interpreta a resposta da IA: JSON puro, em bloco ```json ou com texto em volta.
  /// Lança [FormatException] com mensagem em português se não achar um objeto válido.
  static ImobMarketMap fromAiText(String text) {
    final map = ImobMarketMap.fromJson(extractAiJson(text));
    if (map.sections.values.every((v) => !v)) {
      throw const FormatException('O JSON não tem nenhum campo do mapeamento. Confira se a IA seguiu o formato do prompt.');
    }
    return map;
  }

  /// Resumo do que veio na importação (para a prévia).
  Map<String, int> get counts => {
        'Números do setor': contextoSetor.length,
        'Tamanho (TAM/SAM/SOM)': [tam, sam, som].where((e) => !e.isEmpty).length,
        'Segmentos': segmentos.length,
        'Etapas da jornada com IA': jornada.where((s) => !s.isEmpty).length,
        'Players': players.length,
        'Tendências': tendencias.length,
        'Regulação': regulacao.length,
        'Teses': teses.values.where((v) => v.isNotEmpty).length,
        'Perguntas-chave': perguntas.values.where((v) => v.isNotEmpty).length,
        'Fontes': fontes.length,
      };
}

/// Extrai o objeto JSON da resposta de uma IA: JSON puro, em bloco ```json ou com texto em volta.
/// Lança [FormatException] com mensagem em português se não houver um objeto válido.
Map<String, dynamic> extractAiJson(String text) {
  var raw = text.trim();
  final fence = RegExp(r'```(?:json)?\s*([\s\S]*?)```', caseSensitive: false).firstMatch(raw);
  if (fence != null) raw = fence.group(1)!.trim();
  final start = raw.indexOf('{'), end = raw.lastIndexOf('}');
  if (start < 0 || end <= start) {
    throw const FormatException('Não encontrei um objeto JSON na resposta. Cole a resposta completa da IA.');
  }
  final Object? decoded;
  try {
    decoded = jsonDecode(raw.substring(start, end + 1));
  } on FormatException catch (e) {
    throw FormatException('O JSON da resposta está inválido: ${e.message}. Peça para a IA devolver só o JSON.');
  }
  if (decoded is! Map) throw const FormatException('A resposta precisa ser um objeto JSON ({ ... }).');
  return Map<String, dynamic>.from(decoded);
}

/// Prompt para gerar o mapeamento completo numa IA externa.
String buildImobMarketPrompt({InfraSector sector = kImobSector}) {
  final example = const JsonEncoder.withIndent('  ').convert({
    'resumo': 'Panorama do mercado em 3 a 5 frases.',
    'tese_uma_linha': 'Uma frase com a oportunidade.',
    'contexto_setor': [
      identical(sector, kImobSector)
          ? {'valor': '+400 mil', 'rotulo': sector.exampleStatLabel, 'fonte': 'COFECI', 'ano': '2024'}
          : {'valor': '...', 'rotulo': sector.exampleStatLabel, 'fonte': 'fonte do dado', 'ano': '2024'},
    ],
    'tamanho': {
      'tam': {'valor': 'R\$ ...', 'conta': 'como chegou no número'},
      'sam': {'valor': 'R\$ ...', 'conta': '...'},
      'som': {'valor': 'R\$ ...', 'conta': '...'},
    },
    'segmentos': [
      {'nome': sector.exampleSegment, 'quantidade': '...', 'ticket': 'R\$ .../mês', 'dor_principal': '...', 'canal': '...'},
    ],
    'jornada': [
      {
        'etapa': 'atrai',
        'hoje': 'como funciona hoje',
        'perda': 'onde perde dinheiro ou tempo',
        'pontos_de_contato': sector.touchpoints,
        'ia_entra': ['sugestão concreta de onde a IA poderia entrar'],
        'kpi': 'métrica impactada',
        'intensidade_ia': 'baixa | media | alta',
      },
    ],
    'players': [
      {'nome': '...', 'tipo': sector.playerKinds, 'preco': '...', 'forca': '...', 'fraqueza': '...', 'brecha': 'oportunidade para nós'},
    ],
    'tendencias': ['...'],
    'regulacao': ['...'],
    'teses': {'mercado': '...', 'problema': '...', 'causa': '...', 'mecanismo': '...', 'resultado': '...'},
    'perguntas': {
      'onde_dinheiro_perdido': '...',
      'como_conseguem_cliente': '...',
      'top_player_vs_mediano': '...',
      'ticket_e_fechamento': '...',
    },
    'fontes': [
      {'titulo': '...', 'url': 'https://...', 'ano': '2024'},
    ],
  });

  return '''
Você é um analista de mercado sênior especializado no ${sector.marketAnalyst}.

Faça o MAPEAMENTO COMPLETO DO MERCADO ${sector.marketScope}. Foque exclusivamente no mercado em visão ampla: tamanho, estrutura, quem compra, quem concorre e o que está mudando. Não avalie nenhum produto ou solução específica: as sugestões de IA devem ser gerais, valendo para o mercado como um todo.

O QUE ENTREGAR
1. Contexto do setor: 4 a 6 números estruturais (${sector.statExamples} etc.), com fonte e ano.
2. Tamanho do mercado: TAM, SAM e SOM em reais por ano, mostrando a conta.
3. Segmentos do mercado: quantidade, quanto gastam hoje com ferramentas e marketing, dor principal e canal para alcançá-los.
4. Jornada do ${sector.journeyOwner} nas 5 etapas, exatamente com estas chaves em "etapa": atrai, captura, converte, entrega, fideliza. Para cada uma: como funciona hoje, onde se perde dinheiro/tempo, pontos de contato, SUGESTÕES de onde a IA poderia entrar (ações concretas, não genéricas), KPI impactado e intensidade da IA (baixa, media ou alta).
5. Players e concorrentes no Brasil (${sector.competitors}): preço, força, fraqueza e brecha de mercado.
6. Tendências do setor e regulação (${sector.regulation}).
7. As 5 teses do mercado e as 4 perguntas-chave.
8. Fontes usadas.

REGRAS
- Seja enxuto: é um mapa para decidir o produto, não um relatório nem uma lista de funcionalidades.
- Macroeconomia (juros, crédito, lançamentos, programas de governo) cabe em um único parágrafo do "resumo".
- Cada número aparece em uma única seção; não repita o mesmo dado no resumo, nos cartões, na jornada e nas teses.
- Segmentos fora do foco principal: preencha só "nome" e "dor_principal", em uma linha.
- Em "regulacao", só o que afeta o dia a dia de quem vende e atende (inclua LGPD); deixe de fora norma distante ou suspensa.
- Em "ia_entra", no máximo 5 sugestões somando as 5 etapas, ligadas à dor principal. Etapa sem prioridade fica com a lista vazia.
- Dados do Brasil. Sempre cite fonte e ano. Se não tiver como comprovar um número, escreva "estimativa" na fonte.
- Escreva em português do Brasil, direto e específico.
- Responda SOMENTE com um JSON válido, sem texto antes ou depois, exatamente neste formato (mesmas chaves):

$example
''';
}
