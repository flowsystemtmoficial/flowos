import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

import '../../../fitflow/core/utils/file_saver.dart';

/// Nó do mapa mental já organizado em árvore (ordem visual de cima pra baixo),
/// usado pelas exportações em Markdown e PDF.
class MindMapOutlineNode {
  final String text;
  final bool bold;
  final String description;
  final List<String> bullets;
  final List<Map<String, String>> pdfs;

  /// Links de sites do nó (`node['urls']`).
  final List<Map<String, String>> urls;

  /// Nomes dos concorrentes vinculados (`node['competitors']`).
  final List<String> competitors;
  final String? imageUrl;

  /// Textos dos nós para os quais este nó aponta (`node['links']`).
  final List<String> linkedNodes;

  /// Títulos dos mapas mentais vinculados (`node['mapLinks']`).
  final List<String> linkedMaps;
  final List<MindMapOutlineNode> children;

  MindMapOutlineNode({
    required this.text,
    required this.bold,
    this.description = '',
    required this.bullets,
    required this.pdfs,
    this.urls = const [],
    this.competitors = const [],
    required this.imageUrl,
    required this.linkedNodes,
    required this.linkedMaps,
    required this.children,
  });
}

/// Mapas mentais vinculados a um nó (`node['mapLinks']` = `[{id, title}]`).
List<Map<String, String>> mindMapNodeMapLinks(Map<String, dynamic> node) {
  final raw = node['mapLinks'];
  if (raw is! List) return [];
  return raw
      .whereType<Map>()
      .map(
        (m) => {
          'id': m['id']?.toString() ?? '',
          'title': m['title']?.toString() ?? 'Mapa',
        },
      )
      .where((m) => m['id']!.isNotEmpty)
      .toList();
}

/// PDFs vinculados a um nó (`node['pdfs']` = `[{name, url}]`).
List<Map<String, String>> mindMapNodePdfs(Map<String, dynamic> node) {
  final raw = node['pdfs'];
  if (raw is! List) return [];
  return raw
      .whereType<Map>()
      .map(
        (p) => {
          'name': p['name']?.toString() ?? 'PDF',
          'url': p['url']?.toString() ?? '',
        },
      )
      .where((p) => p['url']!.isNotEmpty)
      .toList();
}

/// Links de sites de um nó (`node['urls']` = `[{name, url}]`). `node['links']`
/// é outra coisa: ligação nó → nó.
List<Map<String, String>> mindMapNodeUrls(Map<String, dynamic> node) {
  final raw = node['urls'];
  if (raw is! List) return [];
  return raw
      .whereType<Map>()
      .map(
        (u) => {
          'name': u['name']?.toString() ?? 'Link',
          'url': u['url']?.toString() ?? '',
        },
      )
      .where((u) => u['url']!.isNotEmpty)
      .toList();
}

/// Concorrentes vinculados a um nó (`node['competitors']` = `[nome]`).
List<String> mindMapNodeCompetitors(Map<String, dynamic> node) {
  final raw = node['competitors'];
  if (raw is! List) return [];
  return raw
      .map((c) => c?.toString() ?? '')
      .where((c) => c.trim().isNotEmpty)
      .toList();
}

/// Monta a árvore a partir da raiz (inclui ramos colapsados). Nós soltos, sem
/// ligação com a raiz, vão em [orphans].
({MindMapOutlineNode? root, List<MindMapOutlineNode> orphans})
buildMindMapOutline(
  List<Map<String, dynamic>> nodes,
  List<Map<String, dynamic>> edges,
) {
  final byId = {for (final n in nodes) n['id'] as String: n};
  final childrenOf = <String, List<String>>{};
  final hasParent = <String>{};
  for (final e in edges) {
    final from = e['from'] as String;
    final to = e['to'] as String;
    if (!byId.containsKey(from) || !byId.containsKey(to)) continue;
    childrenOf.putIfAbsent(from, () => []).add(to);
    hasParent.add(to);
  }
  double yOf(String id) => (byId[id]?['y'] as num?)?.toDouble() ?? 0;

  final visited = <String>{};
  MindMapOutlineNode? build(String id) {
    final node = byId[id];
    if (node == null || !visited.add(id)) return null;
    final childIds = [...?childrenOf[id]]
      ..sort((a, b) => yOf(a).compareTo(yOf(b)));
    final rawBullets = node['bullets'];
    final imageUrl = node['imageUrl']?.toString();
    final rawLinks = node['links'];
    return MindMapOutlineNode(
      text: node['text']?.toString() ?? '',
      bold: node['bold'] == true,
      description: (node['description']?.toString() ?? '').trim(),
      linkedNodes: rawLinks is List
          ? [
              for (final l in rawLinks)
                if (byId[l?.toString()] != null && l != id)
                  byId[l.toString()]!['text']?.toString() ?? '',
            ]
          : const [],
      linkedMaps: mindMapNodeMapLinks(node).map((m) => m['title']!).toList(),
      bullets: rawBullets is List
          ? rawBullets
                .map((b) => b?.toString() ?? '')
                .where((b) => b.trim().isNotEmpty)
                .toList()
          : const [],
      pdfs: mindMapNodePdfs(node),
      urls: mindMapNodeUrls(node),
      competitors: mindMapNodeCompetitors(node),
      imageUrl: (imageUrl == null || imageUrl.isEmpty) ? null : imageUrl,
      children: [for (final c in childIds) ?build(c)],
    );
  }

  final rootNode = nodes.firstWhere(
    (n) => n['isRoot'] == true,
    orElse: () => nodes.isEmpty ? <String, dynamic>{} : nodes.first,
  );
  final root = rootNode['id'] == null ? null : build(rootNode['id'] as String);

  final orphanIds =
      nodes
          .map((n) => n['id'] as String)
          .where((id) => !visited.contains(id) && !hasParent.contains(id))
          .toList()
        ..sort((a, b) => yOf(a).compareTo(yOf(b)));
  return (root: root, orphans: [for (final id in orphanIds) ?build(id)]);
}

