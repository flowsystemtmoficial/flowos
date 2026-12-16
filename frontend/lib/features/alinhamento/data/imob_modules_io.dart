part of 'imob_niche_io.dart';

// ───────────────────── Banco de Módulos ─────────────────────

const _kModuleKinds = ['atendimento', 'ia', 'automacao', 'dados', 'observabilidade', 'outro'];
final _kCapabilityRe = RegExp(r'^[a-z][a-z0-9_-]*(\.[a-z][a-z0-9_-]*)+$');

/// Rascunho de módulo vindo da IA, no formato que `salvar('module', …)` espera.
class ImobModuleDraft {
  final String name, kind, layer, description, provider, version;
  final List<String> deliverables, provides, needs;
  const ImobModuleDraft({
    required this.name,
    required this.kind,
    required this.layer,
    this.description = '',
    this.provider = '',
    this.version = '1.0',
    this.deliverables = const [],
    this.provides = const [],
    this.needs = const [],
  });

  Map<String, dynamic> toSaveJson(String product) => {
        'name': name,
        'kind': kind,
        'layer': layer,
        'description': description,
        'provider': provider,
        'version': version,
        'provides': provides,
        'needs': needs,
        'deliverables': deliverables,
        'cover_url': '',
        'product': product,
        'status': 'ativo',
        'tools': const <Object>[],
      };
}

/// Resultado da importação de módulos do Banco de Módulos.
/// Só cria módulos novos: um nome que já existe na infra é ignorado (nunca sobrescreve capa, ferramentas ou conexões).
class ImobModulesImport {
  final List<ImobModuleDraft> modules;
  final int skipped;
  const ImobModulesImport(this.modules, {this.skipped = 0});

  static String _clip(String s, int max) => s.length > max ? s.substring(0, max).trim() : s;

  static String _key(String s) => s.trim().toLowerCase();

  static List<String> _ports(Object? v) {
    final out = <String>[];
    for (final p in _cleanList(v)) {
      final c = p.trim().toLowerCase().replaceAll(RegExp(r'\s+'), '');
      if (_kCapabilityRe.hasMatch(c) && !out.contains(c)) out.add(c);
    }
    return out.take(12).toList();
  }

  /// [existingNames]: nomes dos módulos que a infra já tem.
  static ImobModulesImport parse(String text, {Iterable<String> existingNames = const []}) {
    final json = extractAiJson(text);
    final raw = json['modulos'] ?? json['modules'];
    if (raw is! List || raw.isEmpty) {
      throw const FormatException('O JSON não tem "modulos". Confira se a IA seguiu o formato do prompt.');
    }
    final seen = existingNames.map(_key).toSet();
    final layers = bizLayers.map((l) => l.id).toSet();
    final out = <ImobModuleDraft>[];
    var skipped = 0;
    for (final e in raw.whereType<Map>()) {
      final m = _asMap(e);
      final name = _clip(_cleanText(m['nome'] ?? m['name']), 160);
      if (name.isEmpty) continue;
      if (!seen.add(_key(name))) {
        skipped++;
        continue;
      }
      if (out.length >= 30) break;
      final kindRaw = _cleanText(m['tipo'] ?? m['kind']).toLowerCase();
      final kind = _kModuleKinds.contains(kindRaw) ? kindRaw : 'outro';
      final layerRaw = _cleanText(m['camada'] ?? m['layer']).toLowerCase();
      final layer = layers.contains(layerRaw) ? layerRaw : layerForKind(kind);
      final version = _clip(_cleanText(m['versao'] ?? m['version']), 20);
      out.add(ImobModuleDraft(
        name: name,
        kind: kind,
        layer: layer,
        description: _clip(_cleanText(m['descricao'] ?? m['description']), 1000),
        provider: _clip(_cleanText(m['provedor'] ?? m['provider']), 120),
        version: version.isEmpty ? '1.0' : version,
        deliverables: _cleanList(m['entregaveis'] ?? m['deliverables']).map((d) => _clip(d, 200)).take(30).toList(),
        provides: _ports(m['entrega'] ?? m['provides']),
        needs: _ports(m['precisa'] ?? m['needs']),
      ));
    }
    if (out.isEmpty) {
      throw FormatException(skipped > 0
          ? 'Todos os módulos do JSON já existem no banco.'
          : 'Nenhum módulo com nome em "modulos".');
    }
    return ImobModulesImport(out, skipped: skipped);
  }

