import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

/// Converte o Markdown do Playbook ImobGrowth (títulos `#`, listas `-` com recuo,
/// tabelas `|`, `**negrito**` e `_itálico_`) em PDF. Fundo branco, pensado para imprimir/arquivar.
Future<Uint8List> buildImobPlaybookPdf(String markdown, {String title = 'Playbook ImobGrowth'}) async {
  pw.Font regular, bold, italic;
  var unicode = true;
  try {
    regular = await PdfGoogleFonts.interRegular();
    bold = await PdfGoogleFonts.interBold();
    italic = await PdfGoogleFonts.interRegular();
  } catch (_) {
    unicode = false;
    regular = pw.Font.helvetica();
    bold = pw.Font.helveticaBold();
    italic = pw.Font.helveticaOblique();
  }

  String clean(String t) => unicode
      ? t
      : t
          .replaceAll('—', '-')
          .replaceAll('–', '-')
          .replaceAll('•', '-')
          .replaceAll('…', '...')
          .replaceAll(RegExp(r'[“”]'), '"')
          .replaceAll(RegExp(r'[‘’]'), "'")
          .replaceAll(RegExp(r'[^\u0000-ÿ]'), '');

  const ink = PdfColor.fromInt(0xFF111827);
  const muted = PdfColor.fromInt(0xFF6B7280);
  const accent = PdfColor.fromInt(0xFF0284C7);

  List<pw.InlineSpan> inline(String text, double size, {PdfColor color = ink}) {
    final spans = <pw.InlineSpan>[];
    final re = RegExp(r'\*\*(.+?)\*\*');
    var last = 0;
    for (final m in re.allMatches(text)) {
      if (m.start > last) spans.add(pw.TextSpan(text: clean(text.substring(last, m.start))));
      spans.add(pw.TextSpan(text: clean(m.group(1)!), style: pw.TextStyle(font: bold)));
      last = m.end;
    }
    if (last < text.length) spans.add(pw.TextSpan(text: clean(text.substring(last))));
    return spans;
  }

  final widgets = <pw.Widget>[];
  final table = <List<String>>[];
  void flushTable() {
    if (table.isEmpty) return;
    widgets.add(pw.TableHelper.fromTextArray(
      headers: table.first,
      data: table.skip(1).toList(),
      headerStyle: pw.TextStyle(font: bold, fontSize: 9, color: ink),
      cellStyle: pw.TextStyle(font: regular, fontSize: 9, color: ink),
      cellAlignment: pw.Alignment.topLeft,
      border: pw.TableBorder.all(color: muted, width: 0.5),
    ));
    table.clear();
  }

  for (final raw in markdown.split('\n')) {
    final line = raw.trimRight();
    if (line.startsWith('|')) {
      // A linha |---|---| só separa o cabeçalho.
      if (!RegExp(r'^[|\-: ]+$').hasMatch(line)) {
        final cells = line.split('|');
        table.add([for (final c in cells.sublist(1, cells.length - 1)) clean(c.trim())]);
      }
      continue;
    }
    flushTable();
    if (line.trim().isEmpty) {
      widgets.add(pw.SizedBox(height: 4));
    } else if (line.startsWith('# ')) {
      widgets.add(pw.Text(clean(line.substring(2)),
          style: pw.TextStyle(font: bold, fontSize: 24, color: ink)));
      widgets.add(pw.Divider(color: accent, thickness: 1.5));
    } else if (line.startsWith('## ')) {
      widgets.add(pw.NewPage());
      widgets.add(pw.Text(clean(line.substring(3)),
          style: pw.TextStyle(font: bold, fontSize: 18, color: accent)));
      widgets.add(pw.SizedBox(height: 6));
    } else if (line.startsWith('### ')) {
      widgets.add(pw.SizedBox(height: 8));
      widgets.add(pw.Text(clean(line.substring(4)),
          style: pw.TextStyle(font: bold, fontSize: 13, color: ink)));
      widgets.add(pw.SizedBox(height: 2));
    } else if (line.startsWith('#### ')) {
      widgets.add(pw.SizedBox(height: 5));
      widgets.add(pw.Text(clean(line.substring(5)),
          style: pw.TextStyle(font: bold, fontSize: 11, color: ink)));
    } else if (line.trimLeft().startsWith('- ')) {
      final indent = (line.length - line.trimLeft().length) ~/ 2;
      widgets.add(pw.Padding(
        padding: pw.EdgeInsets.only(left: 10.0 + indent * 14, top: 1.5),
        child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.Container(
            width: 3,
            height: 3,
            margin: const pw.EdgeInsets.only(top: 5, right: 6),
            decoration: const pw.BoxDecoration(color: muted, shape: pw.BoxShape.circle),
          ),
          pw.Expanded(
            child: pw.RichText(
              text: pw.TextSpan(
                style: pw.TextStyle(font: regular, fontSize: 10, color: ink, lineSpacing: 2),
                children: inline(line.trimLeft().substring(2), 10),
              ),
            ),
          ),
        ]),
      ));
    } else {
      final t = line.trim();
      final isItalic = t.length > 2 && t.startsWith('_') && t.endsWith('_');
      widgets.add(pw.Text(clean(isItalic ? t.substring(1, t.length - 1) : t),
          style: pw.TextStyle(font: isItalic ? italic : regular, fontSize: 10, color: isItalic ? muted : ink)));
    }
  }

  flushTable();

  final doc = pw.Document(title: title, author: 'FlowOS');
  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.fromLTRB(40, 40, 40, 44),
    footer: (ctx) => pw.Align(
      alignment: pw.Alignment.centerRight,
      child: pw.Text('${ctx.pageNumber}/${ctx.pagesCount}',
          style: pw.TextStyle(font: regular, fontSize: 8, color: muted)),
    ),
    build: (_) => widgets,
  ));
  return doc.save();
}
