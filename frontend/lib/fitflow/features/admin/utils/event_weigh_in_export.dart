import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../core/services/pdf_generator_service.dart';
import '../../../core/utils/file_saver.dart';
import 'event_registration_options.dart';
import 'event_registration_utils.dart';

class EventWeighInExport {
  /// Ordem hierárquica das faixas para agrupar a fila de pesagem
  static const _beltOrder = {
    'branca': 1,
    'cinza': 2,
    'amarela': 3,
    'laranja': 4,
    'verde': 5,
    'azul': 6,
    'roxa': 7,
    'marrom': 8,
    'preta': 9,
  };

  /// Ordem das categorias de peso do jiu-jitsu
  static const _weightCatOrder = {
    'galo': 1,
    'pluma': 2,
    'pena': 3,
    'leve': 4,
    'médio': 5,
    'medio': 5,
    'meio-pesado': 6,
    'pesado': 7,
    'super-pesado': 8,
    'pesadíssimo': 9,
    'pesadissimo': 9,
    'absoluto': 10,
  };

  /// Ordena os atletas para a mesa de pesagem por:
  /// Modalidade -> Sexo -> Faixa -> Peso -> Nome
  static List<dynamic> sortForWeighIn(List<dynamic> registrations) {
    final list = List<dynamic>.from(registrations);
    list.sort((a, b) {
      final aStudent = a['student'] as Map<String, dynamic>?;
      final bStudent = b['student'] as Map<String, dynamic>?;

      // 1. Modalidade (GI antes de NO-GI)
      final aMod = (a['modality'] ?? '').toString().trim().toUpperCase();
      final bMod = (b['modality'] ?? '').toString().trim().toUpperCase();
      final modCmp = aMod.compareTo(bMod);
      if (modCmp != 0) return modCmp;

      // 2. Sexo (Masculino antes de Feminino)
      final aGen = (a['gender'] ?? aStudent?['gender'] ?? '').toString().trim().toLowerCase();
      final bGen = (b['gender'] ?? bStudent?['gender'] ?? '').toString().trim().toLowerCase();
      final aIsFem = aGen.contains('fem') ? 1 : 0;
      final bIsFem = bGen.contains('fem') ? 1 : 0;
      if (aIsFem != bIsFem) return aIsFem.compareTo(bIsFem);

      // 3. Faixa
      final aBelt = (a['belt'] ?? '').toString().trim().toLowerCase();
      final bBelt = (b['belt'] ?? '').toString().trim().toLowerCase();
      final aBeltScore = _beltOrder[aBelt] ?? 99;
      final bBeltScore = _beltOrder[bBelt] ?? 99;
      if (aBeltScore != bBeltScore) return aBeltScore.compareTo(bBeltScore);

      // 4. Categoria de peso
      final aCat = resolveJiuJitsuWeightCategory(
            weight: a['weight']?.toString(),
            gender: aGen,
            birthDateIso: aStudent?['birthDate']?.toString(),
          )?.toLowerCase() ??
          '';
      final bCat = resolveJiuJitsuWeightCategory(
            weight: b['weight']?.toString(),
            gender: bGen,
            birthDateIso: bStudent?['birthDate']?.toString(),
          )?.toLowerCase() ??
          '';
      final aCatScore = _weightCatOrder[aCat] ?? 99;
      final bCatScore = _weightCatOrder[bCat] ?? 99;
      if (aCatScore != bCatScore) return aCatScore.compareTo(bCatScore);

      // 5. Nome do atleta
      final aName = (aStudent?['name'] ?? a['name'] ?? '').toString().trim().toLowerCase();
      final bName = (bStudent?['name'] ?? b['name'] ?? '').toString().trim().toLowerCase();
      return aName.compareTo(bName);
    });
    return list;
  }

  /// Gera e salva a Planilha CSV de Pré-Checagem e Pesagem
  static Future<String?> saveSpreadsheet({
    required List<dynamic> registrations,
    required String eventTitle,
    String? scopeLabel,
    bool includeCancelled = false,
  }) async {
    final validRegistrations = includeCancelled
        ? registrations
        : registrations.where((r) => !isRegistrationCancelled(r)).toList();

    if (validRegistrations.isEmpty) {
      throw Exception('Não há inscritos válidos para gerar a planilha de pesagem.');
    }

    final sorted = sortForWeighIn(validRegistrations);
    final bytes = buildCsvBytes(
      registrations: sorted,
      eventTitle: eventTitle,
    );
    final fileName = buildFileName(eventTitle, scopeLabel: scopeLabel, extension: 'csv');

    return FileSaver.saveFile(bytes: bytes, fileName: fileName);
  }

