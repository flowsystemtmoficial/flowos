import 'dart:convert';

import 'imob_market_map.dart' show ImobPlayer, extractAiJson;
import 'infra_sector.dart';

/// Mapeamento de concorrentes de uma infra, gravado no `details` do mercado dela em
/// [kCompetitorsKey]. O formato é o mesmo JSON que o prompt pede para a IA devolver.
const kCompetitorsKey = 'competitors_map_json';

/// Situação de uma funcionalidade num concorrente (ou em nós). Vazio = não sabemos.
const kFeatureStates = <String, String>{'': '?', 'sim': 'Sim', 'parcial': 'Parcial', 'nao': 'Não'};

String _s(Object? v) => v == null ? '' : '$v'.trim();
Map<String, dynamic> _m(Object? v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
List<Map<String, dynamic>> _lm(Object? v) => [
      for (final e in (v is List ? v : const [])) if (e is Map) Map<String, dynamic>.from(e),
    ];
String _key(String v) => v.trim().toLowerCase();

String _state(Object? v) {
  final s = _key(_s(v)).replaceAll('ã', 'a');
  return kFeatureStates.containsKey(s) ? s : '';
}

String _pick(String mine, String other, bool replace) =>
    replace ? (other.isNotEmpty ? other : mine) : (mine.isNotEmpty ? mine : other);

/// Junta por chave: o item repetido passa por [join]; o novo entra no fim. Nada é removido.
List<T> _mergeBy<T>(List<T> mine, List<T> other, String Function(T) key, T Function(T, T) join) {
  final result = [...mine];
  for (final item in other) {
    final k = _key(key(item));
    final i = result.indexWhere((e) => _key(key(e)) == k);
    if (i < 0) {
      result.add(item);
    } else {
      result[i] = join(result[i], item);
    }
  }
  return result;
}

class CompetitorPlan {
  final String nome, preco, setup, contrato, inclui;
  const CompetitorPlan({this.nome = '', this.preco = '', this.setup = '', this.contrato = '', this.inclui = ''});
  factory CompetitorPlan.fromJson(Map<String, dynamic> j) => CompetitorPlan(
        nome: _s(j['nome']),
        preco: _s(j['preco']),
        setup: _s(j['setup']),
        contrato: _s(j['contrato']),
        inclui: _s(j['inclui']),
      );
  Map<String, dynamic> toJson() => {'nome': nome, 'preco': preco, 'setup': setup, 'contrato': contrato, 'inclui': inclui};
  CompetitorPlan merge(CompetitorPlan o, bool r) => CompetitorPlan(
        nome: nome,
        preco: _pick(preco, o.preco, r),
        setup: _pick(setup, o.setup, r),
        contrato: _pick(contrato, o.contrato, r),
        inclui: _pick(inclui, o.inclui, r),
      );
}

class CompetitorComplaint {
  final String texto, fonte, url;
  const CompetitorComplaint({this.texto = '', this.fonte = '', this.url = ''});
  factory CompetitorComplaint.fromJson(Map<String, dynamic> j) =>
      CompetitorComplaint(texto: _s(j['texto']), fonte: _s(j['fonte']), url: _s(j['url']));
  Map<String, dynamic> toJson() => {'texto': texto, 'fonte': fonte, 'url': url};
}

/// Print do site do concorrente. [id] é o arquivo em `/uploads`.
class CompetitorImage {
  final String id, legenda;
  const CompetitorImage({required this.id, this.legenda = ''});
  factory CompetitorImage.fromJson(Map<String, dynamic> j) =>
      CompetitorImage(id: _s(j['id']), legenda: _s(j['legenda']));
  Map<String, dynamic> toJson() => {'id': id, 'legenda': legenda};
}

class Competitor {
  final String nome, site, tipo, forca, fraqueza, brecha, copiar;
  final String instagram, anuncios, promessa, captacao;
  final List<CompetitorPlan> planos;
  final List<CompetitorComplaint> reclamacoes;
  final List<CompetitorImage> images;

  /// Chave = nome da funcionalidade em minúsculas; valor = chave de [kFeatureStates].
  final Map<String, String> funcionalidades;

  /// Marcado à mão na tela ("Concorrente Mapeado"). A IA não marca.
  final bool mapeado;

  const Competitor({
    required this.nome,
    this.site = '',
    this.tipo = '',
    this.forca = '',
    this.fraqueza = '',
    this.brecha = '',
    this.copiar = '',
    this.instagram = '',
    this.anuncios = '',
    this.promessa = '',
    this.captacao = '',
    this.planos = const [],
    this.reclamacoes = const [],
    this.images = const [],
    this.funcionalidades = const {},
    this.mapeado = false,
  });

  factory Competitor.fromJson(Map<String, dynamic> j) {
    final canais = _m(j['canais']);
    return Competitor(
      nome: _s(j['nome']),
      site: _s(j['site']),
      tipo: _s(j['tipo']),
      forca: _s(j['forca']),
      fraqueza: _s(j['fraqueza']),
      brecha: _s(j['brecha']),
      copiar: _s(j['copiar']),
      instagram: _s(canais['instagram']),
      anuncios: _s(canais['anuncios']),
      promessa: _s(canais['promessa']),
      captacao: _s(canais['captacao']),
      planos: _lm(j['planos']).map(CompetitorPlan.fromJson).where((e) => e.nome.isNotEmpty || e.preco.isNotEmpty).toList(),
      reclamacoes: _lm(j['reclamacoes']).map(CompetitorComplaint.fromJson).where((e) => e.texto.isNotEmpty).toList(),
      images: _lm(j['images']).map(CompetitorImage.fromJson).where((e) => e.id.isNotEmpty).toList(),
      funcionalidades: {
        for (final e in _m(j['funcionalidades']).entries)
          if (_state(e.value).isNotEmpty) _key(e.key): _state(e.value),
      },
      mapeado: j['mapeado'] == true,
    );
  }

  Map<String, dynamic> toJson() => {
        'nome': nome,
        'site': site,
        'tipo': tipo,
        'forca': forca,
        'fraqueza': fraqueza,
        'brecha': brecha,
        'copiar': copiar,
        'canais': {'instagram': instagram, 'anuncios': anuncios, 'promessa': promessa, 'captacao': captacao},
        'planos': [for (final e in planos) e.toJson()],
        'reclamacoes': [for (final e in reclamacoes) e.toJson()],
        'images': [for (final e in images) e.toJson()],
        'funcionalidades': funcionalidades,
        'mapeado': mapeado,
      };

  Competitor copyWith({
    String? nome,
    String? site,
    String? tipo,
    String? forca,
    String? fraqueza,
    String? brecha,
    String? copiar,
    String? instagram,
    String? anuncios,
    String? promessa,
    String? captacao,
    List<CompetitorPlan>? planos,
    List<CompetitorComplaint>? reclamacoes,
    List<CompetitorImage>? images,
    Map<String, String>? funcionalidades,
    bool? mapeado,
  }) =>
      Competitor(
        nome: nome ?? this.nome,
        site: site ?? this.site,
        tipo: tipo ?? this.tipo,
        forca: forca ?? this.forca,
        fraqueza: fraqueza ?? this.fraqueza,
        brecha: brecha ?? this.brecha,
        copiar: copiar ?? this.copiar,
        instagram: instagram ?? this.instagram,
        anuncios: anuncios ?? this.anuncios,
        promessa: promessa ?? this.promessa,
        captacao: captacao ?? this.captacao,
        planos: planos ?? this.planos,
        reclamacoes: reclamacoes ?? this.reclamacoes,
        images: images ?? this.images,
        funcionalidades: funcionalidades ?? this.funcionalidades,
        mapeado: mapeado ?? this.mapeado,
      );

  Competitor merge(Competitor o, bool r) => Competitor(
        nome: nome,
        site: _pick(site, o.site, r),
        tipo: _pick(tipo, o.tipo, r),
        forca: _pick(forca, o.forca, r),
        fraqueza: _pick(fraqueza, o.fraqueza, r),
        brecha: _pick(brecha, o.brecha, r),
        copiar: _pick(copiar, o.copiar, r),
        instagram: _pick(instagram, o.instagram, r),
        anuncios: _pick(anuncios, o.anuncios, r),
        promessa: _pick(promessa, o.promessa, r),
        captacao: _pick(captacao, o.captacao, r),
        planos: _mergeBy(planos, o.planos, (e) => e.nome, (a, b) => a.merge(b, r)),
        reclamacoes: _mergeBy(reclamacoes, o.reclamacoes, (e) => e.texto, (a, _) => a),
        images: _mergeBy(images, o.images, (e) => e.id, (a, _) => a),
        funcionalidades: r ? {...funcionalidades, ...o.funcionalidades} : {...o.funcionalidades, ...funcionalidades},
        mapeado: mapeado,
      );

  /// Preço do plano mais barato, como foi escrito. Vazio se nenhum tiver valor em número.
  String get menorPreco {
    var best = double.infinity;
    var label = '';
    for (final p in planos) {
      final match = RegExp(r'\d[\d.]*(,\d+)?').firstMatch(p.preco);
      if (match == null) continue;
      final value = double.tryParse(match.group(0)!.replaceAll('.', '').replaceAll(',', '.'));
      if (value != null && value < best) {
        best = value;
        label = p.preco;
      }
    }
    return label;
  }
}

class CompetitorFeature {
  final String nome, nos;
  const CompetitorFeature({required this.nome, this.nos = ''});
  factory CompetitorFeature.fromJson(Map<String, dynamic> j) =>
      CompetitorFeature(nome: _s(j['nome']), nos: _state(j['nos']));
  Map<String, dynamic> toJson() => {'nome': nome, 'nos': nos};
}

class CompetitorMap {
  final List<Competitor> concorrentes;
  final List<CompetitorFeature> funcionalidades;
  final String atualizadoEm;

  const CompetitorMap({this.concorrentes = const [], this.funcionalidades = const [], this.atualizadoEm = ''});

  factory CompetitorMap.fromJson(Map<String, dynamic> j) => CompetitorMap(
        concorrentes: _lm(j['concorrentes']).map(Competitor.fromJson).where((e) => e.nome.isNotEmpty).toList(),
        funcionalidades:
            _lm(j['funcionalidades']).map(CompetitorFeature.fromJson).where((e) => e.nome.isNotEmpty).toList(),
        atualizadoEm: _s(j['atualizado_em']),
      );

  factory CompetitorMap.fromDetails(Map<String, dynamic> details) {
    final raw = details[kCompetitorsKey];
    if (raw is Map) return CompetitorMap.fromJson(_m(raw));
    if (raw is String && raw.trim().isNotEmpty) {
      try {
        return CompetitorMap.fromJson(_m(jsonDecode(raw)));
      } on FormatException {
        return const CompetitorMap();
      }
    }
    return const CompetitorMap();
  }

  Map<String, dynamic> toJson() => {
        'atualizado_em': atualizadoEm,
        'funcionalidades': [for (final e in funcionalidades) e.toJson()],
        'concorrentes': [for (final e in concorrentes) e.toJson()],
      };

  Map<String, dynamic> toDetailsFields() => {kCompetitorsKey: jsonEncode(toJson())};

  CompetitorMap copyWith({List<Competitor>? concorrentes, List<CompetitorFeature>? funcionalidades, String? atualizadoEm}) =>
      CompetitorMap(
        concorrentes: concorrentes ?? this.concorrentes,
        funcionalidades: funcionalidades ?? this.funcionalidades,
        atualizadoEm: atualizadoEm ?? this.atualizadoEm,
      );

  Competitor? byName(String nome) {
    for (final c in concorrentes) {
      if (_key(c.nome) == _key(nome)) return c;
    }
    return null;
  }

  /// Mesclar: só preenche o vazio e acrescenta o novo. Substituir: o que vier preenchido vence.
  /// Em nenhum dos dois se remove concorrente, plano ou print.
  CompetitorMap merge(CompetitorMap other, {bool replace = false}) => copyWith(
        concorrentes: _mergeBy(concorrentes, other.concorrentes, (e) => e.nome, (a, b) => a.merge(b, replace)),
        funcionalidades: _mergeBy(
          funcionalidades,
          other.funcionalidades,
          (e) => e.nome,
          (a, b) => CompetitorFeature(nome: a.nome, nos: _pick(a.nos, b.nos, replace)),
        ),
      );

  /// Acrescenta os players já mapeados na tela Mercado, sem mexer no que foi preenchido aqui.
  CompetitorMap mergePlayers(List<ImobPlayer> players) => merge(CompetitorMap(concorrentes: [
        for (final p in players)
          Competitor(
            nome: p.nome,
            tipo: p.tipo,
            forca: p.forca,
            fraqueza: p.fraqueza,
            brecha: p.brecha,
            planos: [if (p.preco.isNotEmpty) CompetitorPlan(nome: 'Preço divulgado', preco: p.preco)],
          ),
      ]));

  Map<String, int> get counts => {
        'Concorrentes': concorrentes.length,
        'Planos': concorrentes.fold(0, (n, c) => n + c.planos.length),
        'Reclamações': concorrentes.fold(0, (n, c) => n + c.reclamacoes.length),
        'Funcionalidades': funcionalidades.length,
      };

  static CompetitorMap fromAiText(String text) {
    final map = CompetitorMap.fromJson(extractAiJson(text));
    if (map.concorrentes.isEmpty) {
      throw const FormatException('O JSON não trouxe nenhum concorrente. Confira se a IA seguiu o formato do prompt.');
    }
    // Prints são sempre enviados pela tela (a IA não tem os arquivos) e a marca de mapeado é só manual.
    return map.copyWith(
        concorrentes: [for (final c in map.concorrentes) c.copyWith(images: const [], mapeado: false)]);
  }
}

/// Prompt para mapear os concorrentes numa IA externa. [known] são os já cadastrados.
String buildCompetitorsPrompt({
  required String infraName,
  InfraSector sector = kImobSector,
  List<String> known = const [],
}) {
  final example = const JsonEncoder.withIndent('  ').convert({
    'funcionalidades': [
      {'nome': 'nome curto da funcionalidade', 'nos': ''},
    ],
    'concorrentes': [
      {
        'nome': '...',
        'site': 'https://...',
        'tipo': sector.playerKinds,
        'forca': '...',
        'fraqueza': '...',
        'brecha': 'oportunidade para nós',
        'copiar': 'o que vale copiar do site, da oferta ou do produto',
        'canais': {'instagram': '@...', 'anuncios': '...', 'promessa': 'frase principal do site', 'captacao': '...'},
        'planos': [
          {'nome': '...', 'preco': 'R\$ .../mês', 'setup': 'R\$ ...', 'contrato': 'mensal | anual', 'inclui': '...'},
        ],
        'reclamacoes': [
          {'texto': 'o que o cliente reclama', 'fonte': 'Reclame Aqui | loja de app | avaliação', 'url': 'https://...'},
        ],
        'funcionalidades': {'nome curto da funcionalidade': 'sim | parcial | nao'},
      },
    ],
  });
  final already = known.isEmpty
      ? ''
      : '\nJá cadastrados (complete os dados deles com o mesmo nome e traga também outros): ${known.join(', ')}.\n';

  return '''
Você é um analista de inteligência competitiva especializado no ${sector.marketAnalyst}.

Mapeie os CONCORRENTES do $infraName no Brasil. Contexto: ${sector.sectorLine}. O que o nosso produto faz: ${sector.productDoes}
Considere concorrentes diretos e indiretos (${sector.competitors}) e ${sector.nicheTools}.
$already
O QUE ENTREGAR
1. De 8 a 15 concorrentes, com site oficial, tipo, força, fraqueza, brecha para nós e o que vale copiar.
2. Planos e preços de cada um: valor, setup, contrato e o que inclui.
3. Canais e marketing: Instagram, anúncios ativos (Biblioteca de Anúncios da Meta), promessa principal e como captam clientes.
4. Reclamações reais de clientes, com fonte e link.
5. De 10 a 20 funcionalidades comparáveis e, para cada concorrente, se ele tem (sim, parcial ou nao). Deixe "nos" vazio.

REGRAS
- Use apenas empresas e informações que você conseguiu verificar. Sem informação, deixe o campo vazio; não invente preço, link nem reclamação.
- Use em "funcionalidades" de cada concorrente exatamente os mesmos nomes da lista geral.
- Escreva em português do Brasil, direto e específico.
- Responda SOMENTE com um JSON válido, sem texto antes ou depois, exatamente neste formato (mesmas chaves):

$example
''';
}
