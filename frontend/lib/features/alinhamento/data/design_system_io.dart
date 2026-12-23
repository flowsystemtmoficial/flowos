import 'dart:convert';

import '../../../core/theme/design_tokens.dart';
import 'imob_market_map.dart' show extractAiJson;
import 'imob_screen_export.dart' show ImobExportDoc;

/// Resposta da IA para o Design System.
class DesignSystemImport {
  final DesignSystem system;
  const DesignSystemImport(this.system);

  /// Aceita `{base, apps}`, dentro de `{"design_system": {...}}`, ou só os tokens (vira a base).
  static DesignSystemImport parse(String text) {
    var json = extractAiJson(text);
    if (json['design_system'] is Map) json = Map<String, dynamic>.from(json['design_system'] as Map);
    final system = json['base'] is Map || json['apps'] is Map
        ? DesignSystem.fromJson(json)
        : DesignSystem(base: DesignTokens.fromJson(json));
    if (system.isEmpty) {
      throw const FormatException('O JSON não tem nenhum item do Design System. Confira se a IA seguiu o formato.');
    }
    return DesignSystemImport(system);
  }

  Map<String, int> get counts => {
        'Cores da base': system.base.colors.length,
        'Fontes': [system.base.headingFont, system.base.bodyFont].where((f) => f.isNotEmpty).length,
        'Cantos': system.base.radius.length,
        'Aplicações com ajuste': system.apps.length,
      };

  /// Mesclar só preenche o que está vazio; substituir deixa o que veio vencer.
  DesignSystem applyTo(DesignSystem current, {bool replace = false}) {
    DesignTokens join(DesignTokens mine, DesignTokens theirs) => replace ? mine.merge(theirs) : theirs.merge(mine);
    return DesignSystem(
      base: join(current.base, system.base),
      apps: {
        for (final key in {...current.apps.keys, ...system.apps.keys})
          key: join(current.apps[key] ?? DesignTokens.empty, system.apps[key] ?? DesignTokens.empty),
      },
    );
  }
}

String _markdownBlock(String title, DesignTokens t) {
  if (t.isEmpty) return '## $title\n\nSem ajustes.';
  final lines = <String>[
    if (t.mode.isNotEmpty) '- Modo: ${t.mode == 'light' ? 'claro' : 'escuro'}',
    for (final (key, label) in kDesignColorKeys)
      if (t.colors[key] != null) '- $label: #${t.colors[key]}',
    if (t.headingFont.isNotEmpty) '- Fonte dos títulos: ${t.headingFont}',
    if (t.bodyFont.isNotEmpty) '- Fonte do texto: ${t.bodyFont}',
    for (final (key, label) in kDesignRadiusKeys)
      if (t.radius[key] != null) '- Cantos de ${label.toLowerCase()}: ${t.radius[key]}px',
  ];
  return '## $title\n\n${lines.join('\n')}';
}

ImobExportDoc? designSystemExport(DesignSystem system, List<(String, String)> apps, {required String label}) {
  if (system.isEmpty) return null;
  final title = '$label · Design System';
  final body = [
    _markdownBlock('Base', system.base),
    for (final (key, name) in apps) _markdownBlock(name, system.apps[key] ?? DesignTokens.empty),
  ].join('\n\n');
  return ImobExportDoc(
    title: title,
    name: '${label}_design_system',
    markdown: '# $title\n\n$body\n',
    json: const JsonEncoder.withIndent('  ').convert({'design_system': system.toJson()}),
  );
}

String buildDesignSystemPrompt({
  required String infraName,
  required String segment,
  required List<(String, String)> apps,
  required DesignSystem current,
  required String identityColor,
  required String brandContext,
}) =>
    '''
Você é um designer de produto sênior. Crie o Design System das aplicações de "$infraName" ($segment).

Aplicações: ${apps.map((a) => '${a.$2} (chave "${a.$1}")').join(', ')}.
Cor primária da identidade visual: ${identityColor.isEmpty ? 'não definida' : '#$identityColor'}.
${brandContext.isEmpty ? '' : '\nSobre a marca:\n$brandContext\n'}
Design System atual (preserve o que fizer sentido):
${const JsonEncoder.withIndent('  ').convert(current.toJson())}

Regras:
- "base" vale para todas as aplicações; em "apps" coloque só o que uma aplicação precisa mudar (ex.: PDV usado em balcão com muita luz).
- Cores em hex de 6 dígitos, sem #. Contraste mínimo de 4.5:1 entre texto e fundo e no texto sobre a cor primária.
- Fontes permitidas: ${kDesignFonts.join(', ')}.
- Cantos inteiros de 0 a 32.
- "mode" é "dark" ou "light". Prefira "dark".

Responda só com o JSON:
{
  "base": {
    "mode": "dark",
    "colors": {${kDesignColorKeys.map((c) => '"${c.$1}": ""').join(', ')}},
    "fonts": {"heading": "", "body": ""},
    "radius": {"button": 12, "input": 12, "card": 16}
  },
  "apps": {}
}
''';
