import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import 'package:flow_os/features/imobgrowth/presentation/imob_shell.dart';

/// Salva um CSV (com BOM e ';', como o Excel em português espera).
Future<void> erpSaveCsv(BuildContext context, String name, List<List<String>> rows) async {
  String cell(String v) {
    // Texto começando com = + @ viraria fórmula no Excel.
    final safe = RegExp(r'^[=+@]').hasMatch(v) ? "'$v" : v;
    return '"${safe.replaceAll('"', '""')}"';
  }

  final csv = '\uFEFF${rows.map((r) => r.map(cell).join(';')).join('\r\n')}';
  try {
    await FilePicker.saveFile(fileName: '$name.csv', bytes: utf8.encode(csv));
  } catch (e) {
    if (context.mounted) imobSnack(context, 'Não foi possível salvar o arquivo.', error: true);
  }
}

/// PDF simples de uma tabela.
Future<void> erpShareTablePdf(String title, String agency, List<String> headers, List<List<String>> rows) async {
  final doc = pw.Document(title: title, author: agency);
  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      build: (_) => [
        pw.Text(agency, style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
        pw.Text(title),
        pw.SizedBox(height: 12),
        pw.TableHelper.fromTextArray(headers: headers, data: rows, headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
      ],
    ),
  );
  await Printing.sharePdf(bytes: await doc.save(), filename: '${title.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-')}.pdf');
}