String _mdEscape(String text) =>
    text.replaceAll('\n', ' ').replaceAllMapped(
      RegExp(r'([\\`*_\[\]])'),
      (m) => '\\${m[1]}',
    );

/// Raiz vira título (`#`); o restante vira lista aninhada. Bullets do nó
/// aparecem em itálico logo abaixo dele, antes dos filhos.
String buildMindMapMarkdown(
  String title,
  ({MindMapOutlineNode? root, List<MindMapOutlineNode> orphans}) outline,
) {
  final buf = StringBuffer();

  void writeExtras(MindMapOutlineNode n, String indent) {
    if (n.imageUrl != null) buf.writeln('$indent- ![imagem](${n.imageUrl})');
    if (n.description.isNotEmpty) {
      buf.writeln('$indent- 📝 ${_mdEscape(n.description)}');
    }
    for (final b in n.bullets) {
      buf.writeln('$indent- *${_mdEscape(b)}*');
    }
    for (final p in n.pdfs) {
      buf.writeln('$indent- 📄 [${_mdEscape(p['name']!)}](${p['url']})');
    }
    for (final u in n.urls) {
      buf.writeln('$indent- 🔗 [${_mdEscape(u['name']!)}](${u['url']})');
    }
    for (final l in n.linkedNodes) {
      buf.writeln('$indent- ↗ Ver: ${_mdEscape(l)}');
    }
    for (final m in n.linkedMaps) {
      buf.writeln('$indent- 🗺 Mapa: ${_mdEscape(m)}');
    }
    for (final c in n.competitors) {
      buf.writeln('$indent- 🥊 Concorrente: ${_mdEscape(c)}');
    }
  }

  void writeNode(MindMapOutlineNode n, int depth) {
    final indent = '  ' * depth;
    final text = _mdEscape(n.text);
    buf.writeln('$indent- ${n.bold ? '**$text**' : text}');
    writeExtras(n, '$indent  ');
    for (final c in n.children) {
      writeNode(c, depth + 1);
    }
  }

  final root = outline.root;
  buf.writeln('# ${_mdEscape(root?.text.isNotEmpty == true ? root!.text : title)}');
  buf.writeln();
  if (root != null) {
    writeExtras(root, '');
    for (final c in root.children) {
      writeNode(c, 0);
    }
  }
  if (outline.orphans.isNotEmpty) {
    buf.writeln();
    buf.writeln('## Ideias soltas');
    buf.writeln();
    for (final o in outline.orphans) {
      writeNode(o, 0);
    }
  }
  return buf.toString();
}

