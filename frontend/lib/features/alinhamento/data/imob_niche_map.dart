import 'dart:convert';

import 'business_market.dart';
import 'imob_market_map.dart';
import 'imob_niche_io.dart' show kImobScoreCriteria;
import 'infra_sector.dart';

/// Mapeamento completo de UM nicho do ImobGrowth (o nicho em foco).
///
/// Mesmo espírito do `ImobMarketMap`: o formato é o JSON (chaves em português) que o prompt
/// pede para a IA devolver, então importar é só `ImobNicheMap.fromAiText`.
/// Fica no `details` do mercado, em `niche_maps_json` = `{ "<id do nicho>": { ... } }`, sem
/// mexer no modelo `MarketNiche`. Market Data, Niche Score e "por quê" continuam no próprio nicho.

const kImobNicheMapsKey = 'niche_maps_json';

String _s(Object? v) => v == null ? '' : '$v'.trim();
Map<String, dynamic> _m(Object? v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
List<Map<String, dynamic>> _lm(Object? v) => [
      for (final e in (v is List ? v : const [])) if (e is Map) Map<String, dynamic>.from(e),
    ];
List<String> _ls(Object? v) => [
      for (final e in (v is List ? v : const []))
        if (e is! Map && e is! List && _s(e).isNotEmpty) _s(e),
    ];

String _pick(String mine, String other, bool replace) =>
    replace ? (other.isNotEmpty ? other : mine) : (mine.isNotEmpty ? mine : other);

List<T> _mergeList<T>(List<T> mine, List<T> other, String Function(T) key, bool replace) {
  if (replace && other.isNotEmpty) return other;
  final seen = mine.map((e) => key(e).toLowerCase()).toSet();
  return [...mine, ...other.where((e) => key(e).isNotEmpty && seen.add(key(e).toLowerCase()))];
}

const kImobPainFrequencies = {'alta': 'Toda semana', 'media': 'Todo mês', 'baixa': 'Eventual'};

String _normFrequency(String v) {
  final s = v.toLowerCase().replaceAll('é', 'e');
  return kImobPainFrequencies.containsKey(s) ? s : '';
}

/// Quem é o cliente do nicho.
class ImobNicheProfile {
  final String quem, decisor, porte, rotina;
  final List<String> ferramentas, comoFalam;
  const ImobNicheProfile({
    this.quem = '',
    this.decisor = '',
    this.porte = '',
    this.rotina = '',
    this.ferramentas = const [],
    this.comoFalam = const [],
  });

  factory ImobNicheProfile.fromJson(Map<String, dynamic> j) => ImobNicheProfile(
        quem: _s(j['quem']),
        decisor: _s(j['decisor']),
        porte: _s(j['porte']),
        rotina: _s(j['rotina']),
        ferramentas: _ls(j['ferramentas']),
        comoFalam: _ls(j['como_falam']),
      );
  Map<String, dynamic> toJson() => {
        'quem': quem,
        'decisor': decisor,
        'porte': porte,
        'rotina': rotina,
        'ferramentas': ferramentas,
        'como_falam': comoFalam,
      };

  bool get isEmpty =>
      quem.isEmpty && decisor.isEmpty && porte.isEmpty && rotina.isEmpty && ferramentas.isEmpty && comoFalam.isEmpty;

  ImobNicheProfile merge(ImobNicheProfile o, bool r) => ImobNicheProfile(
        quem: _pick(quem, o.quem, r),
        decisor: _pick(decisor, o.decisor, r),
        porte: _pick(porte, o.porte, r),
        rotina: _pick(rotina, o.rotina, r),
        ferramentas: _mergeList(ferramentas, o.ferramentas, (e) => e, r),
        comoFalam: _mergeList(comoFalam, o.comoFalam, (e) => e, r),
      );
}

/// Uma dor do nicho, com quanto custa e com que frequência aparece.
class ImobNichePain {
  final String titulo, onde, custo, frequencia, evidencia;
  const ImobNichePain({this.titulo = '', this.onde = '', this.custo = '', this.frequencia = '', this.evidencia = ''});

  factory ImobNichePain.fromJson(Map<String, dynamic> j) => ImobNichePain(
        titulo: _s(j['titulo']),
        onde: _s(j['onde']),
        custo: _s(j['custo']),
        frequencia: _normFrequency(_s(j['frequencia'])),
        evidencia: _s(j['evidencia']),
      );
  Map<String, dynamic> toJson() =>
      {'titulo': titulo, 'onde': onde, 'custo': custo, 'frequencia': frequencia, 'evidencia': evidencia};
}

/// Como abordar o nicho: gancho, primeira mensagem, canais e objeções com resposta.
class ImobNicheApproach {
  final String gancho, primeiraMensagem;
  final List<String> canais;
  final List<({String objecao, String resposta})> objecoes;
  const ImobNicheApproach({
    this.gancho = '',
    this.primeiraMensagem = '',
    this.canais = const [],
    this.objecoes = const [],
  });

  factory ImobNicheApproach.fromJson(Map<String, dynamic> j) => ImobNicheApproach(
        gancho: _s(j['gancho']),
        primeiraMensagem: _s(j['primeira_mensagem']),
        canais: _ls(j['canais']),
        objecoes: [
          for (final o in _lm(j['objecoes']))
            if (_s(o['objecao']).isNotEmpty) (objecao: _s(o['objecao']), resposta: _s(o['resposta'])),
        ],
      );
  Map<String, dynamic> toJson() => {
        'gancho': gancho,
        'primeira_mensagem': primeiraMensagem,
        'canais': canais,
        'objecoes': [for (final o in objecoes) {'objecao': o.objecao, 'resposta': o.resposta}],
      };

  bool get isEmpty => gancho.isEmpty && primeiraMensagem.isEmpty && canais.isEmpty && objecoes.isEmpty;

  ImobNicheApproach merge(ImobNicheApproach o, bool r) => ImobNicheApproach(
        gancho: _pick(gancho, o.gancho, r),
        primeiraMensagem: _pick(primeiraMensagem, o.primeiraMensagem, r),
        canais: _mergeList(canais, o.canais, (e) => e, r),
        objecoes: _mergeList(objecoes, o.objecoes, (e) => e.objecao, r),
      );
}

/// Quanto o nicho já gasta hoje (não confundir com os tickets, que são o que vamos cobrar).
typedef ImobNicheSpend = ({String item, String valor, String fonte});

class ImobNicheMap {
  final String resumo, teseUmaLinha, atualizadoEm;

  /// Critério do Niche Score (chave do JSON) → por que recebeu aquela nota.
  final Map<String, String> justificativas;
  final List<ImobNicheSpend> gastosHoje;
  final ImobNicheProfile perfil;
  final List<ImobNichePain> dores;
  final List<ImobJourneyStage> jornada; // sempre as 5 etapas, na ordem
  final List<ImobPlayer> players;
  final ImobNicheApproach abordagem;
  final List<String> tendencias;
  final Map<String, String> teses;
  final List<ImobSource> fontes;

  const ImobNicheMap({
    this.resumo = '',
    this.teseUmaLinha = '',
    this.atualizadoEm = '',
    this.perfil = const ImobNicheProfile(),
    this.dores = const [],
    this.jornada = const [],
    this.players = const [],
    this.abordagem = const ImobNicheApproach(),
    this.tendencias = const [],
    this.teses = const {},
    this.fontes = const [],
    this.justificativas = const {},
    this.gastosHoje = const [],
  });

  static List<ImobJourneyStage> _fullJourney(List<ImobJourneyStage> raw) => [
        for (final (key, _) in kImobJourneyStages)
          raw.where((s) => s.etapa == key).firstOrNull ?? ImobJourneyStage(etapa: key),
      ];

  ImobJourneyStage stage(String key) =>
      jornada.where((s) => s.etapa == key).firstOrNull ?? ImobJourneyStage(etapa: key);

  factory ImobNicheMap.fromJson(Map<String, dynamic> j) => ImobNicheMap(
        resumo: _s(j['resumo']),
        teseUmaLinha: _s(j['tese_uma_linha']),
        atualizadoEm: _s(j['atualizado_em']),
        perfil: ImobNicheProfile.fromJson(_m(j['perfil'])),
        dores: _lm(j['dores']).map(ImobNichePain.fromJson).where((e) => e.titulo.isNotEmpty).toList(),
        jornada: _fullJourney(_lm(j['jornada']).map(ImobJourneyStage.fromJson).toList()),
        players: _lm(j['players']).map(ImobPlayer.fromJson).where((e) => e.nome.isNotEmpty).toList(),
        abordagem: ImobNicheApproach.fromJson(_m(j['abordagem'])),
        tendencias: _ls(j['tendencias']),
        teses: {for (final (k, _) in kImobThesisKeys) k: _s(_m(j['teses'])[k])},
        fontes: _lm(j['fontes']).map(ImobSource.fromJson).where((e) => e.titulo.isNotEmpty || e.url.isNotEmpty).toList(),
        justificativas: {
          for (final (k, _, _) in kImobScoreCriteria)
            if (_s(_m(j['justificativas'])[k]).isNotEmpty) k: _s(_m(j['justificativas'])[k]),
        },
        gastosHoje: [
          for (final g in _lm(j['gastos_hoje']))
            if (_s(g['item']).isNotEmpty) (item: _s(g['item']), valor: _s(g['valor']), fonte: _s(g['fonte'])),
        ],
      );

  Map<String, dynamic> toJson() => {
        'resumo': resumo,
        'tese_uma_linha': teseUmaLinha,
        'atualizado_em': atualizadoEm,
        'perfil': perfil.toJson(),
        'dores': [for (final e in dores) e.toJson()],
        'jornada': [for (final e in jornada) e.toJson()],
        'players': [for (final e in players) e.toJson()],
        'abordagem': abordagem.toJson(),
        'tendencias': tendencias,
        'teses': teses,
        'fontes': [for (final e in fontes) e.toJson()],
        'justificativas': justificativas,
        'gastos_hoje': [for (final g in gastosHoje) {'item': g.item, 'valor': g.valor, 'fonte': g.fonte}],
      };

  /// Seções do mapa e se estão preenchidas (para o medidor de completude).
  Map<String, bool> get sections => {
        'Resumo': resumo.isNotEmpty || teseUmaLinha.isNotEmpty,
        'Quem é': !perfil.isEmpty,
        'Dores': dores.isNotEmpty,
        'Jornada com IA': jornada.any((s) => !s.isEmpty),
        'Players': players.isNotEmpty,
        'Abordagem': !abordagem.isEmpty,
        'Tendências': tendencias.isNotEmpty,
        'Teses': teses.values.any((v) => v.isNotEmpty),
        'Fontes': fontes.isNotEmpty,
      };

  bool get isEmpty => sections.values.every((v) => !v) && justificativas.isEmpty && gastosHoje.isEmpty;

  /// Resumo do que veio na importação (para a prévia).
  Map<String, int> get counts => {
        'Perfil do cliente': perfil.isEmpty ? 0 : 1,
        'Dores': dores.length,
        'Etapas da jornada com IA': jornada.where((s) => !s.isEmpty).length,
        'Players': players.length,
        'Objeções': abordagem.objecoes.length,
        'Tendências': tendencias.length,
        'Teses': teses.values.where((v) => v.isNotEmpty).length,
        'Fontes': fontes.length,
        'Justificativas da nota': justificativas.length,
        'Gastos de hoje': gastosHoje.length,
      };

  /// Mesclar: só preenche o vazio e acrescenta itens novos. Substituir: o que vier preenchido vence.
  ImobNicheMap merge(ImobNicheMap o, {bool replace = false, String? atualizadoEm}) => ImobNicheMap(
        resumo: _pick(resumo, o.resumo, replace),
        teseUmaLinha: _pick(teseUmaLinha, o.teseUmaLinha, replace),
        atualizadoEm: atualizadoEm ?? _pick(this.atualizadoEm, o.atualizadoEm, replace),
        perfil: perfil.merge(o.perfil, replace),
        dores: _mergeList(dores, o.dores, (e) => e.titulo, replace),
        jornada: [for (final (key, _) in kImobJourneyStages) stage(key).merge(o.stage(key), replace)],
        players: _mergeList(players, o.players, (e) => e.nome, replace),
        abordagem: abordagem.merge(o.abordagem, replace),
        tendencias: _mergeList(tendencias, o.tendencias, (e) => e, replace),
        teses: {for (final (k, _) in kImobThesisKeys) k: _pick(teses[k] ?? '', o.teses[k] ?? '', replace)},
        fontes: _mergeList(fontes, o.fontes, (e) => e.url.isNotEmpty ? e.url : e.titulo, replace),
        justificativas: {
          for (final (k, _, _) in kImobScoreCriteria)
            if (_pick(justificativas[k] ?? '', o.justificativas[k] ?? '', replace).isNotEmpty)
              k: _pick(justificativas[k] ?? '', o.justificativas[k] ?? '', replace),
        },
        gastosHoje: _mergeList(gastosHoje, o.gastosHoje, (e) => e.item, replace),
      );

  // ───────────────────────────── Armazenamento ─────────────────────────────

  static Map<String, dynamic> _allMaps(Map<String, dynamic> details) {
    final raw = details[kImobNicheMapsKey];
    Object? decoded = raw;
    if (raw is String && raw.trim().isNotEmpty) {
      try {
        decoded = jsonDecode(raw);
      } catch (_) {
        decoded = null;
      }
    }
    return _m(decoded);
  }

  /// Lê o mapa do nicho [nicheId] do `details` do mercado (vazio se ainda não foi mapeado).
  factory ImobNicheMap.fromDetails(Map<String, dynamic> details, String nicheId) =>
      ImobNicheMap.fromJson(_m(_allMaps(details)[nicheId]));

  /// Campo de `details` a gravar com o mapa de [nicheId] (mesclar por cima do `details` atual).
  Map<String, dynamic> toDetailsFields(Map<String, dynamic> details, String nicheId) =>
      {kImobNicheMapsKey: jsonEncode({..._allMaps(details), nicheId: toJson()})};

  // ───────────────────────────── Importação ─────────────────────────────

  /// Interpreta a resposta da IA: o mapa e, se vierem, as seções do próprio nicho
  /// (descrição, por quê, Market Data e Niche Score). Aceita o objeto direto ou em `{"nicho": {...}}`.
  static ImobNicheMapImport fromAiText(String text) {
    var json = extractAiJson(text);
    if (json['nicho'] is Map) json = Map<String, dynamic>.from(json['nicho'] as Map);
    final map = ImobNicheMap.fromJson(json);
    final nicheSections = [
      for (final k in const ['description', 'why_market', 'why_now', 'market_data', 'score'])
        if (json.containsKey(k)) k,
    ];
    if (map.isEmpty && nicheSections.isEmpty) {
      throw const FormatException('O JSON não tem nenhum campo do mapeamento. Confira se a IA seguiu o formato do prompt.');
    }
    return ImobNicheMapImport(map, json, nicheSections);
  }
}

/// Resultado de importar o mapeamento: o mapa + o JSON bruto (para aplicar Market Data e Score no nicho).
class ImobNicheMapImport {
  final ImobNicheMap map;
  final Map<String, dynamic> json;
  final List<String> nicheSections;
  const ImobNicheMapImport(this.map, this.json, this.nicheSections);

  Map<String, int> get counts => {
        ...map.counts,
        if (nicheSections.contains('market_data')) 'Market Data': 1,
        if (nicheSections.contains('score')) 'Niche Score': 1,
        if (nicheSections.contains('why_market') || nicheSections.contains('why_now')) 'Por quê': 1,
      }..removeWhere((_, v) => v == 0);
}

// ───────────────────────────── Prompt ─────────────────────────────

/// Prompt para gerar, numa IA externa, o mapeamento completo de [niche].
String buildImobNicheMapPrompt(MarketNiche niche, {required String infraName, InfraSector sector = kImobSector}) {
  final example = const JsonEncoder.withIndent('  ').convert({
    'resumo': 'Panorama do nicho em 3 a 5 frases.',
    'tese_uma_linha': 'Uma frase com a oportunidade deste nicho.',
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
    'justificativas': {for (final (k, _, _) in kImobScoreCriteria) k: 'uma frase explicando a nota'},
    'gastos_hoje': [
      {'item': 'ferramenta ou serviço que já paga', 'valor': 'R\$ .../mês', 'fonte': 'fonte e ano, ou estimativa'},
    ],
    'perfil': {
      'quem': 'Quem é o cliente típico deste nicho, em 2 a 3 frases.',
      'decisor': 'Quem decide a compra.',
      'porte': 'Tamanho típico: equipe, faturamento, volume de ${sector.volumeUnit}.',
      'rotina': 'Como é o dia a dia dele, onde o tempo escapa.',
      'ferramentas': [sector.nicheTools],
      'como_falam': ['frase que ele diria sobre o próprio problema'],
    },
    'dores': [
      {
        'titulo': 'Nome curto da dor',
        'onde': 'Em que momento da rotina ela aparece',
        'custo': 'Quanto custa, com estimativa em R\$',
        'frequencia': 'alta | media | baixa',
        'evidencia': 'Dado ou caso que prova',
      },
    ],
    'jornada': [
      {
        'etapa': 'atrai',
        'hoje': 'como o cliente deste nicho faz hoje',
        'perda': 'onde perde dinheiro ou tempo',
        'pontos_de_contato': sector.touchpoints,
        'ia_entra': ['sugestão concreta de onde a IA entra para este nicho'],
        'kpi': 'métrica impactada',
        'intensidade_ia': 'baixa | media | alta',
      },
    ],
    'players': [
      {'nome': '...', 'tipo': sector.nichePlayerKinds, 'preco': '...', 'forca': '...', 'fraqueza': '...', 'brecha': 'oportunidade para nós'},
    ],
    'abordagem': {
      'gancho': 'A frase que abre a conversa com este nicho.',
      'primeira_mensagem': 'Texto curto de primeira abordagem (WhatsApp ou LinkedIn).',
      'canais': ['onde alcançar esse público'],
      'objecoes': [
        {'objecao': 'o que costumam dizer', 'resposta': 'como responder'},
      ],
    },
    'tendencias': ['o que está mudando neste nicho'],
    'teses': {'mercado': '...', 'problema': '...', 'causa': '...', 'mecanismo': '...', 'resultado': '...'},
    'fontes': [
      {'titulo': '...', 'url': 'https://...', 'ano': '2024'},
    ],
  });

  final desc = niche.description.isEmpty ? '' : ' (${niche.description})';
  return '''
Você é um analista de mercado sênior do ${sector.sectorBr} e especialista em IA aplicada a vendas.

Faça o MAPEAMENTO COMPLETO do nicho "${niche.name}"$desc para a infraestrutura $infraName. Foque só neste nicho: quem é o cliente, o que dói, como ele opera, quem já o atende, quanto gasta hoje, quanto dá para cobrar e como abordá-lo. Não fale do ${sector.sectorBr} em geral.

O QUE ENTREGAR
1. Resumo e tese do nicho, descrição do problema central, por que este nicho e por que agora.
2. Market Data: quantidade de negócios, crescimento, capacidade, faturamento, LTV, tickets e como achar/abordar (só números nas faixas, sem "R\$" nem "%"). "tickets" é o preço que NÓS vamos cobrar; o que o cliente já paga vai em "gastos_hoje". Em "potencial_economico", só o ganho do cliente, sem projeção do nosso faturamento.
3. Niche Score: nota inteira de 0 a 5 em cada um dos 10 critérios (0 = não sei), com uma frase em "justificativas" para cada nota.
4. Perfil do cliente: quem é, quem decide, porte, rotina, ferramentas que já usa e como ele fala.
5. As dores: de 4 a 8, com onde aparecem, quanto custam e com que frequência (alta = toda semana, media = todo mês, baixa = eventual).
6. Jornada do cliente deste nicho nas 5 etapas, exatamente com estas chaves em "etapa": atrai, captura, converte, entrega, fideliza. Em cada uma: como funciona hoje, onde se perde dinheiro/tempo, pontos de contato, SUGESTÕES concretas de onde a IA pode entrar, KPI e intensidade da IA (baixa, media ou alta).
7. Players que já atendem este nicho (${sector.nichePlayersLine}): preço, força, fraqueza e brecha.
8. Abordagem: gancho, primeira mensagem, canais e as objeções mais comuns com a resposta.
9. Tendências do nicho, as 5 teses e as fontes usadas.

REGRAS
- "why_now" tem no máximo 2 frases e não repete macroeconomia (juros, crédito, portais): isso está no relatório de mercado.
- Dados do Brasil. Sempre cite fonte e ano quando houver número. Se não tiver como comprovar, escreva "estimativa".
- Escreva em português do Brasil, direto e específico para este nicho.
- Responda SOMENTE com um JSON válido, sem texto antes ou depois, exatamente neste formato (mesmas chaves):

$example
''';
}