  Map<String, int> get counts => {
        'Módulos novos': modules.length,
        for (final l in bizLayers) l.name: modules.where((m) => m.layer == l.id).length,
        'Entregáveis': modules.fold(0, (a, m) => a + m.deliverables.length),
        'Já existiam (ignorados)': skipped,
      };
}

/// Prompt do Banco de Módulos: peças reutilizáveis que a infra entrega, distribuídas pelas 5 camadas.
String buildImobModulesPrompt({
  required String infraName,
  String mechanism = '',
  String offer = '',
  String focusNiche = '',
  List<(String name, String layer)> existing = const [],
  List<String> knownCapabilities = const [],
  InfraSector sector = kImobSector,
}) {
  final example = const JsonEncoder.withIndent('  ').convert({
    'modulos': [
      {
        'nome': 'Atendimento · WhatsApp',
        'camada': 'interface (ou: dados, inteligencia, orquestracao, governanca)',
        'tipo': _kModuleKinds.join(' | '),
        'descricao': 'o que o módulo faz, em 1 a 2 frases',
        'provedor': 'tecnologia ou parceiro (opcional)',
        'versao': '1.0',
        'entregaveis': ['o que o cliente recebe de concreto, um por item'],
        'entrega': ['canal.mensagens'],
        'precisa': ['cerebro.resposta'],
      },
    ],
  });
  String line(String label, String v) => v.trim().isEmpty ? '' : '- $label: ${v.trim()}\n';
  final already = existing.isEmpty
      ? ''
      : '\nMÓDULOS QUE JÁ EXISTEM (não repita):\n${existing.map((e) => '- ${e.$1} (${layerSpec(e.$2).name})').join('\n')}\n';
  final caps = knownCapabilities.isEmpty
      ? ''
      : '\nCAPACIDADES JÁ USADAS NA INFRA (reaproveite estes ids quando fizer sentido): ${knownCapabilities.join(', ')}\n';
  return '''Você é um arquiteto de produto e plataforma especializado no ${sector.marketAnalyst}.

Monte o BANCO DE MÓDULOS da infraestrutura abaixo: as peças reutilizáveis que ela entrega ao ${sector.customer}. Cada módulo diz o que entrega, o que exige e a que camada da infraestrutura pertence.

${_ctx(infraName: infraName, mechanism: mechanism, offer: offer, sector: sector)}${line('Nicho em foco', focusNiche)}$already$caps
CAMADAS (campo "camada"):
${[for (final l in bizLayers) '- ${l.id} (${l.name}): ${l.principle}'].join('\n')}

DIRETRIZES
- De 6 a 15 módulos, bem distribuídos pelas camadas, nomes curtos no formato "Área · Função" (ex.: "Atendimento · WhatsApp").
- Cada módulo é uma peça que o ${sector.customer} entende e valoriza; evite jargão técnico na descrição e nos entregáveis.
- Entregáveis são coisas concretas e verificáveis (de 2 a 6 por módulo), não promessas vagas.
- "entrega" e "precisa" são capacidades no formato dominio.capacidade (minúsculas, ex.: leads.captura, canal.mensagens), no máximo 12; use "precisa" para mostrar dependências reais entre módulos.
- Não invente ferramentas, preços nem conexões: o app cuida disso depois.
- "tipo" só aceita um dos valores listados; "camada" só aceita um dos ids acima.

${_rules(sector)}
$example
''';
}