  /// Constrói os bytes do CSV de pesagem
  static Uint8List buildCsvBytes({
    required List<dynamic> registrations,
    required String eventTitle,
  }) {
    const bom = [0xEF, 0xBB, 0xBF];
    final buffer = StringBuffer();

    String csvCell(String? value) {
      final normalized = (value ?? '').replaceAll('\r\n', ' ').replaceAll('\n', ' ').trim();
      if (normalized.contains(';') || normalized.contains('"')) {
        return '"${normalized.replaceAll('"', '""')}"';
      }
      return normalized;
    }

    buffer.writeln([
      'Ordem',
      'Atleta',
      'Academia / Equipe',
      'Sexo',
      'Faixa',
      'Modalidade',
      'Idade / Nasc.',
      'Categoria de Peso',
      'Peso Inscrito (kg)',
      'Peso Balança (kg)',
      'Status Pesagem (OK / Acima / WO)',
      'Pagamento',
      'WhatsApp',
      'Visto Fiscal',
    ].map(csvCell).join(';'));

    var order = 1;
    for (final reg in registrations) {
      final student = reg['student'] as Map<String, dynamic>?;
      final isPaid = reg['isPaid'] == true;
      final gender = (reg['gender'] ?? student?['gender'] ?? '').toString().trim();
      final birthDate = student?['birthDate']?.toString();
      final weightRaw = reg['weight']?.toString();

      final category = resolveJiuJitsuWeightCategory(
            weight: weightRaw,
            gender: gender,
            birthDateIso: birthDate,
          ) ??
          '';

      buffer.writeln([
        (order++).toString().padLeft(2, '0'),
        student?['name'] ?? reg['name'] ?? '',
        reg['academy'] ?? '',
        gender.isNotEmpty ? (gender.toLowerCase().contains('fem') ? 'Feminino' : 'Masculino') : '',
        reg['belt'] ?? '',
        reg['modality'] ?? 'GI',
        formatRegistrationBirthDate(birthDate),
        category,
        weightRaw ?? '',
        '', // Espaço para anotação do fiscal
        '', // Status balança
        isPaid ? 'Pago' : 'Pendente',
        student?['whatsapp'] ?? '',
        '', // Visto fiscal
      ].map((v) => csvCell(v.toString())).join(';'));
    }

    return Uint8List.fromList([...bom, ...utf8.encode(buffer.toString())]);
  }

