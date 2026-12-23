/// Lê uma lista colada ou digitada e devolve um item por linha com o seu nível.
/// Recuo (espaços/tab) e títulos Markdown viram subníveis; marcadores são removidos.
List<({int depth, String text})> parseMindMapOutline(String source) {
  final marker = RegExp(r'^(?:[-*+•◦▪]\s+|\d+[.)]\s+|\[[ xX]\]\s+)+');
  final heading = RegExp(r'^(#{1,6})\s+');
  final items = <({int depth, String text})>[];
  final indents = <int>[];
  var headingDepth = -1;
  for (final raw in source.split('\n')) {
    var line = raw.replaceAll('\t', '    ').trimRight();
    final indent = line.length - line.trimLeft().length;
    line = line.trimLeft();
    final title = heading.firstMatch(line);
    if (title != null) {
      headingDepth = title.group(1)!.length - 1;
      indents.clear();
      final text = line.substring(title.end).trim();
      if (text.isNotEmpty) items.add((depth: headingDepth, text: text));
      continue;
    }
    final text = line.replaceFirst(marker, '').trim();
    if (text.isEmpty) continue;
    while (indents.isNotEmpty && indents.last >= indent) {
      indents.removeLast();
    }
    items.add((depth: headingDepth + 1 + indents.length, text: text));
    indents.add(indent);
  }
  return items;
}
