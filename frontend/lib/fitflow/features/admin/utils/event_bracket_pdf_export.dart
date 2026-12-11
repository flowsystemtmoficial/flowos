import 'dart:typed_data';
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../core/services/pdf_generator_service.dart';

class EventBracketPdfExport {
  static Future<Uint8List> buildBracketsPdf({
    required List<dynamic> divisions,
    required Map<String, Map<String, dynamic>?> bracketsData,
    required String eventTitle,
    String? categoryFilter,
  }) async {
    if (divisions.isEmpty) {
      throw Exception('Nenhuma chave disponível para exportar.');
    }

    // Coleta todas as URLs de foto únicas para download prévio em lote
    final urlsToFetch = <String>{};
    for (final division in divisions) {
      final athletes = (division['athletes'] as List<dynamic>? ?? []);
      for (final a in athletes) {
        if (a is Map) {
          final u = a['photoUrl']?.toString().trim();
          if (u != null && u.isNotEmpty && (u.startsWith('http://') || u.startsWith('https://'))) {
            urlsToFetch.add(u);
          }
        }
      }
      final key = division['divisionKey'] as String? ?? '';
      final data = bracketsData[key];
      final bracket = data?['bracket'] as Map<String, dynamic>? ?? {};
      final rounds = bracket['rounds'] as List<dynamic>? ?? [];
      for (final r in rounds) {
        final matches = (r as Map)['matches'] as List<dynamic>? ?? [];
        for (final m in matches) {
          if (m is Map) {
            final cA = m['competitorA'] as Map?;
            final cB = m['competitorB'] as Map?;
            final uA = cA?['photoUrl']?.toString().trim();
            final uB = cB?['photoUrl']?.toString().trim();
            if (uA != null && uA.isNotEmpty && (uA.startsWith('http://') || uA.startsWith('https://'))) {
              urlsToFetch.add(uA);
            }
            if (uB != null && uB.isNotEmpty && (uB.startsWith('http://') || uB.startsWith('https://'))) {
              urlsToFetch.add(uB);
            }
          }
        }
      }
    }

    final photoBytesMap = <String, Uint8List>{};
    if (urlsToFetch.isNotEmpty) {
      await Future.wait(urlsToFetch.map((url) async {
        try {
          final res = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 4));
          if (res.statusCode == 200 && res.bodyBytes.isNotEmpty) {
            photoBytesMap[url] = res.bodyBytes;
          }
        } catch (_) {
          // Fallback silencioso para avatar textual com iniciais
        }
      }));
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
      // Fallback para Helvetica com toPdfSafeText
    }

    String t(String? value) {
      final raw = value ?? '';
      if (useUnicode) return raw;
      final safe = PdfGeneratorService.toPdfSafeText(raw)
          .replaceAll('—', '-')
          .replaceAll('–', '-')
          .replaceAll('•', '|')
          .replaceAll('🏆', '');
      return safe;
    }

    final doc = pw.Document(
      theme: fontRegular != null && fontBold != null
          ? pw.ThemeData.withFont(base: fontRegular, bold: fontBold)
          : null,
    );

    final cleanTitle = eventTitle.trim().isNotEmpty ? eventTitle.trim() : 'CAMPEONATO DE JIU-JITSU';
    final categoryHeader = (categoryFilter == null || categoryFilter == 'Todas')
        ? 'CHAVEAMENTO GERAL'
        : 'CHAVEAMENTO — ${categoryFilter.toUpperCase()}';

    final totalPages = divisions.length;

    for (var pageIdx = 0; pageIdx < divisions.length; pageIdx++) {
      final division = divisions[pageIdx];
      final key = division['divisionKey'] as String? ?? '';
      final athletes = (division['athletes'] as List<dynamic>? ?? [])
          .map((a) => a as Map<String, dynamic>)
          .toList();

      // Mapeia fotos por ID de atleta para caso os competidores da chave não tragam photoUrl diretamente
      final athletePhotosById = <String, String>{};
      for (final a in athletes) {
        final aid = a['registrationId']?.toString() ?? a['id']?.toString() ?? '';
        final purl = a['photoUrl']?.toString();
        if (aid.isNotEmpty && purl != null && purl.isNotEmpty) {
          athletePhotosById[aid] = purl;
        }
      }

      final data = bracketsData[key];
      final bracket = data?['bracket'] as Map<String, dynamic>? ?? {};
      final rounds = bracket['rounds'] as List<dynamic>? ?? [];

      doc.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4.landscape,
          margin: const pw.EdgeInsets.all(16),
          build: (pw.Context context) {
            return pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: [
                // 1. Cabeçalho Principal do Evento (Sem menção ao FitFlow)
                _buildHeader(
                  t: t,
                  eventTitle: cleanTitle,
                  categoryHeader: categoryHeader,
                  pageNumber: pageIdx + 1,
                  totalPages: totalPages,
                ),
                pw.SizedBox(height: 8),

                // 2. Banner com os Metadados da Divisão
                _buildDivisionMetaBanner(
                  t: t,
                  division: division,
                  athletesCount: athletes.length,
                ),
                pw.SizedBox(height: 10),

                // 3. Conteúdo Dividido: Roster + Pódio (Esquerda) vs Bracket (Direita)
                pw.Expanded(
                  child: pw.Row(
                    crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                    children: [
                      // Coluna Esquerda: Lista de Atletas e Pódio
                      pw.Container(
                        width: 220,
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                          children: [
                            pw.Expanded(
                              flex: 6,
                              child: _buildAthletesRosterCard(
                                t: t,
                                athletes: athletes,
                                photoBytesMap: photoBytesMap,
                              ),
                            ),
                            pw.SizedBox(height: 8),
                            pw.Expanded(
                              flex: 4,
                              child: _buildPodiumBox(t: t, rounds: rounds),
                            ),
                          ],
                        ),
                      ),
                      pw.SizedBox(width: 12),

                      // Coluna Direita: Chaveamento / Árvore de Confrontos
                      pw.Expanded(
                        child: _buildBracketTreeArea(
                          t: t,
                          rounds: rounds,
                          athletes: athletes,
                          photoBytesMap: photoBytesMap,
                          athletePhotosById: athletePhotosById,
                        ),
                      ),
                    ],
                  ),
                ),

                // 4. Rodapé da Folha (Neutro e Oficial)
                pw.SizedBox(height: 6),
                _buildFooter(
                  t: t,
                  divisionKey: key,
                  pageNumber: pageIdx + 1,
                  totalPages: totalPages,
                ),
              ],
            );
          },
        ),
      );
    }

    return doc.save();
  }

  static String cleanDivisionLabel(dynamic division) {
    final key = (division['divisionKey'] as String? ?? '').trim();
    final parts = key.split('|');
    if (parts.length >= 5) {
      final mod = parts[0].trim().toUpperCase();
      final gen = parts[1].trim().toUpperCase();
      final belt = parts[2].trim().toUpperCase();
      final weight = parts[3].trim().toUpperCase();
      final age = parts[4].trim().toUpperCase();

      final tokens = <String>[];
      tokens.add(mod);
      tokens.add(gen);
      tokens.add('FAIXA $belt');
      if (weight != mod && weight != 'SEM PESO') {
        tokens.add(weight);
      } else if (mod == 'ABSOLUTO') {
        tokens.add('PESO LIVRE');
      }
      if (age != mod && age != weight) {
        tokens.add(age);
      }
      return tokens.join(' • ');
    }

    final rawLabel = division['divisionLabel'] as String? ?? key;
    final words = rawLabel.split(RegExp(r'\s*·\s*|\s*•\s*|\s*-\s*'));
    final uniqueWords = <String>[];
    for (final w in words) {
      final trimmed = w.trim().toUpperCase();
      if (trimmed.isNotEmpty && (uniqueWords.isEmpty || uniqueWords.last != trimmed)) {
        uniqueWords.add(trimmed);
      }
    }
    return uniqueWords.join(' • ');
  }

  static pw.Widget _buildHeader({
    required String Function(String?) t,
    required String eventTitle,
    required String categoryHeader,
    required int pageNumber,
    required int totalPages,
  }) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: pw.BoxDecoration(
        color: PdfColor.fromHex('#0F172A'),
        borderRadius: pw.BorderRadius.circular(8),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Row(
            children: [
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: pw.BoxDecoration(
                  color: PdfColor.fromHex('#F59E0B'),
                  borderRadius: pw.BorderRadius.circular(4),
                ),
                child: pw.Text(
                  t('CHAVE OFICIAL'),
                  style: pw.TextStyle(
                    fontSize: 8.5,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.white,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              pw.SizedBox(width: 8),
              pw.Text(
                t(eventTitle.toUpperCase()),
                style: pw.TextStyle(
                  fontSize: 13,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.white,
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),
          pw.Row(
            children: [
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: pw.BoxDecoration(
                  color: PdfColor.fromHex('#1E293B'),
                  borderRadius: pw.BorderRadius.circular(4),
                  border: pw.Border.all(color: PdfColor.fromHex('#334155'), width: 0.5),
                ),
                child: pw.Text(
                  t(categoryHeader),
                  style: pw.TextStyle(
                    fontSize: 9,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColor.fromHex('#F59E0B'),
                  ),
                ),
              ),
              pw.SizedBox(width: 10),
              pw.Text(
                t('Chave $pageNumber de $totalPages'),
                style: const pw.TextStyle(fontSize: 8.5, color: PdfColors.grey400),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildDivisionMetaBanner({
    required String Function(String?) t,
    required dynamic division,
    required int athletesCount,
  }) {
    final key = division['divisionKey'] as String? ?? '';
    final parts = key.split('|');
    final mod = parts.isNotEmpty ? parts[0].trim().toUpperCase() : 'JIU-JITSU';
    final gen = parts.length > 1 ? parts[1].trim().toUpperCase() : 'MASCULINO';
    final belt = parts.length > 2 ? parts[2].trim().toUpperCase() : 'BRANCA';
    var weight = parts.length > 3 ? parts[3].trim().toUpperCase() : 'SEM PESO';
    if (weight == mod || weight == 'ABSOLUTO') weight = 'PESO LIVRE';
    final age = parts.length > 4 ? parts[4].trim().toUpperCase() : 'ADULTO';

    final beltColor = _getPdfBeltColor(belt);

    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: pw.BoxDecoration(
        color: PdfColor.fromHex('#F8FAFC'),
        borderRadius: pw.BorderRadius.circular(6),
        border: pw.Border.all(color: PdfColor.fromHex('#E2E8F0'), width: 0.8),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Row(
            children: [
              // Badge de Modalidade
              _buildMetaTag(t: t, label: mod, bgColor: PdfColor.fromHex('#0F172A'), textColor: PdfColors.white),
              pw.SizedBox(width: 6),
              // Badge de Gênero
              _buildMetaTag(
                t: t,
                label: gen,
                bgColor: gen.contains('FEM') ? PdfColor.fromHex('#FCE7F3') : PdfColor.fromHex('#E0F2FE'),
                textColor: gen.contains('FEM') ? PdfColor.fromHex('#BE185D') : PdfColor.fromHex('#0369A1'),
              ),
              pw.SizedBox(width: 6),
              // Badge de Faixa com tarja de cor
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                decoration: pw.BoxDecoration(
                  color: PdfColors.white,
                  borderRadius: pw.BorderRadius.circular(4),
                  border: pw.Border.all(color: PdfColor.fromHex('#CBD5E1'), width: 0.5),
                ),
                child: pw.Row(
                  children: [
                    pw.Container(
                      width: 8,
                      height: 8,
                      decoration: pw.BoxDecoration(
                        color: beltColor,
                        borderRadius: pw.BorderRadius.circular(2),
                        border: pw.Border.all(color: PdfColors.grey400, width: 0.5),
                      ),
                    ),
                    pw.SizedBox(width: 4),
                    pw.Text(
                      t('Faixa $belt'),
                      style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold, color: PdfColor.fromHex('#1E293B')),
                    ),
                  ],
                ),
              ),
              pw.SizedBox(width: 6),
              // Badge de Peso
              _buildMetaTag(t: t, label: weight, bgColor: PdfColor.fromHex('#F1F5F9'), textColor: PdfColor.fromHex('#334155')),
              pw.SizedBox(width: 6),
              // Badge de Idade
              _buildMetaTag(t: t, label: age, bgColor: PdfColor.fromHex('#FEF3C7'), textColor: PdfColor.fromHex('#92400E')),
            ],
          ),
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
            decoration: pw.BoxDecoration(
              color: PdfColor.fromHex('#ECFDF5'),
              borderRadius: pw.BorderRadius.circular(4),
              border: pw.Border.all(color: PdfColor.fromHex('#A7F3D0'), width: 0.5),
            ),
            child: pw.Text(
              t('$athletesCount ${athletesCount == 1 ? "Atleta" : "Atletas"}'),
              style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold, color: PdfColor.fromHex('#047857')),
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildMetaTag({
    required String Function(String?) t,
    required String label,
    required PdfColor bgColor,
    required PdfColor textColor,
  }) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
      decoration: pw.BoxDecoration(
        color: bgColor,
        borderRadius: pw.BorderRadius.circular(4),
      ),
      child: pw.Text(
        t(label),
        style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: textColor),
      ),
    );
  }

  static pw.Widget _buildAthletesRosterCard({
    required String Function(String?) t,
    required List<Map<String, dynamic>> athletes,
    required Map<String, Uint8List> photoBytesMap,
  }) {
    return pw.Container(
      decoration: pw.BoxDecoration(
        color: PdfColors.white,
        borderRadius: pw.BorderRadius.circular(6),
        border: pw.Border.all(color: PdfColor.fromHex('#E2E8F0'), width: 0.8),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 5),
            decoration: pw.BoxDecoration(
              color: PdfColor.fromHex('#1E293B'),
              borderRadius: const pw.BorderRadius.vertical(top: pw.Radius.circular(5)),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  t('ATLETAS INSCRITOS'),
                  style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: PdfColors.white, letterSpacing: 0.5),
                ),
                pw.Text(
                  t('${athletes.length} total'),
                  style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey300),
                ),
              ],
            ),
          ),
          pw.Expanded(
            child: athletes.isEmpty
                ? pw.Center(
                    child: pw.Text(
                      t('Nenhum atleta na divisão.'),
                      style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey500),
                    ),
                  )
                : pw.ListView.builder(
                    padding: const pw.EdgeInsets.all(4),
                    itemCount: athletes.length,
                    itemBuilder: (context, index) {
                      final a = athletes[index];
                      final name = a['name']?.toString() ?? 'Atleta';
                      final academy = a['academy']?.toString() ?? '—';
                      final isEven = index % 2 == 0;

                      return pw.Container(
                        padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 3),
                        margin: const pw.EdgeInsets.symmetric(vertical: 1),
                        decoration: pw.BoxDecoration(
                          color: isEven ? PdfColor.fromHex('#F8FAFC') : PdfColors.white,
                          borderRadius: pw.BorderRadius.circular(3),
                        ),
                        child: pw.Row(
                          children: [
                            pw.Container(
                              width: 15,
                              height: 15,
                              alignment: pw.Alignment.center,
                              decoration: pw.BoxDecoration(
                                color: PdfColor.fromHex('#E2E8F0'),
                                borderRadius: pw.BorderRadius.circular(2),
                              ),
                              child: pw.Text(
                                '${index + 1}'.padLeft(2, '0'),
                                style: pw.TextStyle(fontSize: 7, fontWeight: pw.FontWeight.bold, color: PdfColor.fromHex('#334155')),
                              ),
                            ),
                            pw.SizedBox(width: 4),
                            _buildAthleteAvatar(
                              name: name,
                              photoUrl: a['photoUrl']?.toString(),
                              photoBytesMap: photoBytesMap,
                              size: 16,
                              radius: 3,
                            ),
                            pw.SizedBox(width: 5),
                            pw.Expanded(
                              child: pw.Column(
                                crossAxisAlignment: pw.CrossAxisAlignment.start,
                                children: [
                                  pw.Text(
                                    t(name),
                                    maxLines: 1,
                                    style: pw.TextStyle(fontSize: 7.5, fontWeight: pw.FontWeight.bold, color: PdfColor.fromHex('#0F172A')),
                                  ),
                                  if (academy.isNotEmpty && academy != '—')
                                    pw.Text(
                                      t(academy),
                                      maxLines: 1,
                                      style: const pw.TextStyle(fontSize: 6.5, color: PdfColors.grey600),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildPodiumBox({
    required String Function(String?) t,
    required List<dynamic> rounds,
  }) {
    String? championName;
    if (rounds.isNotEmpty) {
      final lastRound = rounds.last['matches'] as List<dynamic>? ?? [];
      if (lastRound.isNotEmpty) {
        final finalMatch = lastRound[0] as Map<String, dynamic>?;
        final winnerId = finalMatch?['winnerId'] as String?;
        if (winnerId != null) {
          final compA = finalMatch?['competitorA'] as Map<String, dynamic>?;
          final compB = finalMatch?['competitorB'] as Map<String, dynamic>?;
          if (compA?['id'] == winnerId) championName = compA?['name']?.toString();
          if (compB?['id'] == winnerId) championName = compB?['name']?.toString();
        }
      }
    }

    return pw.Container(
      padding: const pw.EdgeInsets.all(6),
      decoration: pw.BoxDecoration(
        color: PdfColor.fromHex('#FFFBEB'),
        borderRadius: pw.BorderRadius.circular(6),
        border: pw.Border.all(color: PdfColor.fromHex('#FDE68A'), width: 0.8),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            t('PÓDIO OFICIAL'),
            style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: PdfColor.fromHex('#92400E'), letterSpacing: 0.5),
          ),
          pw.Row(
            children: [
              pw.Text('1º ', style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: PdfColor.fromHex('#D97706'))),
              pw.Expanded(
                child: pw.Text(
                  t(championName ?? '___________________________'),
                  style: pw.TextStyle(fontSize: 7.5, fontWeight: championName != null ? pw.FontWeight.bold : pw.FontWeight.normal, color: PdfColors.black),
                ),
              ),
            ],
          ),
          pw.Row(
            children: [
              pw.Text('2º ', style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: PdfColor.fromHex('#64748B'))),
              pw.Expanded(
                child: pw.Text(
                  t('___________________________'),
                  style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.black),
                ),
              ),
            ],
          ),
          pw.Row(
            children: [
              pw.Text('3º ', style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: PdfColor.fromHex('#B45309'))),
              pw.Expanded(
                child: pw.Text(
                  t('___________________________'),
                  style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.black),
                ),
              ),
            ],
          ),
          pw.Container(
            padding: const pw.EdgeInsets.only(top: 2),
            child: pw.Text(
              t('Árbitro / Mesa: ___________________________'),
              style: const pw.TextStyle(fontSize: 6.5, color: PdfColors.grey700),
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildBracketTreeArea({
    required String Function(String?) t,
    required List<dynamic> rounds,
    required List<Map<String, dynamic>> athletes,
    required Map<String, Uint8List> photoBytesMap,
    required Map<String, String> athletePhotosById,
  }) {
    if (rounds.isEmpty) {
      return pw.Container(
        decoration: pw.BoxDecoration(
          color: PdfColors.white,
          borderRadius: pw.BorderRadius.circular(6),
          border: pw.Border.all(color: PdfColor.fromHex('#E2E8F0'), width: 0.8),
        ),
        padding: const pw.EdgeInsets.all(16),
        child: pw.Center(
          child: pw.Column(
            mainAxisAlignment: pw.MainAxisAlignment.center,
            children: [
              pw.Text(
                t(athletes.length <= 1
                    ? 'Divisão com apenas ${athletes.length} atleta cadastrado.'
                    : 'Chaveamento ainda não gerado no sistema.'),
                style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: PdfColor.fromHex('#334155')),
              ),
              pw.SizedBox(height: 6),
              pw.Text(
                t('Acesse o painel do evento para inicializar e definir as lutas desta chave.'),
                style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey500),
              ),
            ],
          ),
        ),
      );
    }

    final totalRounds = rounds.length;

    // Se for 1 única rodada (2 atletas - FINAL DIRETA)
    if (totalRounds == 1) {
      final matches = rounds[0]['matches'] as List<dynamic>? ?? [];
      final match = matches.isNotEmpty ? matches[0] as Map<String, dynamic>? : null;
      return _buildDirectFinalView(
        t: t,
        match: match,
        photoBytesMap: photoBytesMap,
        athletePhotosById: athletePhotosById,
      );
    }

    // Se tiver 2 ou mais rodadas (3 a 8 atletas)
    return pw.Container(
      decoration: pw.BoxDecoration(
        color: PdfColors.white,
        borderRadius: pw.BorderRadius.circular(6),
        border: pw.Border.all(color: PdfColor.fromHex('#E2E8F0'), width: 0.8),
      ),
      padding: const pw.EdgeInsets.all(10),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          for (var r = 0; r < totalRounds; r++) ...[
            pw.Expanded(
              child: _buildRoundColumn(
                t: t,
                round: rounds[r] as Map<String, dynamic>,
                roundIndex: r,
                totalRounds: totalRounds,
                photoBytesMap: photoBytesMap,
                athletePhotosById: athletePhotosById,
              ),
            ),
            if (r < totalRounds - 1)
              pw.Container(
                width: 14,
                child: pw.Center(
                  child: pw.Container(
                    width: 14,
                    height: 1,
                    color: PdfColor.fromHex('#CBD5E1'),
                  ),
                ),
              ),
          ],
          pw.SizedBox(width: 10),
          // Coluna do Campeão
          pw.Container(
            width: 110,
            child: _buildChampionFinalBox(
              t: t,
              rounds: rounds,
              photoBytesMap: photoBytesMap,
              athletePhotosById: athletePhotosById,
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildDirectFinalView({
    required String Function(String?) t,
    required Map<String, dynamic>? match,
    required Map<String, Uint8List> photoBytesMap,
    required Map<String, String> athletePhotosById,
  }) {
    final compA = match?['competitorA'] as Map<String, dynamic>?;
    final compB = match?['competitorB'] as Map<String, dynamic>?;
    final winnerId = match?['winnerId'] as String?;

    final isWinA = winnerId != null && winnerId == compA?['id'];
    final isWinB = winnerId != null && winnerId == compB?['id'];

    return pw.Container(
      decoration: pw.BoxDecoration(
        color: PdfColors.white,
        borderRadius: pw.BorderRadius.circular(6),
        border: pw.Border.all(color: PdfColor.fromHex('#E2E8F0'), width: 0.8),
      ),
      padding: const pw.EdgeInsets.all(14),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: pw.BoxDecoration(
              color: PdfColor.fromHex('#F59E0B'),
              borderRadius: pw.BorderRadius.circular(4),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  t('DISPUTA DE TÍTULO — LUTA FINAL'),
                  style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: PdfColors.white, letterSpacing: 0.5),
                ),
                pw.Text(
                  t('VALE A MEDALHA DE OURO'),
                  style: const pw.TextStyle(fontSize: 8, color: PdfColors.white),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 14),
          pw.Expanded(
            child: pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: [
                // Competidor A
                pw.Expanded(
                  child: _buildCompetitorCard(
                    t: t,
                    seed: 1,
                    comp: compA,
                    isWinner: isWinA,
                    colorTag: PdfColor.fromHex('#2563EB'),
                    photoBytesMap: photoBytesMap,
                    athletePhotosById: athletePhotosById,
                  ),
                ),
                pw.Container(
                  width: 50,
                  alignment: pw.Alignment.center,
                  child: pw.Column(
                    mainAxisAlignment: pw.MainAxisAlignment.center,
                    children: [
                      pw.Container(
                        width: 30,
                        height: 30,
                        alignment: pw.Alignment.center,
                        decoration: pw.BoxDecoration(
                          color: PdfColor.fromHex('#0F172A'),
                          shape: pw.BoxShape.circle,
                        ),
                        child: pw.Text(
                          'VS',
                          style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: PdfColors.white),
                        ),
                      ),
                      pw.SizedBox(height: 6),
                      pw.Text(
                        t('DECISÃO'),
                        style: const pw.TextStyle(fontSize: 6.5, color: PdfColors.grey500),
                      ),
                    ],
                  ),
                ),
                // Competidor B
                pw.Expanded(
                  child: _buildCompetitorCard(
                    t: t,
                    seed: 2,
                    comp: compB,
                    isWinner: isWinB,
                    colorTag: PdfColor.fromHex('#DC2626'),
                    photoBytesMap: photoBytesMap,
                    athletePhotosById: athletePhotosById,
                  ),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 10),
          // Anotações de Pontos e Vantagens da Luta
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: pw.BoxDecoration(
              color: PdfColor.fromHex('#F8FAFC'),
              borderRadius: pw.BorderRadius.circular(4),
              border: pw.Border.all(color: PdfColor.fromHex('#E2E8F0'), width: 0.6),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
              children: [
                pw.Text(t('Placar Atleta 1: [    ] pts | [    ] vant | [    ] pun'), style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey700)),
                pw.Text(t('•'), style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey400)),
                pw.Text(t('Placar Atleta 2: [    ] pts | [    ] vant | [    ] pun'), style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey700)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildCompetitorCard({
    required String Function(String?) t,
    required int seed,
    required Map<String, dynamic>? comp,
    required bool isWinner,
    required PdfColor colorTag,
    required Map<String, Uint8List> photoBytesMap,
    required Map<String, String> athletePhotosById,
  }) {
    final name = comp?['name']?.toString() ?? '— A definir —';
    final academy = comp?['academy']?.toString() ?? '—';
    final photoUrl = comp?['photoUrl']?.toString() ?? athletePhotosById[comp?['id']?.toString()];

    return pw.Container(
      padding: const pw.EdgeInsets.all(12),
      decoration: pw.BoxDecoration(
        color: isWinner ? PdfColor.fromHex('#FEF3C7') : PdfColors.white,
        borderRadius: pw.BorderRadius.circular(6),
        border: pw.Border.all(
          color: isWinner ? PdfColor.fromHex('#F59E0B') : PdfColor.fromHex('#CBD5E1'),
          width: isWinner ? 1.5 : 0.8,
        ),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: pw.BoxDecoration(
                  color: colorTag,
                  borderRadius: pw.BorderRadius.circular(3),
                ),
                child: pw.Text(
                  'SEED $seed',
                  style: pw.TextStyle(fontSize: 7, fontWeight: pw.FontWeight.bold, color: PdfColors.white),
                ),
              ),
              if (isWinner)
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: pw.BoxDecoration(
                    color: PdfColor.fromHex('#F59E0B'),
                    borderRadius: pw.BorderRadius.circular(3),
                  ),
                  child: pw.Text(
                    t('CAMPEÃO 🏆'),
                    style: pw.TextStyle(fontSize: 7, fontWeight: pw.FontWeight.bold, color: PdfColors.white),
                  ),
                ),
            ],
          ),
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              _buildAthleteAvatar(
                name: name,
                photoUrl: photoUrl,
                photoBytesMap: photoBytesMap,
                size: 38,
                radius: 6,
              ),
              pw.SizedBox(width: 8),
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      t(name),
                      style: pw.TextStyle(fontSize: 10.5, fontWeight: pw.FontWeight.bold, color: PdfColor.fromHex('#0F172A')),
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      t(academy),
                      style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey600),
                    ),
                  ],
                ),
              ),
            ],
          ),
          pw.Container(
            padding: const pw.EdgeInsets.only(top: 4),
            child: pw.Text(
              t('Assinatura do Atleta: _______________________'),
              style: const pw.TextStyle(fontSize: 6.5, color: PdfColors.grey500),
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildRoundColumn({
    required String Function(String?) t,
    required Map<String, dynamic> round,
    required int roundIndex,
    required int totalRounds,
    required Map<String, Uint8List> photoBytesMap,
    required Map<String, String> athletePhotosById,
  }) {
    final matches = round['matches'] as List<dynamic>? ?? [];
    final roundTitle = (roundIndex == totalRounds - 1)
        ? 'FINAL'
        : (roundIndex == totalRounds - 2 ? 'SEMIFINAIS' : 'QUARTAS');

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        pw.Container(
          padding: const pw.EdgeInsets.symmetric(vertical: 3.5),
          alignment: pw.Alignment.center,
          decoration: pw.BoxDecoration(
            color: roundTitle == 'FINAL' ? PdfColor.fromHex('#F59E0B') : PdfColor.fromHex('#1E293B'),
            borderRadius: pw.BorderRadius.circular(3),
          ),
          child: pw.Text(
            t(roundTitle),
            style: pw.TextStyle(
              fontSize: 7.5,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.white,
              letterSpacing: 0.5,
            ),
          ),
        ),
        pw.SizedBox(height: 6),
        pw.Expanded(
          child: pw.Column(
            mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
            children: matches.asMap().entries.map((entry) {
              final idx = entry.key;
              final m = entry.value as Map<String, dynamic>;
              return _buildMiniMatchBox(
                t: t,
                match: m,
                matchIndex: idx + 1,
                photoBytesMap: photoBytesMap,
                athletePhotosById: athletePhotosById,
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  static pw.Widget _buildMiniMatchBox({
    required String Function(String?) t,
    required Map<String, dynamic> match,
    required int matchIndex,
    required Map<String, Uint8List> photoBytesMap,
    required Map<String, String> athletePhotosById,
  }) {
    final compA = match['competitorA'] as Map<String, dynamic>?;
    final compB = match['competitorB'] as Map<String, dynamic>?;
    final winnerId = match['winnerId'] as String?;

    final isWinA = winnerId != null && winnerId == compA?['id'];
    final isWinB = winnerId != null && winnerId == compB?['id'];

    return pw.Container(
      margin: const pw.EdgeInsets.symmetric(vertical: 2),
      padding: const pw.EdgeInsets.all(5),
      decoration: pw.BoxDecoration(
        color: PdfColor.fromHex('#F8FAFC'),
        borderRadius: pw.BorderRadius.circular(4),
        border: pw.Border.all(color: PdfColor.fromHex('#CBD5E1'), width: 0.6),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'Luta $matchIndex',
                style: const pw.TextStyle(fontSize: 6.5, color: PdfColors.grey500),
              ),
              pw.Text(
                'Pts',
                style: const pw.TextStyle(fontSize: 6, color: PdfColors.grey400),
              ),
            ],
          ),
          pw.SizedBox(height: 2),
          _buildMiniSlot(
            t: t,
            comp: compA,
            isWinner: isWinA,
            photoBytesMap: photoBytesMap,
            athletePhotosById: athletePhotosById,
          ),
          pw.Container(
            margin: const pw.EdgeInsets.symmetric(vertical: 1.5),
            height: 0.5,
            color: PdfColor.fromHex('#E2E8F0'),
          ),
          _buildMiniSlot(
            t: t,
            comp: compB,
            isWinner: isWinB,
            photoBytesMap: photoBytesMap,
            athletePhotosById: athletePhotosById,
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildMiniSlot({
    required String Function(String?) t,
    required Map<String, dynamic>? comp,
    required bool isWinner,
    required Map<String, Uint8List> photoBytesMap,
    required Map<String, String> athletePhotosById,
  }) {
    final name = comp?['name']?.toString() ?? '—';
    final photoUrl = comp?['photoUrl']?.toString() ?? athletePhotosById[comp?['id']?.toString()];

    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Expanded(
          child: pw.Row(
            children: [
              if (isWinner) ...[
                pw.Container(
                  width: 5,
                  height: 5,
                  margin: const pw.EdgeInsets.only(right: 3),
                  decoration: const pw.BoxDecoration(
                    color: PdfColors.amber,
                    shape: pw.BoxShape.circle,
                  ),
                ),
              ],
              if (comp != null && name != '—') ...[
                _buildAthleteAvatar(
                  name: name,
                  photoUrl: photoUrl,
                  photoBytesMap: photoBytesMap,
                  size: 11,
                  radius: 2,
                ),
                pw.SizedBox(width: 3),
              ],
              pw.Expanded(
                child: pw.Text(
                  t(name),
                  maxLines: 1,
                  style: pw.TextStyle(
                    fontSize: 7,
                    fontWeight: isWinner ? pw.FontWeight.bold : pw.FontWeight.normal,
                    color: isWinner ? PdfColor.fromHex('#B45309') : PdfColor.fromHex('#0F172A'),
                  ),
                ),
              ),
            ],
          ),
        ),
        pw.Container(
          width: 14,
          height: 10,
          alignment: pw.Alignment.center,
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: PdfColor.fromHex('#CBD5E1'), width: 0.5),
            borderRadius: pw.BorderRadius.circular(1.5),
          ),
          child: pw.Text('', style: const pw.TextStyle(fontSize: 5)),
        ),
      ],
    );
  }

  static pw.Widget _buildChampionFinalBox({
    required String Function(String?) t,
    required List<dynamic> rounds,
    required Map<String, Uint8List> photoBytesMap,
    required Map<String, String> athletePhotosById,
  }) {
    String? championName;
    String? championAcademy;
    String? championPhotoUrl;
    if (rounds.isNotEmpty) {
      final lastRound = rounds.last['matches'] as List<dynamic>? ?? [];
      if (lastRound.isNotEmpty) {
        final finalMatch = lastRound[0] as Map<String, dynamic>?;
        final winnerId = finalMatch?['winnerId'] as String?;
        if (winnerId != null) {
          final compA = finalMatch?['competitorA'] as Map<String, dynamic>?;
          final compB = finalMatch?['competitorB'] as Map<String, dynamic>?;
          if (compA?['id'] == winnerId) {
            championName = compA?['name']?.toString();
            championAcademy = compA?['academy']?.toString();
            championPhotoUrl = compA?['photoUrl']?.toString() ?? athletePhotosById[compA?['id']?.toString()];
          }
          if (compB?['id'] == winnerId) {
            championName = compB?['name']?.toString();
            championAcademy = compB?['academy']?.toString();
            championPhotoUrl = compB?['photoUrl']?.toString() ?? athletePhotosById[compB?['id']?.toString()];
          }
        }
      }
    }

    return pw.Container(
      padding: const pw.EdgeInsets.all(8),
      decoration: pw.BoxDecoration(
        color: PdfColor.fromHex('#FFFBEB'),
        borderRadius: pw.BorderRadius.circular(5),
        border: pw.Border.all(color: PdfColor.fromHex('#F59E0B'), width: 1.2),
      ),
      child: pw.Column(
        mainAxisAlignment: pw.MainAxisAlignment.center,
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: pw.BoxDecoration(
              color: PdfColor.fromHex('#F59E0B'),
              borderRadius: pw.BorderRadius.circular(3),
            ),
            child: pw.Text(
              t('CAMPEÃO 🏆'),
              style: pw.TextStyle(fontSize: 7.5, fontWeight: pw.FontWeight.bold, color: PdfColors.white),
            ),
          ),
          pw.SizedBox(height: 5),
          if (championName != null) ...[
            _buildAthleteAvatar(
              name: championName,
              photoUrl: championPhotoUrl,
              photoBytesMap: photoBytesMap,
              size: 26,
              radius: 5,
            ),
            pw.SizedBox(height: 4),
          ],
          pw.Text(
            t(championName ?? 'A definir'),
            textAlign: pw.TextAlign.center,
            style: pw.TextStyle(
              fontSize: 8,
              fontWeight: pw.FontWeight.bold,
              color: PdfColor.fromHex('#92400E'),
            ),
          ),
          if (championAcademy != null && championAcademy.isNotEmpty) ...[
            pw.SizedBox(height: 2),
            pw.Text(
              t(championAcademy),
              textAlign: pw.TextAlign.center,
              style: const pw.TextStyle(fontSize: 6.5, color: PdfColors.grey600),
            ),
          ],
        ],
      ),
    );
  }

  static pw.Widget _buildAthleteAvatar({
    required String name,
    required String? photoUrl,
    required Map<String, Uint8List> photoBytesMap,
    required double size,
    double radius = 4,
  }) {
    final url = photoUrl?.trim();
    final bytes = url != null ? photoBytesMap[url] : null;
    if (bytes != null && bytes.isNotEmpty) {
      return pw.ClipRRect(
        horizontalRadius: radius,
        verticalRadius: radius,
        child: pw.Image(
          pw.MemoryImage(bytes),
          width: size,
          height: size,
          fit: pw.BoxFit.cover,
        ),
      );
    }

    final initials = _getInitials(name);
    return pw.Container(
      width: size,
      height: size,
      alignment: pw.Alignment.center,
      decoration: pw.BoxDecoration(
        color: PdfColor.fromHex('#E2E8F0'),
        borderRadius: pw.BorderRadius.circular(radius),
        border: pw.Border.all(color: PdfColor.fromHex('#CBD5E1'), width: 0.5),
      ),
      child: pw.Text(
        initials,
        style: pw.TextStyle(
          fontSize: size * 0.42,
          fontWeight: pw.FontWeight.bold,
          color: PdfColor.fromHex('#334155'),
        ),
      ),
    );
  }

  static String _getInitials(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return '?';
    final parts = trimmed.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.length == 1) {
      return parts[0].substring(0, parts[0].length >= 2 ? 2 : 1).toUpperCase();
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  static pw.Widget _buildFooter({
    required String Function(String?) t,
    required String divisionKey,
    required int pageNumber,
    required int totalPages,
  }) {
    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text(
          t('Documento Oficial de Chaveamento e Resultados do Evento'),
          style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey500),
        ),
        pw.Text(
          t('ID: $divisionKey'),
          style: const pw.TextStyle(fontSize: 6.5, color: PdfColors.grey400),
        ),
        pw.Text(
          t('Página $pageNumber de $totalPages'),
          style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey500),
        ),
      ],
    );
  }

  static PdfColor _getPdfBeltColor(String belt) {
    final b = belt.toLowerCase().trim();
    if (b.contains('branca')) return PdfColors.grey200;
    if (b.contains('cinza')) return PdfColor.fromHex('#94A3B8');
    if (b.contains('amarela')) return PdfColor.fromHex('#EAB308');
    if (b.contains('laranja')) return PdfColor.fromHex('#F97316');
    if (b.contains('verde')) return PdfColor.fromHex('#16A34A');
    if (b.contains('azul')) return PdfColor.fromHex('#2563EB');
    if (b.contains('roxa')) return PdfColor.fromHex('#9333EA');
    if (b.contains('marrom')) return PdfColor.fromHex('#78350F');
    if (b.contains('preta')) return PdfColor.fromHex('#000000');
    return PdfColors.grey400;
  }
}