  /// Gera o arquivo PDF de Pré-Checagem e Pesagem pronto para prancheta e impressão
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
      throw Exception('Não há inscritos válidos para gerar a ficha de pesagem.');
    }

    final sorted = sortForWeighIn(validRegistrations);

    pw.Font? fontRegular;
    pw.Font? fontBold;
    var useUnicode = false;
    try {
      final regularData = await rootBundle.load('assets/fonts/Outfit-Regular.ttf');
      final boldData = await rootBundle.load('assets/fonts/Outfit-Bold.ttf');
      fontRegular = pw.Font.ttf(regularData);
      fontBold = pw.Font.ttf(boldData);
      useUnicode = true;
    } catch (_) {}

    String text(String? value) {
      final raw = value ?? '';
      return useUnicode ? raw : PdfGeneratorService.toPdfSafeText(raw);
    }

    final doc = pw.Document(
      theme: fontRegular != null && fontBold != null
          ? pw.ThemeData.withFont(base: fontRegular, bold: fontBold)
          : null,
    );

    final goldColor = PdfColor.fromHex('#D97706');
    final darkHeader = PdfColor.fromHex('#111827');
    final zebraLight = PdfColor.fromHex('#F9FAFB');
    final borderColor = PdfColor.fromHex('#E5E7EB');

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.symmetric(horizontal: 24, vertical: 20),
        header: (context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        text(eventTitle.toUpperCase()),
                        style: pw.TextStyle(
                          fontSize: 16,
                          fontWeight: pw.FontWeight.bold,
                          color: goldColor,
                          letterSpacing: 0.5,
                        ),
                      ),
                      pw.SizedBox(height: 2),
                      pw.Text(
                        text('FICHA OFICIAL DE PRÉ-CHECAGEM E PESAGEM DE ATLETAS'),
                        style: pw.TextStyle(
                          fontSize: 11,
                          fontWeight: pw.FontWeight.bold,
                          color: darkHeader,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ],
                  ),
                  pw.Row(
                    children: [
                      pw.Container(
                        padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: pw.BoxDecoration(
                          border: pw.Border.all(color: borderColor, width: 0.8),
                          borderRadius: pw.BorderRadius.circular(6),
                          color: zebraLight,
                        ),
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            pw.Text(
                              text('Fiscal da Balança: _______________________________'),
                              style: const pw.TextStyle(fontSize: 8.5),
                            ),
                            pw.SizedBox(height: 3),
                            pw.Row(
                              children: [
                                pw.Text(
                                  text('Data / Turno: ___________________'),
                                  style: const pw.TextStyle(fontSize: 8.5),
                                ),
                                pw.SizedBox(width: 14),
                                pw.Text(
                                  text('Total de Atletas: ${sorted.length}'),
                                  style: pw.TextStyle(
                                    fontSize: 8.5,
                                    fontWeight: pw.FontWeight.bold,
                                    color: goldColor,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              pw.SizedBox(height: 6),
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: pw.BoxDecoration(
                  color: PdfColor.fromHex('#FEF3C7'),
                  borderRadius: pw.BorderRadius.circular(4),
                  border: pw.Border.all(color: PdfColor.fromHex('#F59E0B'), width: 0.5),
                ),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      text('AVISO DE BALANÇA: Pesagem oficial com uniforme de combate (kimono no GI / bermuda e rashguard no NO-GI). Tolerância zero de peso.'),
                      style: pw.TextStyle(
                        fontSize: 7.5,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColor.fromHex('#92400E'),
                      ),
                    ),
                    pw.Text(
                      text('Atletas não pagos devem quitar na mesa antes da pesagem.'),
                      style: pw.TextStyle(fontSize: 7.5, color: PdfColor.fromHex('#92400E')),
                    ),
                  ],
                ),
              ),
              pw.SizedBox(height: 8),
            ],
          );
        },
        footer: (context) {
          return pw.Container(
            padding: const pw.EdgeInsets.only(top: 6),
            decoration: pw.BoxDecoration(
              border: pw.Border(top: pw.BorderSide(color: borderColor, width: 0.8)),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  text('Documento Oficial de Pré-Checagem e Balança — Sistema FlowOS FitFlow'),
                  style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey700),
                ),
                pw.Text(
                  text('Página ${context.pageNumber} de ${context.pagesCount}'),
                  style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey700),
                ),
              ],
            ),
          );
        },
        build: (context) {
          final rows = <pw.TableRow>[
            // Cabeçalho da Tabela
            pw.TableRow(
              decoration: pw.BoxDecoration(color: darkHeader),
              children: [
                _th('#', align: pw.TextAlign.center, width: 22, textFn: text),
                _th('ATLETA / ACADEMIA', align: pw.TextAlign.left, textFn: text),
                _th('SEXO', align: pw.TextAlign.center, width: 44, textFn: text),
                _th('FAIXA', align: pw.TextAlign.center, width: 50, textFn: text),
                _th('MODALIDADE', align: pw.TextAlign.center, width: 55, textFn: text),
                _th('CATEGORIA', align: pw.TextAlign.center, width: 65, textFn: text),
                _th('PESO INSC.', align: pw.TextAlign.center, width: 52, textFn: text),
                _th('PESO BALANÇA', align: pw.TextAlign.center, width: 70, textFn: text),
                _th('STATUS PESAGEM', align: pw.TextAlign.center, width: 105, textFn: text),
                _th('PAGAMENTO', align: pw.TextAlign.center, width: 55, textFn: text),
                _th('VISTO / ASSINATURA', align: pw.TextAlign.center, width: 90, textFn: text),
              ],
            ),
          ];

          for (var i = 0; i < sorted.length; i++) {
            final reg = sorted[i];
            final student = reg['student'] as Map<String, dynamic>?;
            final isPaid = reg['isPaid'] == true;
            final genderRaw = (reg['gender'] ?? student?['gender'] ?? '').toString().trim();
            final genderLabel = genderRaw.isNotEmpty
                ? (genderRaw.toLowerCase().contains('fem') ? 'Fem' : 'Masc')
                : 'Masc';
            final birthDate = student?['birthDate']?.toString();
            final weightRaw = reg['weight']?.toString() ?? '';
            final category = resolveJiuJitsuWeightCategory(
                  weight: weightRaw,
                  gender: genderRaw,
                  birthDateIso: birthDate,
                ) ??
                '—';

            final isEven = i % 2 == 0;
            final rowColor = isEven ? PdfColors.white : zebraLight;

            rows.add(
              pw.TableRow(
                decoration: pw.BoxDecoration(
                  color: rowColor,
                  border: pw.Border(bottom: pw.BorderSide(color: borderColor, width: 0.5)),
                ),
                children: [
                  // #
                  pw.Container(
                    alignment: pw.Alignment.center,
                    padding: const pw.EdgeInsets.symmetric(vertical: 4),
                    child: pw.Text(
                      (i + 1).toString().padLeft(2, '0'),
                      style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: PdfColors.grey800),
                    ),
                  ),

                  // Atleta + Academia
                  pw.Padding(
                    padding: const pw.EdgeInsets.symmetric(vertical: 3.5, horizontal: 4),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          text(student?['name'] ?? reg['name'] ?? 'Atleta'),
                          maxLines: 1,
                          overflow: pw.TextOverflow.clip,
                          style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold, color: PdfColors.black),
                        ),
                        if (reg['academy'] != null && reg['academy'].toString().trim().isNotEmpty) ...[
                          pw.SizedBox(height: 1),
                          pw.Text(
                            text(reg['academy'].toString()),
                            maxLines: 1,
                            overflow: pw.TextOverflow.clip,
                            style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey700),
                          ),
                        ],
                      ],
                    ),
                  ),

                  // Sexo
                  pw.Container(
                    alignment: pw.Alignment.center,
                    padding: const pw.EdgeInsets.symmetric(vertical: 4),
                    child: pw.Text(
                      text(genderLabel),
                      style: const pw.TextStyle(fontSize: 8),
                    ),
                  ),

                  // Faixa
                  pw.Container(
                    alignment: pw.Alignment.center,
                    padding: const pw.EdgeInsets.symmetric(vertical: 4),
                    child: pw.Text(
                      text(reg['belt']?.toString() ?? 'Branca'),
                      style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold),
                    ),
                  ),

                  // Modalidade
                  pw.Container(
                    alignment: pw.Alignment.center,
                    padding: const pw.EdgeInsets.symmetric(vertical: 4),
                    child: pw.Text(
                      text(reg['modality']?.toString() ?? 'GI'),
                      style: const pw.TextStyle(fontSize: 7.5),
                    ),
                  ),

                  // Categoria
                  pw.Container(
                    alignment: pw.Alignment.center,
                    padding: const pw.EdgeInsets.symmetric(vertical: 4),
                    child: pw.Text(
                      text(category),
                      style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: PdfColor.fromHex('#1E3A8A')),
                    ),
                  ),

                  // Peso Inscrito
                  pw.Container(
                    alignment: pw.Alignment.center,
                    padding: const pw.EdgeInsets.symmetric(vertical: 4),
                    child: pw.Text(
                      text(weightRaw.isNotEmpty ? '$weightRaw kg' : '—'),
                      style: const pw.TextStyle(fontSize: 8),
                    ),
                  ),

                  // Campo Caixa Peso Balança (para caneta)
                  pw.Container(
                    alignment: pw.Alignment.center,
                    padding: const pw.EdgeInsets.symmetric(vertical: 3, horizontal: 4),
                    child: pw.Container(
                      height: 16,
                      decoration: pw.BoxDecoration(
                        border: pw.Border.all(color: PdfColors.grey600, width: 0.8),
                        borderRadius: pw.BorderRadius.circular(3),
                        color: PdfColors.white,
                      ),
                      alignment: pw.Alignment.centerRight,
                      padding: const pw.EdgeInsets.only(right: 4),
                      child: pw.Text('kg', style: const pw.TextStyle(fontSize: 6.5, color: PdfColors.grey500)),
                    ),
                  ),

                  // Status Pesagem (Caixinhas para marcar)
                  pw.Container(
                    alignment: pw.Alignment.center,
                    padding: const pw.EdgeInsets.symmetric(vertical: 4),
                    child: pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.center,
                      children: [
                        pw.Text('[ ] OK', style: pw.TextStyle(fontSize: 7.5, fontWeight: pw.FontWeight.bold, color: PdfColors.green800)),
                        pw.SizedBox(width: 5),
                        pw.Text('[ ] +PESO', style: pw.TextStyle(fontSize: 7, color: PdfColors.red800)),
                        pw.SizedBox(width: 5),
                        pw.Text('[ ] WO', style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey700)),
                      ],
                    ),
                  ),

                  // Pagamento
                  pw.Container(
                    alignment: pw.Alignment.center,
                    padding: const pw.EdgeInsets.symmetric(vertical: 4),
                    child: pw.Container(
                      padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 1.5),
                      decoration: pw.BoxDecoration(
                        color: isPaid ? PdfColor.fromHex('#DCFCE7') : PdfColor.fromHex('#FEF3C7'),
                        borderRadius: pw.BorderRadius.circular(3),
                        border: pw.Border.all(
                          color: isPaid ? PdfColor.fromHex('#16A34A') : PdfColor.fromHex('#D97706'),
                          width: 0.5,
                        ),
                      ),
                      child: pw.Text(
                        text(isPaid ? 'PAGO' : 'PENDENTE'),
                        style: pw.TextStyle(
                          fontSize: 6.5,
                          fontWeight: pw.FontWeight.bold,
                          color: isPaid ? PdfColor.fromHex('#15803D') : PdfColor.fromHex('#B45309'),
                        ),
                      ),
                    ),
                  ),

                  // Visto / Assinatura
                  pw.Container(
                    alignment: pw.Alignment.center,
                    padding: const pw.EdgeInsets.symmetric(vertical: 4, horizontal: 4),
                    child: pw.Container(
                      height: 14,
                      decoration: const pw.BoxDecoration(
                        border: pw.Border(bottom: pw.BorderSide(color: PdfColors.grey500, width: 0.8)),
                      ),
                    ),
                  ),
                ],
              ),
            );
          }

          return [
            pw.Table(
              columnWidths: const {
                0: pw.FixedColumnWidth(22),
                1: pw.FlexColumnWidth(2.6),
                2: pw.FixedColumnWidth(44),
                3: pw.FixedColumnWidth(50),
                4: pw.FixedColumnWidth(55),
                5: pw.FixedColumnWidth(65),
                6: pw.FixedColumnWidth(52),
                7: pw.FixedColumnWidth(70),
                8: pw.FixedColumnWidth(105),
                9: pw.FixedColumnWidth(55),
                10: pw.FixedColumnWidth(90),
              },
              children: rows,
            ),
          ];
        },
      ),
    );

    return doc.save();
  }

  static pw.Widget _th(
    String label, {
    required pw.TextAlign align,
    double? width,
    required String Function(String?) textFn,
  }) {
    return pw.Container(
      width: width,
      padding: const pw.EdgeInsets.symmetric(vertical: 5, horizontal: 3),
      alignment: align == pw.TextAlign.center
          ? pw.Alignment.center
          : (align == pw.TextAlign.right ? pw.Alignment.centerRight : pw.Alignment.centerLeft),
      child: pw.Text(
        textFn(label),
        textAlign: align,
        style: pw.TextStyle(
          fontSize: 7.5,
          fontWeight: pw.FontWeight.bold,
          color: PdfColors.white,
          letterSpacing: 0.3,
        ),
      ),
    );
  }

  static String buildFileName(String eventTitle, {String? scopeLabel, String extension = 'pdf'}) {
    final now = DateTime.now();
    final stamp =
        '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}_${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}';
    final sanitizedTitle = eventTitle
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'_+'), '_')
        .replaceAll(RegExp(r'^_|_$'), '');
    final scope = scopeLabel != null && scopeLabel.trim().isNotEmpty ? '_$scopeLabel' : '';
    return 'pesagem_$sanitizedTitle${scope}_$stamp.$extension';
  }
}
