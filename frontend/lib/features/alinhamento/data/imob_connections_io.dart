part of 'imob_niche_io.dart';

// ───────────────────── Infraestrutura › Mapa de Conexões ─────────────────────

/// Letra do código de cada camada no prompt (`D1`, `I2`…); módulos usam `M`.
const _kLayerCodes = {
  'dados': 'D',
  'inteligencia': 'I',
  'orquestracao': 'O',
  'interface': 'F',
  'governanca': 'G',
};

/// Código de cada nó, na ordem em que aparece no prompt (código → id).
Map<String, String> imobConnectionCodes(List<InfraMapNode> nodes) {
  final count = <String, int>{};
  final codes = <String, String>{};
  for (final n in nodes) {
    final letter = n.isModule ? 'M' : _kLayerCodes[n.layer]!;
    final i = (count[letter] ?? 0) + 1;
    count[letter] = i;
    codes['$letter$i'] = n.id;
  }
  return codes;
}

/// Prompt para a IA propor as ligações e as jornadas entre as peças já cadastradas.
String buildImobConnectionsPrompt({
  required String infraName,
  required InfraGraph graph,
  String mechanism = '',
  String offer = '',
  InfraSector sector = kImobSector,
}) {
  final codes = imobConnectionCodes(graph.nodes);
  final codeOf = {for (final e in codes.entries) e.value: e.key};
  final inventory = StringBuffer();
  for (final spec in bizLayers) {
    inventory.writeln('${spec.name.toUpperCase()} (${spec.purpose})');
    final nodes = graph.nodes.where((n) => n.layer == spec.id).toList();
    if (nodes.isEmpty) inventory.writeln('- (vazia)');
    for (final n in nodes) {
      final kind = n.isModule ? 'módulo' : (layerItemType(n.layer, n.type)?.label ?? n.type);
      inventory.writeln('- ${codeOf[n.id]}: ${n.name} [$kind, ${n.status}]');
    }
  }
  final existing = [
    for (final l in graph.links)
      if (!l.ai) '- ${codeOf[l.from]} → ${codeOf[l.to]}${l.label.isEmpty ? '' : ' (${l.label})'}',
  ].join('\n');
  final example = const JsonEncoder.withIndent('  ').convert({
    'jornadas': [
      {
        'nome': 'nome curto do caso, ex.: Lead chega',
        'passos': ['F1', 'D1', 'I1', 'O1', 'F2', 'G1'],
      },
    ],
    'ligacoes': [
      {'de': 'D1', 'para': 'I1', 'rotulo': 'alimenta'},
    ],
  });
  return '''Você é um arquiteto de sistemas de IA especializado no ${sector.marketAnalyst}.

Mostre como as peças da infraestrutura abaixo se conectam. O ciclo é: Dados alimenta Inteligência, que decide para a Orquestração, que entrega na Interface, que devolve aprendizado para os Dados. A Governança mede e protege todas.

${_ctx(infraName: infraName, mechanism: mechanism, offer: offer, sector: sector)}
PEÇAS CADASTRADAS (use só estes códigos)
${inventory.toString().trim()}
${existing.isEmpty ? '' : '\nLIGAÇÕES JÁ FEITAS À MÃO (não repita):\n$existing\n'}
DIRETRIZES
- "ligacoes": quem entrega algo para quem. "rotulo" é o que passa de um para o outro, em até 3 palavras.
- "jornadas": de 3 a 5 casos reais do começo ao fim (${sector.customerSmall}), com os códigos na ordem em que o trabalho acontece.
- Não invente peças nem códigos. Se faltar uma peça, deixe a ligação de fora.
- Toda peça ativa deve aparecer em pelo menos uma ligação ou jornada.
- Não ligue um módulo (M) direto a outro módulo.

${_rules(sector)}
$example
''';
}

/// Ligações propostas pela IA. Só monta o rascunho; quem salva é a tela.
class ImobConnectionsImport {
  final List<InfraLink> links;
  final int journeys;
  const ImobConnectionsImport(this.links, this.journeys);

  static ImobConnectionsImport parse(String text, Map<String, String> codes) {
    final json = extractAiJson(text);
    final links = <InfraLink>[];
    var journeys = 0;

    void add(Object? from, Object? to, {String label = '', String journey = ''}) {
      final a = codes[_cleanText(from).toUpperCase()], b = codes[_cleanText(to).toUpperCase()];
      if (a == null || b == null || a == b) return;
      if (a.startsWith(kModuleNodePrefix) && b.startsWith(kModuleNodePrefix)) return;
      final link = InfraLink(a, b, label: clipText(label, kLinkLabelMax), journey: journey, ai: true);
      final i = links.indexWhere(link.sameEnds);
      if (i < 0) {
        links.add(link);
        return;
      }
      links[i] = InfraLink(a, b,
          label: links[i].label.isEmpty ? link.label : links[i].label,
          journey: mergeJourneys(links[i].journey, journey),
          ai: true);
    }

    final rawLinks = json['ligacoes'] ?? json['links'];
    if (rawLinks is List) {
      for (final e in rawLinks.whereType<Map>()) {
        add(e['de'] ?? e['from'], e['para'] ?? e['to'], label: _cleanText(e['rotulo'] ?? e['label']));
      }
    }
    final rawJourneys = json['jornadas'] ?? json['journeys'];
    if (rawJourneys is List) {
      for (final e in rawJourneys.whereType<Map>().take(8)) {
        final name = clipText(_cleanText(e['nome'] ?? e['name']).replaceAll('|', '/'), 24);
        final steps = e['passos'] ?? e['steps'];
        if (name.isEmpty || steps is! List || steps.length < 2) continue;
        journeys++;
        for (var i = 0; i + 1 < steps.length; i++) {
          add(steps[i], steps[i + 1], journey: name);
        }
      }
    }

    if (links.isEmpty) {
      throw const FormatException('O JSON não tem ligações com códigos válidos. Confira se a IA usou os códigos do prompt.');
    }
    return ImobConnectionsImport(links, journeys);
  }

  Map<String, int> get counts => {'Ligações': links.length, 'Jornadas': journeys};

  /// Substituir troca só as ligações criadas pela IA; as feitas à mão ficam.
  List<InfraLink> applyTo(List<InfraLink> current, {bool replace = false}) {
    final out = [
      for (final l in current)
        if (!replace || !l.ai) l,
    ];
    for (final l in links) {
      final i = out.indexWhere(l.sameEnds);
      if (i < 0) {
        out.add(l);
        continue;
      }
      out[i] = InfraLink(l.from, l.to,
          label: out[i].label.isEmpty ? l.label : out[i].label,
          journey: mergeJourneys(out[i].journey, l.journey),
          ai: out[i].ai);
    }
    return out;
  }
}