/// PDF com a imagem do mapa na 1ª página e a estrutura em texto (com links
/// clicáveis para os PDFs vinculados) nas seguintes.
Future<Uint8List> buildMindMapPdf({
  required String title,
  required Uint8List mapPng,
  required double imageWidth,
  required double imageHeight,
  required ({MindMapOutlineNode? root, List<MindMapOutlineNode> orphans})
  outline,
}) async {
  pw.ThemeData? theme;
  try {
    theme = pw.ThemeData.withFont(
      base: await PdfGoogleFonts.interRegular(),
      bold: await PdfGoogleFonts.interBold(),
      italic: await PdfGoogleFonts.interItalic(),
    );
  } catch (_) {
    // Sem rede: usa a fonte padrão do PDF (cobre acentos do português).
  }

  final doc = pw.Document(title: title, theme: theme);
  final landscape = imageWidth >= imageHeight;
  final mapFormat = landscape
      ? PdfPageFormat.a4.landscape
      : PdfPageFormat.a4.portrait;

  doc.addPage(
    pw.Page(
      pageFormat: mapFormat,
      margin: const pw.EdgeInsets.all(24),
      build: (_) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            title,
            style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 12),
          pw.Expanded(
            child: pw.Center(
              child: pw.Image(pw.MemoryImage(mapPng), fit: pw.BoxFit.contain),
            ),
          ),
        ],
      ),
    ),
  );

  final linkStyle = const pw.TextStyle(
    color: PdfColors.blue700,
    decoration: pw.TextDecoration.underline,
    fontSize: 10,
  );

  List<pw.Widget> nodeWidgets(MindMapOutlineNode n, int depth) {
    final left = depth * 16.0;
    return [
      pw.Padding(
        padding: pw.EdgeInsets.only(left: left, top: depth == 0 ? 8 : 3),
        child: pw.Text(
          '${depth == 0 ? '' : '• '}${n.text}',
          style: pw.TextStyle(
            fontSize: depth == 0 ? 13 : 11,
            fontWeight: (depth == 0 || n.bold) ? pw.FontWeight.bold : null,
          ),
        ),
      ),
      if (n.description.isNotEmpty)
        pw.Padding(
          padding: pw.EdgeInsets.only(left: left + 16, top: 1),
          child: pw.Text(
            n.description,
            style: const pw.TextStyle(fontSize: 9.5, color: PdfColors.grey800),
          ),
        ),
      for (final (prefix, items) in [
        ('Ver: ', n.linkedNodes),
        ('Mapa: ', n.linkedMaps),
        ('Concorrente: ', n.competitors),
      ])
        for (final item in items)
          pw.Padding(
            padding: pw.EdgeInsets.only(left: left + 16, top: 1),
            child: pw.Text(
              '$prefix$item',
              style: const pw.TextStyle(
                fontSize: 9.5,
                color: PdfColors.teal700,
              ),
            ),
          ),
      for (final b in n.bullets)
        pw.Padding(
          padding: pw.EdgeInsets.only(left: left + 16, top: 1),
          child: pw.Text(
            '– $b',
            style: pw.TextStyle(
              fontSize: 9.5,
              fontStyle: pw.FontStyle.italic,
              color: PdfColors.grey700,
            ),
          ),
        ),
      for (final p in n.pdfs)
        pw.Padding(
          padding: pw.EdgeInsets.only(left: left + 16, top: 1),
          child: pw.UrlLink(
            destination: p['url']!,
            child: pw.Text('PDF: ${p['name']}', style: linkStyle),
          ),
        ),
      for (final u in n.urls)
        pw.Padding(
          padding: pw.EdgeInsets.only(left: left + 16, top: 1),
          child: pw.UrlLink(
            destination: u['url']!,
            child: pw.Text('Link: ${u['name']}', style: linkStyle),
          ),
        ),
      for (final c in n.children) ...nodeWidgets(c, depth + 1),
    ];
  }

  final root = outline.root;
  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(36),
      build: (_) => [
        pw.Text(
          'Estrutura',
          style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
        ),
        pw.SizedBox(height: 8),
        if (root != null) ...[
          pw.Text(
            root.text,
            style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
          ),
          if (root.description.isNotEmpty)
            pw.Text(root.description, style: const pw.TextStyle(fontSize: 10)),
          for (final b in root.bullets)
            pw.Text('– $b', style: const pw.TextStyle(fontSize: 10)),
          for (final p in root.pdfs)
            pw.UrlLink(
              destination: p['url']!,
              child: pw.Text('PDF: ${p['name']}', style: linkStyle),
            ),
          for (final c in root.competitors)
            pw.Text('Concorrente: $c', style: const pw.TextStyle(fontSize: 10)),
          for (final u in root.urls)
            pw.UrlLink(
              destination: u['url']!,
              child: pw.Text('Link: ${u['name']}', style: linkStyle),
            ),
          for (final c in root.children) ...nodeWidgets(c, 0),
        ],
        if (outline.orphans.isNotEmpty) ...[
          pw.SizedBox(height: 16),
          pw.Text(
            'Ideias soltas',
            style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
          ),
          for (final o in outline.orphans) ...nodeWidgets(o, 0),
        ],
      ],
    ),
  );

  return doc.save();
}

String mindMapExportFileName(String title, String extension) {
  final slug = title
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9à-ÿ]+'), '_')
      .replaceAll(RegExp(r'^_+|_+$'), '');
  final stamp = DateTime.now().millisecondsSinceEpoch;
  return '${slug.isEmpty ? 'mapa_mental' : slug}_$stamp.$extension';
}

/// Salva/compartilha o arquivo exportado. Web: download; desktop: pasta
/// Downloads; Android/iOS: folha de compartilhamento (a pasta Downloads não é
/// acessível ao usuário nesses sistemas). Retorna uma descrição do destino.
Future<String?> saveMindMapExport({
  required Uint8List bytes,
  required String fileName,
  required String mimeType,
}) async {
  final isMobile =
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);
  if (isMobile) {
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(bytes, mimeType: mimeType, name: fileName)],
        fileNameOverrides: [fileName],
      ),
    );
    return null;
  }
  return FileSaver.saveFile(bytes: bytes, fileName: fileName);
}

Uint8List utf8Bytes(String text) => Uint8List.fromList(utf8.encode(text));
