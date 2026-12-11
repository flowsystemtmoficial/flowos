import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../core/services/pdf_generator_service.dart';
import '../../../core/utils/file_saver.dart';
import 'event_registration_options.dart';
import 'event_registration_utils.dart';

class EventRegistrationsExport {
  static Future<String?> saveSpreadsheet({
    required List<dynamic> registrations,
    required String eventTitle,
    String? eventType,
    String? scopeLabel,
    bool includeCancelled = false,
  }) async {
    final validRegistrations = includeCancelled
        ? registrations
        : registrations.where((r) => !isRegistrationCancelled(r)).toList();

    if (validRegistrations.isEmpty) {
      throw Exception('Não há inscritos válidos para exportar.');
    }

    final bytes = buildEventRegistrationsCsvBytes(
      registrations: validRegistrations,
      eventType: eventType,
      includeCancelled: includeCancelled,
    );
    final fileName = buildEventRegistrationsFileName(eventTitle, scopeLabel: scopeLabel);

    return FileSaver.saveFile(bytes: bytes, fileName: fileName);
  }

  static Future<Uint8List> buildPdfBytes({
    required List<dynamic> registrations,
    required String eventTitle,
    String? scopeLabel,
    bool includeCancelled = false,
  }) async {
    final validRegistrations = includeCancelled
        ? registrations
        : registrations.where((r) => !isRegistrationCancelled(r)).toList();

    if (validRegistrations.isEmpty) {
      throw Exception('Não há inscritos válidos para exportar.');
    }

    pw.Font? fontRegular;
    pw.Font? fontBold;
    var useUnicode = false;
    try {
      final regularData = await rootBundle.load('assets/fonts/Outfit-Regular.ttf');
      final boldData = await rootBundle.load('assets/fonts/Outfit-Bold.ttf');
      fontRegular = pw.Font.ttf(regularData);
      fontBold = pw.Font.ttf(boldData);
      useUnicode = true;
    } catch (_) {
      // Sem as fontes Outfit disponíveis: cai para Helvetica sem acentos.
    }

    String text(String? value) {
      final raw = value ?? '';
      return useUnicode ? raw : PdfGeneratorService.toPdfSafeText(raw);
    }

    final doc = pw.Document(
      theme: fontRegular != null && fontBold != null
          ? pw.ThemeData.withFont(base: fontRegular, bold: fontBold)
          : null,
    );

    final headers = [
      'Nome', 'E-mail', 'WhatsApp', 'Nascimento', 'Academia', 'Faixa',
      'Peso', 'Sexo', 'Categoria', 'Modalidade', 'Lote', 'Status', 'Pagamento', 'Obs',
    ].map(text).toList();

    final rows = validRegistrations.map((raw) {
      final reg = raw as Map;
      final student = (reg['student'] as Map?) ?? {};
      final priceLot = reg['priceLot'] as Map?;
      final isPaid = reg['isPaid'] == true;
      final category = resolveJiuJitsuWeightCategory(
        weight: reg['weight']?.toString(),
        gender: reg['gender']?.toString(),
        birthDateIso: student['birthDate']?.toString(),
      );
      return [
        text(student['name']?.toString()),
        text(student['email']?.toString()),
        text(student['whatsapp']?.toString()),
        text(formatRegistrationBirthDate(student['birthDate']?.toString())),
        text(reg['academy']?.toString()),
        text(reg['belt']?.toString()),
        text(reg['weight']?.toString()),
        text(reg['gender']?.toString()),
        text(category),
        text(reg['modality']?.toString()),
        text(priceLot?['name']?.toString()),
        text(formatRegistrationStatusLabel(reg['status']?.toString())),
        text(isPaid ? 'Pago' : 'Pendente'),
        text(reg['notes']?.toString()),
      ];
    }).toList();

    final subtitle = scopeLabel != null && scopeLabel.trim().isNotEmpty
        ? 'Inscritos - ${scopeLabel.trim()} (${validRegistrations.length})'
        : 'Inscritos (${validRegistrations.length})';

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(24),
        header: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              text(eventTitle),
              style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
            ),
            pw.Text(
              text(subtitle),
              style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
            ),
            pw.SizedBox(height: 8),
          ],
        ),
        build: (context) => [
          pw.TableHelper.fromTextArray(
            headers: headers,
            data: rows,
            headerStyle: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: PdfColors.white),
            headerDecoration: const pw.BoxDecoration(color: PdfColors.blueGrey800),
            cellStyle: const pw.TextStyle(fontSize: 7.5),
            cellPadding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3),
            border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.4),
            cellAlignment: pw.Alignment.centerLeft,
          ),
        ],
      ),
    );

    return doc.save();
  }

  static String successMessage({
    required int count,
    String? savedPath,
    bool filtered = false,
  }) {
    final label = filtered
        ? '$count inscrito${count == 1 ? '' : 's'} filtrado${count == 1 ? '' : 's'}'
        : '$count inscrito${count == 1 ? '' : 's'}';
    if (kIsWeb) {
      return 'Planilha com $label baixada no navegador.';
    }
    if (savedPath != null && savedPath.isNotEmpty) {
      return 'Planilha salva em: $savedPath';
    }
    return 'Planilha com $label exportada.';
  }
}
