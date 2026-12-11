import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../data/playbook_data.dart';

/// Serviço de geração de PDF do Playbook de Nicho AI-First (GrowthAI Playbook),
/// reproduzindo fielmente o modelo visual de 19 páginas fornecido pelo usuário.
class PlaybookPdfService {
  // Cores da paleta GrowthAI Playbook (Dark Theme Premium)
  static final _cDarkPageBg = PdfColor.fromHex('#0E0F14'); // Fundo escuro profundo
  static final _cPrimary = PdfColor.fromHex('#818CF8'); // Indigo 400 (Vibrante)
  static final _cPrimaryLight = PdfColor.fromHex('#1E1B4B'); // Indigo 950 (Fundo card destaque)
  static final _cPrimaryBorder = PdfColor.fromHex('#4338CA'); // Indigo 700 (Borda destaque)
  static final _cDark = PdfColor.fromHex('#F8FAFC'); // Quase branco puro para títulos e cabeçalhos
  static final _cBody = PdfColor.fromHex('#CBD5E1'); // Slate 300 para textos corridos
  static final _cMuted = PdfColor.fromHex('#94A3B8'); // Slate 400 para subtítulos e dados auxiliares
  static final _cCardBg = PdfColor.fromHex('#161822'); // Fundo escuro para caixas e cards
  static final _cBorder = PdfColor.fromHex('#272B3C'); // Borda sutil nos cards
  static final _cPurple = PdfColor.fromHex('#A78BFA'); // Purple 400
  static final _cPurpleLight = PdfColor.fromHex('#2E1065'); // Purple 950
  static final _cPurpleBorder = PdfColor.fromHex('#6D28D9'); // Purple 700

  static final _darkPageTheme = pw.PageTheme(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.all(36),
    buildBackground: (context) => pw.FullPage(
      ignoreMargins: true,
      child: pw.Container(color: _cDarkPageBg),
    ),
  );

  /// Gera e abre o visualizador de impressão/download do PDF completo de 19 páginas.
  static Future<void> gerarPdf({
    required BuildContext context,
    required PlaybookData data,
  }) async {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Row(
          children: [
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
            ),
            SizedBox(width: 12),
            Text('Gerando Playbook completo em PDF (19 páginas)...'),
          ],
        ),
        duration: Duration(seconds: 2),
      ),
    );

    try {
      final doc = pw.Document();

      // Construção das 19 páginas
      doc.addPage(_buildPage1Capa(data));
      doc.addPage(_buildPage2PrincipioCentral(data));
      doc.addPage(_buildPage3PesquisaMercado(data));
      doc.addPage(_buildPage4MoneyGap(data));
      doc.addPage(_buildPage5EscolhaNicho(data));
      doc.addPage(_buildPage6DecisaoNicho(data));
      doc.addPage(_buildPage7GapAnalysisVisao(data));
      doc.addPage(_buildPage8GapAnalysisDetalhes(data));
      doc.addPage(_buildPage9InfraVisao(data));
      doc.addPage(_buildPage10InfraDetalhes(data));
      doc.addPage(_buildPage11Produtizacao(data));
      doc.addPage(_buildPage12LiberarInfra(data));
      doc.addPage(_buildPage13MecanismoUnico(data));
      doc.addPage(_buildPage14OfertaParte1(data));
      doc.addPage(_buildPage15OfertaParte2(data));
      doc.addPage(_buildPage16Modelo100k(data));
      doc.addPage(_buildPage17DecisaoFinal(data));
      doc.addPage(_buildPage18OfferTest(data));
      doc.addPage(_buildPage19PrincipiosFinais(data));

      final cleanName = data.nomeNicho
          .toLowerCase()
          .replaceAll(RegExp(r'[^a-z0-9]'), '_')
          .replaceAll(RegExp(r'_+'), '_');

      await Printing.layoutPdf(
        onLayout: (format) async => doc.save(),
        name: 'playbook_${cleanName}_ai_first.pdf',
      );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Falha ao gerar o PDF do Playbook: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  // ==========================================================================
  // HELPERS DE COMPONENTIZAÇÃO VISUAL
  // ==========================================================================

  static pw.Widget _pageHeader(String number, String title, String subtitle) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.center,
          children: [
            pw.Text(
              number,
              style: pw.TextStyle(
                fontSize: 20,
                fontWeight: pw.FontWeight.bold,
                color: _cPrimary,
              ),
            ),
            pw.SizedBox(width: 8),
            pw.Text(
              title,
              style: pw.TextStyle(
                fontSize: 16,
                fontWeight: pw.FontWeight.bold,
                color: _cDark,
              ),
            ),
          ],
        ),
        if (subtitle.isNotEmpty) ...[
          pw.SizedBox(height: 3),
          pw.Text(
            subtitle,
            style: pw.TextStyle(fontSize: 8.5, color: _cMuted),
          ),
        ],
        pw.SizedBox(height: 8),
        pw.Divider(color: _cBorder, thickness: 0.6),
        pw.SizedBox(height: 8),
      ],
    );
  }

  static pw.Widget _pageFooter(int pageNumber, {String nicho = ''}) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(top: 8),
      padding: const pw.EdgeInsets.only(top: 6),
      decoration: pw.BoxDecoration(
        border: pw.Border(top: pw.BorderSide(color: _cBorder, width: 0.5)),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            nicho.isNotEmpty
                ? 'GROWTHAI SYSTEM(TM) · AI-FIRST PLAYBOOK · ${nicho.toUpperCase()}'
                : 'GROWTHAI SYSTEM(TM) · AI-FIRST BUSINESS PLAYBOOK',
            style: pw.TextStyle(fontSize: 7.5, color: _cMuted, letterSpacing: 1),
          ),
          pw.Text(
            '$pageNumber / 19',
            style: pw.TextStyle(fontSize: 7.5, color: _cMuted, fontWeight: pw.FontWeight.bold),
          ),
        ],
      ),
    );
  }

  static pw.Widget _sectionTag(String text) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 6),
      child: pw.Row(
        children: [
          pw.Container(
            width: 4,
            height: 4,
            decoration: pw.BoxDecoration(color: _cPrimary, shape: pw.BoxShape.circle),
          ),
          pw.SizedBox(width: 5),
          pw.Text(
            text,
            style: pw.TextStyle(
              fontSize: 8,
              fontWeight: pw.FontWeight.bold,
              color: _cPrimary,
              letterSpacing: 0.8,
            ),
          ),
        ],
      ),
    );
  }

  static String _cleanPdfText(String text) {
    if (text.isEmpty) return text;
    return text
        .replaceAll('☑', ' ')
        .replaceAll('✅', ' ')
        .replaceAll('✔', ' ')
        .replaceAll('✓', ' ')
        .replaceAll('☐', ' ')
        .replaceAll('❌', ' ')
        .replaceAll(RegExp(r' +'), ' ');
  }

  static pw.Widget _fieldBox(String label, String value, {double minHeight = 24}) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 7),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            label,
            style: pw.TextStyle(
              fontSize: 8,
              fontWeight: pw.FontWeight.bold,
              color: _cDark,
            ),
          ),
          pw.SizedBox(height: 2.5),
          pw.Container(
            width: double.infinity,
            constraints: pw.BoxConstraints(minHeight: minHeight),
            padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 5),
            decoration: pw.BoxDecoration(
              color: _cCardBg,
              border: pw.Border.all(color: _cBorder, width: 0.7),
              borderRadius: pw.BorderRadius.circular(4),
            ),
            child: pw.Text(
              value.isEmpty ? '-' : _cleanPdfText(value),
              style: pw.TextStyle(fontSize: 7.5, color: _cBody, height: 1.3),
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _miniMetric(String label, String value, PdfColor valueColor) {
    return pw.Expanded(
      child: pw.Container(
        padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 6),
        decoration: pw.BoxDecoration(
          color: _cCardBg,
          border: pw.Border.all(color: _cBorder, width: 0.6),
          borderRadius: pw.BorderRadius.circular(4),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              label,
              style: pw.TextStyle(fontSize: 6, color: _cMuted, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 2),
            pw.Text(
              value,
              style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold, color: valueColor),
            ),
          ],
        ),
      ),
    );
  }

  static pw.Widget _checkRow(String label, bool isChecked) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 3.5),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          pw.Container(
            width: 11,
            height: 11,
            alignment: pw.Alignment.center,
            decoration: pw.BoxDecoration(
              color: isChecked ? _cPrimary : _cCardBg,
              border: pw.Border.all(color: isChecked ? _cPrimary : _cBorder, width: 1),
              borderRadius: pw.BorderRadius.circular(3),
            ),
            child: isChecked
                ? pw.Container(
                    width: 4.5,
                    height: 4.5,
                    decoration: const pw.BoxDecoration(
                      color: PdfColors.white,
                      shape: pw.BoxShape.circle,
                    ),
                  )
                : null,
          ),
          pw.SizedBox(width: 6),
          pw.Expanded(
            child: pw.Text(
              label,
              style: pw.TextStyle(
                fontSize: 7.5,
                color: isChecked ? _cDark : _cMuted,
                fontWeight: isChecked ? pw.FontWeight.bold : pw.FontWeight.normal,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _techStackRow(String label, bool isChecked, String description) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 3.0),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Container(
            margin: const pw.EdgeInsets.only(top: 1.5),
            width: 10,
            height: 10,
            alignment: pw.Alignment.center,
            decoration: pw.BoxDecoration(
              color: isChecked ? _cPrimary : _cCardBg,
              border: pw.Border.all(color: isChecked ? _cPrimary : _cBorder, width: 0.9),
              borderRadius: pw.BorderRadius.circular(2.5),
            ),
            child: isChecked
                ? pw.Container(
                    width: 4,
                    height: 4,
                    decoration: const pw.BoxDecoration(
                      color: PdfColors.white,
                      shape: pw.BoxShape.circle,
                    ),
                  )
                : null,
          ),
          pw.SizedBox(width: 5.5),
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  label,
                  style: pw.TextStyle(
                    fontSize: 7.2,
                    color: isChecked ? _cDark : _cMuted,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                if (description.isNotEmpty) ...[
                  pw.SizedBox(height: 1),
                  pw.Text(
                    description,
                    style: pw.TextStyle(
                      fontSize: 6.5,
                      color: _cPrimary,
                      fontWeight: pw.FontWeight.normal,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================================
  // PÁGINA 1: CAPA EXECUTIVA
  // ==========================================================================
  static pw.Page _buildPage1Capa(PlaybookData d) {
    return pw.Page(
      pageTheme: _darkPageTheme,
      build: (context) {
        return pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            // Topo da capa com branding refinado
            pw.Container(
              padding: const pw.EdgeInsets.only(bottom: 12),
              decoration: pw.BoxDecoration(
                border: pw.Border(bottom: pw.BorderSide(color: _cBorder, width: 0.8)),
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                crossAxisAlignment: pw.CrossAxisAlignment.center,
                children: [
                  pw.Row(
                    children: [
                      pw.Container(
                        padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: pw.BoxDecoration(
                          color: _cPrimary,
                          borderRadius: pw.BorderRadius.circular(4),
                        ),
                        child: pw.Text(
                          'A360',
                          style: pw.TextStyle(
                            color: PdfColors.white,
                            fontSize: 12,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                      ),
                      pw.SizedBox(width: 8),
                      pw.Text(
                        'business',
                        style: pw.TextStyle(
                          fontSize: 11,
                          color: _cMuted,
                          fontStyle: pw.FontStyle.italic,
                        ),
                      ),
                    ],
                  ),
                  pw.Text(
                    'GROWTHAI SYSTEM(TM) · AI-FIRST BUSINESS PLAYBOOK',
                    style: pw.TextStyle(
                      fontSize: 8,
                      letterSpacing: 1.5,
                      color: _cMuted,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),

            // Centro: Hero Card estruturado com nicho e dados consolidados
            pw.Container(
              width: double.infinity,
              padding: const pw.EdgeInsets.all(26),
              decoration: pw.BoxDecoration(
                color: _cCardBg,
                border: pw.Border.all(color: _cPrimaryBorder, width: 1.2),
                borderRadius: pw.BorderRadius.circular(10),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Container(
                        padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: pw.BoxDecoration(
                          color: _cPrimary,
                          borderRadius: pw.BorderRadius.circular(20),
                        ),
                        child: pw.Text(
                          'NICHO VALIDADO · AI-FIRST',
                          style: pw.TextStyle(
                            color: PdfColors.white,
                            fontSize: 8,
                            fontWeight: pw.FontWeight.bold,
                            letterSpacing: 1.2,
                          ),
                        ),
                      ),
                      pw.Text(
                        '19 SEÇÕES INTEGRADAS',
                        style: pw.TextStyle(
                          color: _cPurple,
                          fontSize: 8,
                          fontWeight: pw.FontWeight.bold,
                          letterSpacing: 1,
                        ),
                      ),
                    ],
                  ),
                  pw.SizedBox(height: 18),
                  pw.Text(
                    d.nomeNicho.isNotEmpty ? d.nomeNicho : 'Nicho Validado',
                    style: pw.TextStyle(
                      color: PdfColors.white,
                      fontSize: 26,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.SizedBox(height: 10),
                  pw.Text(
                    'Dossiê estratégico de validação, infraestrutura de inteligência artificial, produtização do mecanismo e economia de escala para R\$ 100K/mês.',
                    style: pw.TextStyle(
                      color: _cMuted,
                      fontSize: 10,
                      height: 1.4,
                    ),
                  ),
                  pw.SizedBox(height: 20),
                  pw.Container(height: 1, color: _cBorder),
                  pw.SizedBox(height: 16),
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Row(
                        children: [
                          pw.Text('Score de Validação: ', style: pw.TextStyle(color: _cMuted, fontSize: 9)),
                          pw.Text(
                            '${d.totalNicheScore}/50',
                            style: pw.TextStyle(color: _cPrimary, fontSize: 10.5, fontWeight: pw.FontWeight.bold),
                          ),
                        ],
                      ),
                      pw.Row(
                        children: [
                          pw.Text('Setup Estimado: ', style: pw.TextStyle(color: _cMuted, fontSize: 9)),
                          pw.Text(
                            'R\$ ${d.finalSetup}',
                            style: pw.TextStyle(color: _cDark, fontSize: 10, fontWeight: pw.FontWeight.bold),
                          ),
                        ],
                      ),
                      pw.Row(
                        children: [
                          pw.Text('Status: ', style: pw.TextStyle(color: _cMuted, fontSize: 9)),
                          pw.Text(
                            'Pronto para Implantação',
                            style: pw.TextStyle(color: PdfColor.fromHex('#34D399'), fontSize: 9, fontWeight: pw.FontWeight.bold),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Base da capa: Bloco formal bem diagramado
            pw.Container(
              width: double.infinity,
              padding: const pw.EdgeInsets.all(18),
              decoration: pw.BoxDecoration(
                color: _cPrimaryLight,
                border: pw.Border.all(color: _cPrimaryBorder, width: 0.8),
                borderRadius: pw.BorderRadius.circular(8),
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                crossAxisAlignment: pw.CrossAxisAlignment.center,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'SEU NEGÓCIO AI-FIRST · DO MERCADO À OFERTA',
                        style: pw.TextStyle(
                          fontSize: 8,
                          letterSpacing: 1.5,
                          fontWeight: pw.FontWeight.bold,
                          color: _cPrimary,
                        ),
                      ),
                      pw.SizedBox(height: 4),
                      pw.Text(
                        'Uma oportunidade. Um negócio para construir.',
                        style: pw.TextStyle(
                          fontSize: 16,
                          fontWeight: pw.FontWeight.bold,
                          color: _cDark,
                        ),
                      ),
                    ],
                  ),
                  pw.Container(
                    padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: pw.BoxDecoration(
                      color: _cCardBg,
                      border: pw.Border.all(color: _cBorder, width: 0.8),
                      borderRadius: pw.BorderRadius.circular(6),
                    ),
                    child: pw.Text(
                      'ED. EXECUTIVA',
                      style: pw.TextStyle(
                        fontSize: 8,
                        fontWeight: pw.FontWeight.bold,
                        color: _cPurple,
                        letterSpacing: 1,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  // ==========================================================================
  // PÁGINA 2: PRINCÍPIO CENTRAL & ARQUITETURA DA JORNADA
  // ==========================================================================
  static pw.Page _buildPage2PrincipioCentral(PlaybookData d) {
    return pw.Page(
      pageTheme: _darkPageTheme,
      build: (context) {
        final etapas = [
          {'n': '01', 't': 'PESQUISA'},
          {'n': '02', 't': 'NICHO'},
          {'n': '03', 't': 'GAP'},
          {'n': '04', 't': 'INFRA'},
          {'n': '05', 't': 'MECANISMO'},
          {'n': '06', 't': 'OFERTA'},
        ];

        final fases = [
          {'num': '01', 'title': 'Pesquisa de Mercado', 'sub': 'Tamanho, AOV, LTV e Expansão'},
          {'num': '02', 'title': 'Money Gap Analysis', 'sub': 'Gargalos e vazamento financeiro'},
          {'num': '03', 'title': 'Score & Decisão', 'sub': '10 Critérios de atratividade e ICP'},
          {'num': '04', 'title': 'Gap & The Old Way', 'sub': 'Cadeia de 3ª ordem e provas'},
          {'num': '05', 'title': 'AI Growth Infra', 'sub': 'Input, Automação, Ação e Output'},
          {'num': '06', 'title': 'Produtização & Escala', 'sub': '80%+ de reuso e Core Assets'},
          {'num': '07', 'title': 'Mecanismo Único', 'sub': 'Identidade própria e One-Liner'},
          {'num': '08', 'title': 'Engenharia da Oferta', 'sub': 'Setup Fee, Retainer e ROI óbvio'},
          {'num': '09', 'title': 'Modelo R\$ 100K/mês', 'sub': 'Matemática e validação rápida'},
        ];

        return pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                _pageHeader(
                  '00',
                  'Visão Geral & Princípio Central',
                  'Transforme sua escolha em um plano: entenda o problema, desenhe a solução e construa uma oferta de alto valor.',
                ),

                // Trilha horizontal de 6 blocos conectados sem glifo quebrado
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    for (int i = 0; i < etapas.length; i++) ...[
                      pw.Expanded(
                        child: pw.Container(
                          padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                          decoration: pw.BoxDecoration(
                            color: _cCardBg,
                            border: pw.Border.all(color: _cBorder, width: 0.8),
                            borderRadius: pw.BorderRadius.circular(4),
                          ),
                          child: pw.Column(
                            children: [
                              pw.Text(
                                etapas[i]['n']!,
                                style: pw.TextStyle(fontSize: 6.5, color: _cPrimary, fontWeight: pw.FontWeight.bold),
                              ),
                              pw.SizedBox(height: 1),
                              pw.Text(
                                etapas[i]['t']!,
                                maxLines: 1,
                                style: pw.TextStyle(
                                  fontSize: 6.5,
                                  fontWeight: pw.FontWeight.bold,
                                  color: _cDark,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (i < etapas.length - 1)
                        pw.Padding(
                          padding: const pw.EdgeInsets.symmetric(horizontal: 3),
                          child: pw.Text('>', style: pw.TextStyle(fontSize: 8, color: _cMuted, fontWeight: pw.FontWeight.bold)),
                        ),
                    ],
                  ],
                ),
                pw.SizedBox(height: 12),

                // Card de Princípio Central em destaque
                pw.Container(
                  width: double.infinity,
                  padding: const pw.EdgeInsets.all(16),
                  decoration: pw.BoxDecoration(
                    color: _cPrimaryLight,
                    border: pw.Border.all(color: _cPrimaryBorder, width: 1),
                    borderRadius: pw.BorderRadius.circular(8),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        children: [
                          pw.Text(
                            'P R I N C Í P I O   C E N T R A L',
                            style: pw.TextStyle(
                              fontSize: 8,
                              fontWeight: pw.FontWeight.bold,
                              color: _cPrimary,
                              letterSpacing: 2,
                            ),
                          ),
                          pw.Text(
                            'REGRA DE OURO AI-FIRST',
                            style: pw.TextStyle(fontSize: 7, color: _cMuted, fontWeight: pw.FontWeight.bold),
                          ),
                        ],
                      ),
                      pw.SizedBox(height: 8),
                      pw.Text(
                        'Você não começa pela IA. Você começa por um mercado valioso, encontra um problema caro e constrói uma infraestrutura de IA capaz de fechar esse gap.',
                        style: pw.TextStyle(
                          fontSize: 11,
                          fontWeight: pw.FontWeight.bold,
                          color: _cDark,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
                pw.SizedBox(height: 14),

                // Divisão: Arquitetura da Jornada em Grid 3x3
                _sectionTag('ARQUITETURA DA JORNADA · 9 FASES ESTRATÉGICAS'),
                pw.Column(
                  children: [
                    for (int row = 0; row < 3; row++) ...[
                      pw.Row(
                        children: [
                          for (int col = 0; col < 3; col++) ...[
                            pw.Expanded(
                              child: pw.Container(
                                margin: const pw.EdgeInsets.only(bottom: 6),
                                padding: const pw.EdgeInsets.all(8),
                                decoration: pw.BoxDecoration(
                                  color: _cCardBg,
                                  border: pw.Border.all(color: _cBorder, width: 0.6),
                                  borderRadius: pw.BorderRadius.circular(4),
                                ),
                                child: pw.Column(
                                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                                  children: [
                                    pw.Row(
                                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                                      children: [
                                        pw.Text(
                                          fases[row * 3 + col]['num']!,
                                          style: pw.TextStyle(fontSize: 7, color: _cPrimary, fontWeight: pw.FontWeight.bold),
                                        ),
                                        pw.Container(
                                          width: 3.5,
                                          height: 3.5,
                                          decoration: pw.BoxDecoration(color: _cPrimary, shape: pw.BoxShape.circle),
                                        ),
                                      ],
                                    ),
                                    pw.SizedBox(height: 2),
                                    pw.Text(
                                      fases[row * 3 + col]['title']!,
                                      style: pw.TextStyle(fontSize: 7.5, fontWeight: pw.FontWeight.bold, color: _cDark),
                                    ),
                                    pw.SizedBox(height: 1.5),
                                    pw.Text(
                                      fases[row * 3 + col]['sub']!,
                                      style: pw.TextStyle(fontSize: 6.5, color: _cMuted, height: 1.2),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            if (col < 2) pw.SizedBox(width: 6),
                          ],
                        ],
                      ),
                    ],
                  ],
                ),
                pw.SizedBox(height: 8),

                // Barra com 4 Métricas de Validação do Nicho
                pw.Row(
                  children: [
                    _miniMetric('SCORE VALIDAÇÃO', '${d.totalNicheScore}/50', _cPrimary),
                    pw.SizedBox(width: 6),
                    _miniMetric('SETUP INICIAL', 'R\$ ${d.finalSetup}', _cDark),
                    pw.SizedBox(width: 6),
                    _miniMetric('RECURSÃO / MRR', 'R\$ ${d.finalMrr}', _cDark),
                    pw.SizedBox(width: 6),
                    _miniMetric('PRODUTIZAÇÃO', '${d.productizationPct}%', _cPurple),
                  ],
                ),
              ],
            ),
            _pageFooter(2, nicho: d.nomeNicho),
          ],
        );
      },
    );
  }

  // ==========================================================================
  // PÁGINA 3: 01 PESQUISA DE MERCADO
  // ==========================================================================
  static pw.Page _buildPage3PesquisaMercado(PlaybookData d) {
    return pw.Page(
      pageTheme: _darkPageTheme,
      build: (context) {
        final nichoAtivo = d.nomeNicho.isNotEmpty ? d.nomeNicho : (d.hip1.isNotEmpty ? d.hip1 : 'Nicho Validado');

        return pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                _pageHeader(
                  '01',
                  'Pesquisa de Mercado',
                  'Análise e validação aprofundada de indicadores para o nicho de foco.',
                ),

                // Card: Nicho Validado em Foco
                pw.Container(
                  width: double.infinity,
                  padding: const pw.EdgeInsets.all(12),
                  decoration: pw.BoxDecoration(
                    color: _cPurpleLight,
                    border: pw.Border.all(color: _cPurpleBorder, width: 0.8),
                    borderRadius: pw.BorderRadius.circular(6),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        children: [
                          pw.Text(
                            'NICHO EM FOCO · ESTRATÉGIA ÚNICA',
                            style: pw.TextStyle(fontSize: 7.5, color: _cMuted, letterSpacing: 1),
                          ),
                          pw.Container(
                            padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: pw.BoxDecoration(
                              color: _cPrimary,
                              borderRadius: pw.BorderRadius.circular(3),
                            ),
                            child: pw.Text(
                              'VALIDADO',
                              style: pw.TextStyle(fontSize: 6.5, fontWeight: pw.FontWeight.bold, color: PdfColors.white),
                            ),
                          ),
                        ],
                      ),
                      pw.SizedBox(height: 4),
                      pw.Text(
                        nichoAtivo,
                        style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold, color: _cDark),
                      ),
                      pw.SizedBox(height: 4),
                      pw.Text(
                        'Playbook estratégico orientado a um único nicho com alto valor percebido e decisores acessíveis.',
                        style: pw.TextStyle(fontSize: 7.5, color: _cBody),
                      ),
                    ],
                  ),
                ),
                pw.SizedBox(height: 12),

                // A · MERCADO EM ANÁLISE
                _sectionTag('A · MERCADO EM ANÁLISE'),
                pw.Container(
                  width: double.infinity,
                  padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: pw.BoxDecoration(
                    color: _cCardBg,
                    border: pw.Border.all(color: _cBorder, width: 0.6),
                    borderRadius: pw.BorderRadius.circular(4),
                  ),
                  child: pw.Row(
                    children: [
                      pw.Text(
                        'SEGMENTO ALVO: ',
                        style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: _cPrimary),
                      ),
                      pw.Text(
                        nichoAtivo,
                        style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: _cDark),
                      ),
                      pw.Spacer(),
                      pw.Text(
                        'Critério: Prestadores com capacidade de investimento',
                        style: pw.TextStyle(fontSize: 7, color: _cMuted, fontStyle: pw.FontStyle.italic),
                      ),
                    ],
                  ),
                ),
                pw.SizedBox(height: 12),

                // B · MARKET DATA (Tabela com 8 indicadores consolidados)
                _sectionTag('B · MARKET DATA'),
                pw.TableHelper.fromTextArray(
                  border: pw.TableBorder.all(color: _cBorder, width: 0.6),
                  headerStyle: pw.TextStyle(fontSize: 7.5, fontWeight: pw.FontWeight.bold, color: _cDark),
                  cellStyle: pw.TextStyle(fontSize: 7.5, color: _cBody),
                  headerDecoration: pw.BoxDecoration(color: _cCardBg),
                  headers: ['CRITÉRIO DE MERCADO', 'DADOS CONSOLIDADOS ($nichoAtivo)', 'STATUS / DIAGNÓSTICO'],
                  data: [
                    ['Nº de empresas', d.mdNumEmpresas, 'Volume suficiente para escala comercial'],
                    ['Crescimento do mercado', d.mdCrescimento, 'Setor em expansão contínua'],
                    ['Receita média anual', d.mdReceitaMedia, 'Faturamento compatível com solução'],
                    ['Ticket médio / AOV', d.mdTicketMedio, 'Margem saudável para setup recorrente'],
                    ['LTV estimado', d.mdLtv, 'Retenção e valor de ciclo de vida alto'],
                    ['Facilidade de encontrar', d.mdFacilidadeEncontrar, 'Mapeamento direto por canais e scraping'],
                    ['Facilidade de reuniões', d.mdFacilidadeReunioes, 'Decisores acessíveis via outbound'],
                    ['Potencial econômico', d.mdPotencialEconomico, 'Alto ROI e poder de absorção'],
                  ],
                ),
              ],
            ),
            _pageFooter(3),
          ],
        );
      },
    );
  }

  // ==========================================================================
  // PÁGINA 4: 01 PESQUISA DE MERCADO — MONEY GAP
  // ==========================================================================
  static pw.Page _buildPage4MoneyGap(PlaybookData d) {
    return pw.Page(
      pageTheme: _darkPageTheme,
      build: (context) {
        return pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                _pageHeader(
                  '01.1',
                  'Money Gap & Diagnóstico Financeiro',
                  'Investigação profunda de gargalos operacionais e vazamentos de receita do nicho.',
                ),
                pw.Container(
                  width: double.infinity,
                  padding: const pw.EdgeInsets.all(8),
                  decoration: pw.BoxDecoration(
                    color: _cCardBg,
                    border: pw.Border.all(color: _cBorder, width: 0.6),
                    borderRadius: pw.BorderRadius.circular(4),
                  ),
                  child: pw.Text(
                    'Filtro GrowthAI: priorize empresas financeiramente saudáveis, clientes de alto valor, problemas caros e processos dependentes de tarefas manuais.',
                    style: pw.TextStyle(fontSize: 7.5, color: _cMuted, fontStyle: pw.FontStyle.italic),
                  ),
                ),
                pw.SizedBox(height: 12),

                // C · MONEY GAP
                _sectionTag('C · MONEY GAP'),
                pw.Text(
                  'Diagnóstico de onde o dinheiro está sendo perdido neste nicho e onde a IA gera alavancagem.',
                  style: pw.TextStyle(fontSize: 8.5, color: _cMuted),
                ),
                pw.SizedBox(height: 10),

                // Grid 2 colunas com as perguntas de Money Gap
                pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Expanded(
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          _fieldBox('Onde o dinheiro está sendo perdido?', d.mgOndeDinheiroPerdido, minHeight: 46),
                          _fieldBox('Como essas empresas geram clientes hoje?', d.mgComoGeramClientes, minHeight: 46),
                          _fieldBox('Onde existe perda de oportunidade?', d.mgPerdaOportunidade, minHeight: 46),
                          _fieldBox('O que ainda depende de processos manuais?', d.mgProcessosManuais, minHeight: 46),
                        ],
                      ),
                    ),
                    pw.SizedBox(width: 12),
                    pw.Expanded(
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          _fieldBox('Onde leads, vendas ou receita escapam?', d.mgOndeLeadsEscapam, minHeight: 52),
                          _fieldBox('Qual problema aparece repetidamente?', d.mgProblemaRepetido, minHeight: 40),
                          // Caixa destacada para o problema mais caro
                          pw.Container(
                            padding: const pw.EdgeInsets.all(10),
                            decoration: pw.BoxDecoration(
                              color: _cPrimaryLight,
                              border: pw.Border.all(color: _cPrimaryBorder, width: 1),
                              borderRadius: pw.BorderRadius.circular(6),
                            ),
                            child: pw.Column(
                              crossAxisAlignment: pw.CrossAxisAlignment.start,
                              children: [
                                pw.Text(
                                  'Qual desses problemas parece mais caro para o negócio?',
                                  style: pw.TextStyle(
                                    fontSize: 8.5,
                                    fontWeight: pw.FontWeight.bold,
                                    color: _cPrimary,
                                  ),
                                ),
                                pw.SizedBox(height: 4),
                                pw.Text(
                                  d.mgProblemaMaisCaro.isEmpty
                                      ? 'O orçamento de alto valor que não fecha.'
                                      : d.mgProblemaMaisCaro,
                                  style: pw.TextStyle(fontSize: 7.5, color: _cDark, height: 1.3),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
            _pageFooter(4),
          ],
        );
      },
    );
  }

  // ==========================================================================
  // PÁGINA 5: 02 ESCOLHA DO NICHO
  // ==========================================================================
  static pw.Page _buildPage5EscolhaNicho(PlaybookData d) {
    return pw.Page(
      pageTheme: _darkPageTheme,
      build: (context) {
        final criterios = [
          {'nome': 'Mercado grande', 'valor': d.scMercadoGrande},
          {'nome': 'Mercado crescendo', 'valor': d.scMercadoCrescendo},
          {'nome': 'Capacidade financeira', 'valor': d.scCapacidadeFinanceira},
          {'nome': 'Dor frequente', 'valor': d.scDorFrequente},
          {'nome': 'Dor financeiramente relevante', 'valor': d.scDorRelevante},
          {'nome': 'Fácil de encontrar empresas', 'valor': d.scFacilEncontrar},
          {'nome': 'Fácil de gerar reuniões', 'valor': d.scFacilReunioes},
          {'nome': 'Valor gerado é mensurável', 'valor': d.scValorMensuravel},
          {'nome': 'IA consegue fechar o gap', 'valor': d.scIaFechaGap},
          {'nome': 'Potencial de recorrência', 'valor': d.scPotencialRecorrencia},
        ];

        return pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                _pageHeader(
                  '02',
                  'Escolha do Nicho',
                  'Não escolha pelo que parece interessante. Escolha pela combinação de oportunidade, dor e economics.',
                ),

                // Card: O desenho da sua avaliação
                pw.Container(
                  width: double.infinity,
                  padding: const pw.EdgeInsets.all(12),
                  decoration: pw.BoxDecoration(
                    color: _cPurpleLight,
                    border: pw.Border.all(color: _cPurpleBorder, width: 0.8),
                    borderRadius: pw.BorderRadius.circular(6),
                  ),
                  child: pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(
                            'TRANSFORME INTUIÇÃO EM CRITÉRIO.',
                            style: pw.TextStyle(fontSize: 7.5, color: _cMuted, letterSpacing: 1),
                          ),
                          pw.SizedBox(height: 2),
                          pw.Text(
                            'O desenho da sua avaliação',
                            style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold, color: _cDark),
                          ),
                          pw.SizedBox(height: 8),
                          pw.Text(
                            'Tamanho · Crescimento · Capacidade · Frequência · Impacto\nAcesso · Reuniões · Medição · Aderência IA · Recorrência',
                            style: pw.TextStyle(fontSize: 8, color: _cMuted, height: 1.4),
                          ),
                        ],
                      ),
                      pw.Container(
                        padding: const pw.EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        decoration: pw.BoxDecoration(
                          color: _cCardBg,
                          border: pw.Border.all(color: _cPrimary, width: 1.2),
                          borderRadius: pw.BorderRadius.circular(6),
                        ),
                        child: pw.Column(
                          children: [
                            pw.Text('SEU NICHO', style: pw.TextStyle(fontSize: 7.5, color: _cMuted)),
                            pw.Text(d.nomeNicho, style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: _cDark)),
                            pw.SizedBox(height: 4),
                            pw.Text(
                              '${d.totalNicheScore}/50',
                              style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold, color: _cPrimary),
                            ),
                            pw.Text('10 de 10 critérios avaliados', style: pw.TextStyle(fontSize: 6.5, color: _cMuted)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                pw.SizedBox(height: 12),

                // A · NICHE SCORE
                _sectionTag('A · NICHE SCORE — AVALIE CADA CRITÉRIO DE 1 A 5'),
                for (final item in criterios)
                  pw.Container(
                    margin: const pw.EdgeInsets.only(bottom: 5),
                    padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: pw.BoxDecoration(
                      color: _cCardBg,
                      border: pw.Border.all(color: _cBorder, width: 0.6),
                      borderRadius: pw.BorderRadius.circular(4),
                    ),
                    child: pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Text(
                          item['nome'] as String,
                          style: pw.TextStyle(fontSize: 8.5, color: _cDark),
                        ),
                        pw.Row(
                          children: [
                            for (int n = 1; n <= 5; n++)
                              pw.Container(
                                margin: const pw.EdgeInsets.only(left: 4),
                                width: 16,
                                height: 16,
                                alignment: pw.Alignment.center,
                                decoration: pw.BoxDecoration(
                                  color: (item['valor'] as int) == n ? _cPrimary : _cCardBg,
                                  border: pw.Border.all(
                                    color: (item['valor'] as int) == n ? _cPrimary : _cBorder,
                                    width: 0.8,
                                  ),
                                  borderRadius: pw.BorderRadius.circular(3),
                                ),
                                child: pw.Text(
                                  '$n',
                                  style: pw.TextStyle(
                                    fontSize: 7.5,
                                    fontWeight: pw.FontWeight.bold,
                                    color: (item['valor'] as int) == n ? PdfColors.white : _cMuted,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                pw.SizedBox(height: 10),

                // Total
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: pw.BoxDecoration(
                    color: _cPrimaryLight,
                    border: pw.Border.all(color: _cPrimaryBorder, width: 1),
                    borderRadius: pw.BorderRadius.circular(4),
                  ),
                  child: pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Text(
                        'SCORE TOTAL',
                        style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold, color: _cPrimary),
                      ),
                      pw.Text(
                        '${d.totalNicheScore} / 50',
                        style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold, color: _cPrimary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            _pageFooter(5, nicho: d.nomeNicho),
          ],
        );
      },
    );
  }

  // ==========================================================================
  // PÁGINA 6: 02 ESCOLHA DO NICHO — DECISÃO & THE NICHE RULE
  // ==========================================================================
  static pw.Page _buildPage6DecisaoNicho(PlaybookData d) {
    return pw.Page(
      pageTheme: _darkPageTheme,
      build: (context) {
        return pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                _sectionTag('B · DECISÃO'),
                pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Expanded(
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          _fieldBox('Nicho escolhido', d.nomeNicho, minHeight: 28),
                          _fieldBox('Por que este mercado?', d.porQueEsteMercado, minHeight: 140),
                        ],
                      ),
                    ),
                    pw.SizedBox(width: 12),
                    pw.Expanded(
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          _fieldBox('ICP — quem exatamente compra dentro desse nicho?', d.icpDetalhado, minHeight: 110),
                          _fieldBox('Por que agora?', d.porQueAgora, minHeight: 70),
                        ],
                      ),
                    ),
                  ],
                ),
                pw.SizedBox(height: 16),

                // Card de Destaque: THE NICHE RULE
                pw.Container(
                  width: double.infinity,
                  padding: const pw.EdgeInsets.all(16),
                  decoration: pw.BoxDecoration(
                    color: _cPrimaryLight,
                    border: pw.Border.all(color: _cPrimaryBorder, width: 1.2),
                    borderRadius: pw.BorderRadius.circular(8),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.center,
                    children: [
                      pw.Text(
                        '* THE NICHE RULE',
                        style: pw.TextStyle(
                          fontSize: 9.5,
                          fontWeight: pw.FontWeight.bold,
                          color: _cPrimary,
                          letterSpacing: 1.5,
                        ),
                      ),
                      pw.SizedBox(height: 8),
                      pw.Text(
                        'DEMANDA × DOR × CAPACIDADE DE PAGAMENTO × FACILIDADE DE AQUISIÇÃO × POTENCIAL DE VALOR',
                        textAlign: pw.TextAlign.center,
                        style: pw.TextStyle(
                          fontSize: 8.5,
                          fontWeight: pw.FontWeight.bold,
                          color: _cDark,
                          letterSpacing: 0.5,
                        ),
                      ),
                      pw.SizedBox(height: 6),
                      pw.Text(
                        'O melhor nicho não é necessariamente o mais popular. É aquele em que essas variáveis se alinham melhor.',
                        textAlign: pw.TextAlign.center,
                        style: pw.TextStyle(fontSize: 8, color: _cMuted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            _pageFooter(6, nicho: d.nomeNicho),
          ],
        );
      },
    );
  }

  // ==========================================================================
  // PÁGINA 7: 03 GAP ANALYSIS — DO PROBLEMA À CONSEQUÊNCIA
  // ==========================================================================
  static pw.Page _buildPage7GapAnalysisVisao(PlaybookData d) {
    return pw.Page(
      pageTheme: _darkPageTheme,
      build: (context) {
        return pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                _pageHeader(
                  '03',
                  'Gap Analysis',
                  'Antes de construir a solução, entenda profundamente o que precisa ser corrigido.',
                ),

                // Card: Do problema à consequência
                pw.Container(
                  width: double.infinity,
                  padding: const pw.EdgeInsets.all(14),
                  decoration: pw.BoxDecoration(
                    color: _cPurpleLight,
                    border: pw.Border.all(color: _cPurpleBorder, width: 0.8),
                    borderRadius: pw.BorderRadius.circular(6),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'ENCONTRE A ORIGEM DA PERDA.',
                        style: pw.TextStyle(fontSize: 7.5, color: _cMuted, letterSpacing: 1),
                      ),
                      pw.SizedBox(height: 2),
                      pw.Text(
                        'Do problema à consequência',
                        style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold, color: _cDark),
                      ),
                      pw.SizedBox(height: 12),

                      // 3 blocos horizontais conectados com estilo dark limpo
                      pw.Row(
                        children: [
                          pw.Expanded(
                            child: pw.Container(
                              padding: const pw.EdgeInsets.all(10),
                              decoration: pw.BoxDecoration(
                                color: _cCardBg,
                                border: pw.Border.all(color: _cBorder, width: 0.8),
                                borderRadius: pw.BorderRadius.circular(4),
                              ),
                              child: pw.Column(
                                crossAxisAlignment: pw.CrossAxisAlignment.start,
                                children: [
                                  pw.Text('1 · O PROBLEMA', style: pw.TextStyle(fontSize: 7.5, fontWeight: pw.FontWeight.bold, color: _cPrimary)),
                                  pw.SizedBox(height: 4),
                                  pw.Text(
                                    d.gapProblema.isEmpty
                                        ? 'O paciente faz a avaliação, recebe o orçamento de alto valor, diz "vou pensar" e ninguém da clínica retoma o contato.'
                                        : d.gapProblema,
                                    style: pw.TextStyle(fontSize: 7.5, color: _cBody, height: 1.3),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          pw.Padding(
                            padding: const pw.EdgeInsets.symmetric(horizontal: 6),
                            child: pw.Text('>', style: pw.TextStyle(fontSize: 10, color: _cPrimary, fontWeight: pw.FontWeight.bold)),
                          ),
                          pw.Expanded(
                            child: pw.Container(
                              padding: const pw.EdgeInsets.all(10),
                              decoration: pw.BoxDecoration(
                                color: _cCardBg,
                                border: pw.Border.all(color: _cBorder, width: 0.8),
                                borderRadius: pw.BorderRadius.circular(4),
                              ),
                              child: pw.Column(
                                crossAxisAlignment: pw.CrossAxisAlignment.start,
                                children: [
                                  pw.Text('2 · EFEITO IMEDIATO', style: pw.TextStyle(fontSize: 7.5, fontWeight: pw.FontWeight.bold, color: _cPurple)),
                                  pw.SizedBox(height: 4),
                                  pw.Text(
                                    d.chainOrdem1.isEmpty
                                        ? 'O orçamento fica parado. O lead esfria em poucos dias e começa a pesquisar concorrentes.'
                                        : d.chainOrdem1,
                                    style: pw.TextStyle(fontSize: 7.5, color: _cBody, height: 1.3),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          pw.Padding(
                            padding: const pw.EdgeInsets.symmetric(horizontal: 6),
                            child: pw.Text('>', style: pw.TextStyle(fontSize: 10, color: _cPrimary, fontWeight: pw.FontWeight.bold)),
                          ),
                          pw.Expanded(
                            child: pw.Container(
                              padding: const pw.EdgeInsets.all(10),
                              decoration: pw.BoxDecoration(
                                color: _cCardBg,
                                border: pw.Border.all(color: _cBorder, width: 0.8),
                                borderRadius: pw.BorderRadius.circular(4),
                              ),
                              child: pw.Column(
                                crossAxisAlignment: pw.CrossAxisAlignment.start,
                                children: [
                                  pw.Text('3 · IMPACTO FINAL', style: pw.TextStyle(fontSize: 7.5, fontWeight: pw.FontWeight.bold, color: PdfColor.fromHex('#F87171'))),
                                  pw.SizedBox(height: 4),
                                  pw.Text(
                                    d.chainOrdem3.isEmpty
                                        ? 'Faturamento imprevisível, margem comprimida e alta dependência de canais caros de aquisição.'
                                        : d.chainOrdem3,
                                    style: pw.TextStyle(fontSize: 7.5, color: _cBody, height: 1.3),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      pw.SizedBox(height: 8),
                      pw.Text(
                        'Conecte o que acontece hoje ao impacto que vale resolver.',
                        style: pw.TextStyle(fontSize: 7.5, color: _cMuted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            _pageFooter(7, nicho: d.nomeNicho),
          ],
        );
      },
    );
  }

  // ==========================================================================
  // PÁGINA 8: 03 GAP ANALYSIS — DETALHES, THE OLD WAY & PROVAS
  // ==========================================================================
  static pw.Page _buildPage8GapAnalysisDetalhes(PlaybookData d) {
    return pw.Page(
      pageTheme: _darkPageTheme,
      build: (context) {
        return pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    // Coluna Esquerda: A · PROBLEMA Nº 1 & C · CONSEQUENCE CHAIN
                    pw.Expanded(
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          _sectionTag('A · PROBLEMA Nº 1'),
                          _fieldBox('Qual problema vamos atacar?', d.gapProblema, minHeight: 32),
                          _fieldBox('Em que momento da jornada ele acontece?', d.gapMomento, minHeight: 28),
                          _fieldBox('O que a empresa perde quando isso acontece?', d.gapPerda, minHeight: 34),
                          _fieldBox('Como o mercado tenta resolver isso hoje?', d.gapTentativaAtual, minHeight: 34),
                          _fieldBox('Por que o processo atual é insuficiente?', d.gapPorQueInsuficiente, minHeight: 34),

                          pw.SizedBox(height: 6),
                          _sectionTag('C · CONSEQUENCE CHAIN'),
                          _fieldBox('1ª ORDEM: O que acontece imediatamente?', d.chainOrdem1, minHeight: 24),
                          pw.Center(child: pw.Text('v', style: pw.TextStyle(fontSize: 7, color: _cPrimary, fontWeight: pw.FontWeight.bold))),
                          _fieldBox('2ª ORDEM: O que esse problema passa a causar?', d.chainOrdem2, minHeight: 24),
                          pw.Center(child: pw.Text('v', style: pw.TextStyle(fontSize: 7, color: _cPrimary, fontWeight: pw.FontWeight.bold))),
                          _fieldBox('3ª ORDEM: Qual é a consequência final para o negócio?', d.chainOrdem3, minHeight: 24),
                        ],
                      ),
                    ),
                    pw.SizedBox(width: 14),

                    // Coluna Direita: B · THE OLD WAY & D · PROVA
                    pw.Expanded(
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          _sectionTag('B · THE OLD WAY'),
                          _fieldBox('Método atual — o que fazem hoje?', d.oldWayMetodo, minHeight: 36),
                          _fieldBox('Ineficiência — por que isso não funciona bem?', d.oldWayIneficiencia, minHeight: 44),
                          _fieldBox('Impacto financeiro — onde aparece a perda?', d.oldWayImpactoFinanceiro, minHeight: 48),

                          pw.SizedBox(height: 8),
                          _sectionTag('D · PROVA'),
                          _fieldBox('Dado / benchmark', d.proofDadoBenchmark, minHeight: 46),
                          _fieldBox('Caso / exemplo', d.proofCasoExemplo, minHeight: 30),
                          _fieldBox('Evidência encontrada no mercado', d.proofEvidenciaMercado, minHeight: 110),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
            _pageFooter(8, nicho: d.nomeNicho),
          ],
        );
      },
    );
  }

  // ==========================================================================
  // PÁGINA 9: 04 AI GROWTH INFRASTRUCTURE — VISÃO GERAL
  // ==========================================================================
  static pw.Page _buildPage9InfraVisao(PlaybookData d) {
    return pw.Page(
      pageTheme: _darkPageTheme,
      build: (context) {
        return pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                _pageHeader(
                  '04',
                  'AI Growth Infrastructure',
                  'Converta o gap em uma infraestrutura que produza um resultado de negócio.',
                ),

                // Card: Sua infraestrutura em uma visão
                pw.Container(
                  width: double.infinity,
                  padding: const pw.EdgeInsets.all(14),
                  decoration: pw.BoxDecoration(
                    color: _cPurpleLight,
                    border: pw.Border.all(color: _cPurpleBorder, width: 0.8),
                    borderRadius: pw.BorderRadius.circular(6),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'FAÇA O RESULTADO APARECER NO FLUXO.',
                        style: pw.TextStyle(fontSize: 7.5, color: _cMuted, letterSpacing: 1),
                      ),
                      pw.SizedBox(height: 2),
                      pw.Text(
                        'Sua infraestrutura em uma visão',
                        style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold, color: _cDark),
                      ),
                      pw.SizedBox(height: 12),

                      // 5 blocos horizontais conectados com estilo dark limpo
                      pw.Row(
                        children: [
                          _infraStepCard('01 · ENTRADA', d.tfInput, 0),
                          pw.Padding(padding: const pw.EdgeInsets.symmetric(horizontal: 4), child: pw.Text('>', style: pw.TextStyle(fontSize: 8, color: _cPrimary, fontWeight: pw.FontWeight.bold))),
                          _infraStepCard('02 · INTELIGÊNCIA', d.tfIntelligence, 1),
                          pw.Padding(padding: const pw.EdgeInsets.symmetric(horizontal: 4), child: pw.Text('>', style: pw.TextStyle(fontSize: 8, color: _cPrimary, fontWeight: pw.FontWeight.bold))),
                          _infraStepCard('03 · AUTOMAÇÃO', d.tfAutomation, 2),
                          pw.Padding(padding: const pw.EdgeInsets.symmetric(horizontal: 4), child: pw.Text('>', style: pw.TextStyle(fontSize: 8, color: _cPrimary, fontWeight: pw.FontWeight.bold))),
                          _infraStepCard('04 · AÇÃO', d.tfAction, 3),
                          pw.Padding(padding: const pw.EdgeInsets.symmetric(horizontal: 4), child: pw.Text('>', style: pw.TextStyle(fontSize: 8, color: _cPrimary, fontWeight: pw.FontWeight.bold))),
                          _infraStepCard('05 · RESULTADO', d.tfOutput, 4),
                        ],
                      ),
                      pw.SizedBox(height: 8),
                      pw.Text(
                        'As cinco etapas abaixo refletem o desenho que você preencher.',
                        style: pw.TextStyle(fontSize: 7.5, color: _cMuted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            _pageFooter(9, nicho: d.nomeNicho),
          ],
        );
      },
    );
  }

  static pw.Widget _infraStepCard(String title, String content, int index) {
    return pw.Expanded(
      child: pw.Container(
        padding: const pw.EdgeInsets.all(8),
        decoration: pw.BoxDecoration(
          color: _cCardBg,
          border: pw.Border.all(color: _cBorder, width: 0.8),
          borderRadius: pw.BorderRadius.circular(4),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(title, style: pw.TextStyle(fontSize: 7, fontWeight: pw.FontWeight.bold, color: _cPrimary)),
            pw.SizedBox(height: 4),
            pw.Text(
              content.isEmpty ? '-' : content,
              maxLines: 4,
              style: pw.TextStyle(fontSize: 6.5, color: _cBody, height: 1.2),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================================================
  // PÁGINA 10: 04 AI GROWTH INFRASTRUCTURE — TRANSFORMATION FLOW & TECH STACK
  // ==========================================================================
  static pw.Page _buildPage10InfraDetalhes(PlaybookData d) {
    return pw.Page(
      pageTheme: _darkPageTheme,
      build: (context) {
        return pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                _sectionTag('A · TRANSFORMATION FLOW'),
                // 5 colunas detalhadas
                pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    _flowColumn('INPUT', 'O que entra no sistema?', d.tfInput),
                    pw.SizedBox(width: 6),
                    _flowColumn('INTELLIGENCE', 'O que a IA identifica?', d.tfIntelligence),
                    pw.SizedBox(width: 6),
                    _flowColumn('AUTOMATION', 'O que acontece no piloto?', d.tfAutomation),
                    pw.SizedBox(width: 6),
                    _flowColumn('ACTION', 'Qual ação é executada?', d.tfAction),
                    pw.SizedBox(width: 6),
                    _flowColumn('OUTPUT', 'Qual resultado é produzido?', d.tfOutput),
                  ],
                ),
                pw.SizedBox(height: 14),

                pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    // B · AI USE CASE
                    pw.Expanded(
                      flex: 3,
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          _sectionTag('B · AI USE CASE'),
                          _fieldBox('Qual é o papel específico da IA? Qual gargalo ela elimina?', d.aiPapelEspecifico, minHeight: 34),
                          _fieldBox('Qual ação antes manual passa a ser automatizada?', d.aiAcaoAutomatizada, minHeight: 34),
                          _fieldBox('Por que esse mecanismo é superior ao processo atual?', d.aiPorQueSuperior, minHeight: 38),
                          pw.Row(
                            children: [
                              pw.Text('Proposta de valor já validada?  ', style: pw.TextStyle(fontSize: 8, color: _cDark)),
                              pw.Text('Sim', style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: _cPrimary)),
                              pw.SizedBox(width: 24),
                              pw.Text('Existe case ou evidência?  ', style: pw.TextStyle(fontSize: 8, color: _cDark)),
                              pw.Text('Sim', style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: _cPrimary)),
                            ],
                          ),
                        ],
                      ),
                    ),
                    pw.SizedBox(width: 14),

                    // C · TECH STACK
                    pw.Expanded(
                      flex: 2,
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          _sectionTag('C · TECH STACK'),
                          pw.Container(
                            padding: const pw.EdgeInsets.all(10),
                            decoration: pw.BoxDecoration(
                              color: _cCardBg,
                              border: pw.Border.all(color: _cBorder, width: 0.8),
                              borderRadius: pw.BorderRadius.circular(6),
                            ),
                            child: pw.Column(
                              children: [
                                _techStackRow('CRM / System of Record', d.tsCrm, d.tsCrmDesc),
                                _techStackRow('AI / Agent', d.tsAiAgent, d.tsAiAgentDesc),
                                _techStackRow('Automation', d.tsAutomation, d.tsAutomationDesc),
                                _techStackRow('Data / Knowledge', d.tsDataKnowledge, d.tsDataKnowledgeDesc),
                                _techStackRow('Integrations', d.tsIntegrations, d.tsIntegrationsDesc),
                                _techStackRow('Reporting', d.tsReporting, d.tsReportingDesc),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
            _pageFooter(10, nicho: d.nomeNicho),
          ],
        );
      },
    );
  }

  static pw.Widget _flowColumn(String header, String subtitle, String content) {
    return pw.Expanded(
      child: pw.Container(
        constraints: const pw.BoxConstraints(minHeight: 190),
        padding: const pw.EdgeInsets.all(8),
        decoration: pw.BoxDecoration(
          color: _cCardBg,
          border: pw.Border.all(color: _cBorder, width: 0.8),
          borderRadius: pw.BorderRadius.circular(4),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(header, style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: _cPrimary)),
            pw.Text(subtitle, style: pw.TextStyle(fontSize: 6.5, color: _cMuted)),
            pw.SizedBox(height: 6),
            pw.Text(
              content.isEmpty ? '-' : content,
              style: pw.TextStyle(fontSize: 6.8, color: _cBody, height: 1.3),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================================================
  // PÁGINA 11: 05 PRODUTIZAÇÃO
  // ==========================================================================
  static pw.Page _buildPage11Produtizacao(PlaybookData d) {
    return pw.Page(
      pageTheme: _darkPageTheme,
      build: (context) {
        return pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                _pageHeader(
                  '05',
                  'Produtização',
                  'Build once. Deploy many. Comunica escala — não velocidade.',
                ),

                // Card: Um sistema, diferentes clientes
                pw.Container(
                  width: double.infinity,
                  padding: const pw.EdgeInsets.all(12),
                  decoration: pw.BoxDecoration(
                    color: _cPurpleLight,
                    border: pw.Border.all(color: _cPurpleBorder, width: 0.8),
                    borderRadius: pw.BorderRadius.circular(6),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text('CONSTRUA A BASE. ADAPTE O CONTEXTO.', style: pw.TextStyle(fontSize: 7.5, color: _cMuted, letterSpacing: 1)),
                      pw.SizedBox(height: 2),
                      pw.Text('Um sistema, diferentes clientes', style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold, color: _cDark)),
                      pw.SizedBox(height: 8),
                      pw.Text('ESTRUTURA REUTILIZÁVEL: 10 componentes escolhidos', style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: _cPrimary)),
                      pw.Text(
                        'Estrutura do CRM · Workflows · Automações · Prompt Master · AI Agent · Knowledge Base · Templates · Integrações-base · Dashboard / Reporting · SOPs / Checklists',
                        style: pw.TextStyle(fontSize: 7.5, color: _cMuted),
                      ),
                      pw.SizedBox(height: 10),
                      pw.Row(
                        children: [
                          _varCard('VARIÁVEL 01', d.cvVariavel1),
                          pw.SizedBox(width: 6),
                          _varCard('VARIÁVEL 02', d.cvVariavel2),
                          pw.SizedBox(width: 6),
                          _varCard('VARIÁVEL 03', d.cvVariavel3),
                          pw.SizedBox(width: 6),
                          _varCard('VARIÁVEL 04', d.cvVariavel4),
                        ],
                      ),
                    ],
                  ),
                ),
                pw.SizedBox(height: 14),

                // Core assets & client variables
                pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Expanded(
                      flex: 3,
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          _sectionTag('A · CORE ASSETS — O QUE SERÁ CONSTRUÍDO UMA ÚNICA VEZ?'),
                          pw.Row(
                            children: [
                              pw.Expanded(
                                child: pw.Column(
                                  children: [
                                    _checkRow('Estrutura do CRM', d.caCrmStructure),
                                    _checkRow('Automações', d.caAutomations),
                                    _checkRow('AI Agent', d.caAiAgent),
                                    _checkRow('Templates', d.caTemplates),
                                    _checkRow('Dashboard / Reporting', d.caDashboardReporting),
                                  ],
                                ),
                              ),
                              pw.Expanded(
                                child: pw.Column(
                                  children: [
                                    _checkRow('Workflows', d.caWorkflows),
                                    _checkRow('Prompt Master', d.caPromptMaster),
                                    _checkRow('Knowledge Base', d.caKnowledgeBase),
                                    _checkRow('Integrações-base', d.caBaseIntegrations),
                                    _checkRow('SOPs / Checklists', d.caSopsChecklists),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          if (d.caOutro.isNotEmpty) ...[
                            pw.SizedBox(height: 6),
                            _fieldBox('Outro', d.caOutro, minHeight: 20),
                          ],
                        ],
                      ),
                    ),
                    pw.SizedBox(width: 14),
                    pw.Expanded(
                      flex: 2,
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          _sectionTag('B · CLIENT VARIABLES'),
                          _fieldBox('01', d.cvVariavel1, minHeight: 18),
                          _fieldBox('02', d.cvVariavel2, minHeight: 18),
                          _fieldBox('03', d.cvVariavel3, minHeight: 18),
                          _fieldBox('04', d.cvVariavel4, minHeight: 18),
                        ],
                      ),
                    ),
                  ],
                ),
                pw.SizedBox(height: 10),

                // C · DEPLOYMENT LOGIC
                _sectionTag('C · DEPLOYMENT LOGIC'),
                pw.Column(
                  children: [
                    _stepItem('01', 'Duplicar a estrutura-base'),
                    _stepItem('02', 'Inserir dados e contexto do cliente'),
                    _stepItem('03', 'Conectar contas e fontes de dados'),
                    _stepItem('04', 'Configurar variáveis específicas'),
                    _stepItem('05', 'Validar o funcionamento'),
                  ],
                ),
              ],
            ),
            _pageFooter(11, nicho: d.nomeNicho),
          ],
        );
      },
    );
  }

  static pw.Widget _varCard(String tag, String text) {
    return pw.Expanded(
      child: pw.Container(
        padding: const pw.EdgeInsets.all(6),
        decoration: pw.BoxDecoration(
          color: _cCardBg,
          border: pw.Border.all(color: _cBorder, width: 0.8),
          borderRadius: pw.BorderRadius.circular(4),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(tag, style: pw.TextStyle(fontSize: 6, color: _cMuted)),
            pw.SizedBox(height: 2),
            pw.Text(text, style: pw.TextStyle(fontSize: 6.8, fontWeight: pw.FontWeight.bold, color: _cDark)),
          ],
        ),
      ),
    );
  }

  static pw.Widget _stepItem(String num, String title) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 4),
      padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: pw.BoxDecoration(
        color: _cCardBg,
        border: pw.Border.all(color: _cBorder, width: 0.6),
        borderRadius: pw.BorderRadius.circular(4),
      ),
      child: pw.Row(
        children: [
          pw.Text(num, style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: _cPrimary)),
          pw.SizedBox(width: 8),
          pw.Text(title, style: pw.TextStyle(fontSize: 8, color: _cDark)),
        ],
      ),
    );
  }

  // ==========================================================================
  // PÁGINA 12: 06 LIBERAR A INFRAESTRUTURA — PRODUCTIZATION TEST
  // ==========================================================================
  static pw.Page _buildPage12LiberarInfra(PlaybookData d) {
    return pw.Page(
      pageTheme: _darkPageTheme,
      build: (context) {
        final pctOptions = ['20%', '40%', '60%', '80%', '90%+'];

        return pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                _pageHeader(
                  '06',
                  'Liberar a Infraestrutura',
                  'Productization Test: avalie a taxa de reaproveitamento e padronização do ativo para escala.',
                ),

                // Card explicativo: Princípio 80/20 da Produtização
                pw.Container(
                  width: double.infinity,
                  padding: const pw.EdgeInsets.all(12),
                  decoration: pw.BoxDecoration(
                    color: _cPurpleLight,
                    border: pw.Border.all(color: _cPurpleBorder, width: 0.8),
                    borderRadius: pw.BorderRadius.circular(6),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'A REGRA 80/20 DA PRODUTIZAÇÃO',
                        style: pw.TextStyle(fontSize: 7.5, color: _cMuted, letterSpacing: 1),
                      ),
                      pw.SizedBox(height: 3),
                      pw.Text(
                        'Se menos de 80% do sistema for reaproveitado, você vende horas, não produto.',
                        style: pw.TextStyle(fontSize: 10.5, fontWeight: pw.FontWeight.bold, color: _cDark),
                      ),
                      pw.SizedBox(height: 4),
                      pw.Text(
                        'Sua meta e econometria dependem de manter o core padronizado e limitar customizações a variáveis de contexto simples.',
                        style: pw.TextStyle(fontSize: 7.5, color: _cBody),
                      ),
                    ],
                  ),
                ),
                pw.SizedBox(height: 14),

                _sectionTag('A · PRODUCTIZATION TEST — QUANTO PODE SER PADRONIZADO?'),
                pw.Row(
                  children: [
                    for (final opt in pctOptions) ...[
                      pw.Container(
                        margin: const pw.EdgeInsets.only(right: 10),
                        padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                        decoration: pw.BoxDecoration(
                          color: d.productizationPct.contains(opt.replaceAll('%', '').replaceAll('+', ''))
                              ? _cPrimary
                              : _cCardBg,
                          border: pw.Border.all(
                            color: d.productizationPct.contains(opt.replaceAll('%', '').replaceAll('+', ''))
                                ? _cPrimary
                                : _cBorder,
                            width: 1,
                          ),
                          borderRadius: pw.BorderRadius.circular(5),
                        ),
                        child: pw.Text(
                          opt,
                          style: pw.TextStyle(
                            fontSize: 9.5,
                            fontWeight: pw.FontWeight.bold,
                            color: d.productizationPct.contains(opt.replaceAll('%', '').replaceAll('+', ''))
                                ? PdfColors.white
                                : _cDark,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                pw.SizedBox(height: 14),

                _sectionTag('B · IMPEDIMENTOS & GARGALOS DE ESCALA'),
                _fieldBox(
                  'O que ainda impede essa infraestrutura de ser altamente replicável?',
                  d.productizationImpediments,
                  minHeight: 120,
                ),
                pw.SizedBox(height: 10),

                // Pilares de Padronização
                _sectionTag('C · CHECKLIST DE PADRONIZAÇÃO IMEDIATA'),
                pw.Row(
                  children: [
                    pw.Expanded(
                      child: pw.Container(
                        padding: const pw.EdgeInsets.all(8),
                        decoration: pw.BoxDecoration(
                          color: _cCardBg,
                          border: pw.Border.all(color: _cBorder, width: 0.6),
                          borderRadius: pw.BorderRadius.circular(4),
                        ),
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            pw.Text('ARQUITETURA DESACOPLADA', style: pw.TextStyle(fontSize: 7, fontWeight: pw.FontWeight.bold, color: _cPrimary)),
                            pw.SizedBox(height: 2),
                            pw.Text('Dados do cliente isolados em schemas limpos e sem hardcode.', style: pw.TextStyle(fontSize: 6.5, color: _cMuted)),
                          ],
                        ),
                      ),
                    ),
                    pw.SizedBox(width: 8),
                    pw.Expanded(
                      child: pw.Container(
                        padding: const pw.EdgeInsets.all(8),
                        decoration: pw.BoxDecoration(
                          color: _cCardBg,
                          border: pw.Border.all(color: _cBorder, width: 0.6),
                          borderRadius: pw.BorderRadius.circular(4),
                        ),
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            pw.Text('TEMPO DE SETUP REDUZIDO', style: pw.TextStyle(fontSize: 7, fontWeight: pw.FontWeight.bold, color: _cPrimary)),
                            pw.SizedBox(height: 2),
                            pw.Text('Processo de ativação novo cliente executável em menos de 48h.', style: pw.TextStyle(fontSize: 6.5, color: _cMuted)),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            _pageFooter(12, nicho: d.nomeNicho),
          ],
        );
      },
    );
  }

  // ==========================================================================
  // PÁGINA 13: 06 MECANISMO ÚNICO
  // ==========================================================================
  static pw.Page _buildPage13MecanismoUnico(PlaybookData d) {
    return pw.Page(
      pageTheme: _darkPageTheme,
      build: (context) {
        return pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                _pageHeader(
                  '06',
                  'Mecanismo Único',
                  'Não venda ferramentas. Dê uma identidade própria à transformação.',
                ),

                // Card: A identidade da sua solução
                pw.Container(
                  width: double.infinity,
                  padding: const pw.EdgeInsets.all(12),
                  decoration: pw.BoxDecoration(
                    color: _cPurpleLight,
                    border: pw.Border.all(color: _cPurpleBorder, width: 0.8),
                    borderRadius: pw.BorderRadius.circular(6),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text('DÊ NOME À TRANSFORMAÇÃO.', style: pw.TextStyle(fontSize: 7.5, color: _cMuted, letterSpacing: 1)),
                      pw.SizedBox(height: 2),
                      pw.Text('A identidade da sua solução', style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold, color: _cDark)),
                      pw.SizedBox(height: 8),
                      pw.Text('SEU MECANISMO', style: pw.TextStyle(fontSize: 7.5, color: _cMuted)),
                      pw.Text(
                        d.nomeMecanismoFinal,
                        style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold, color: _cPrimary),
                      ),
                      pw.SizedBox(height: 4),
                      pw.Text(
                        '${d.oneLinerInput} > ${d.oneLinerResultado}',
                        style: pw.TextStyle(fontSize: 8, color: _cBody),
                      ),
                      pw.SizedBox(height: 6),
                      pw.Text('O nome ganha força quando explica como você produz o resultado.', style: pw.TextStyle(fontSize: 7.5, color: _cMuted)),
                    ],
                  ),
                ),
                pw.SizedBox(height: 12),

                // Name Mechanism & Why it's different
                pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Expanded(
                      flex: 2,
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          _sectionTag('A · NAME THE MECHANISM'),
                          _fieldBox('01', d.nomeMec1, minHeight: 18),
                          _fieldBox('02', d.nomeMec2, minHeight: 18),
                          _fieldBox('03', d.nomeMec3, minHeight: 18),
                          _fieldBox('04', d.nomeMec4, minHeight: 18),
                          _fieldBox('05', d.nomeMec5, minHeight: 18),

                          pw.SizedBox(height: 4),
                          _sectionTag('B · NOME ESCOLHIDO'),
                          pw.Container(
                            padding: const pw.EdgeInsets.all(8),
                            decoration: pw.BoxDecoration(
                              color: _cPrimaryLight,
                              border: pw.Border.all(color: _cPrimaryBorder, width: 1),
                              borderRadius: pw.BorderRadius.circular(4),
                            ),
                            child: pw.Column(
                              crossAxisAlignment: pw.CrossAxisAlignment.start,
                              children: [
                                pw.Text(d.nomeMecanismoFinal, style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: _cPrimary)),
                                pw.SizedBox(height: 4),
                                pw.Text('SYSTEM · ENGINE · PROTOCOL · OS · METHOD · FRAMEWORK', style: pw.TextStyle(fontSize: 6, color: _cMuted)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    pw.SizedBox(width: 14),
                    pw.Expanded(
                      flex: 3,
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          _sectionTag('C · WHY IT\'S DIFFERENT'),
                          _fieldBox('O que existe de novo nessa abordagem?', d.whyDiffNovo, minHeight: 52),
                          _fieldBox('O que torna a solução difícil de comparar diretamente?', d.whyDiffDificilComparar, minHeight: 52),
                          _fieldBox('Por que o cliente compraria isso em vez de "uma automação"?', d.whyDiffPorQueComprar, minHeight: 52),
                        ],
                      ),
                    ),
                  ],
                ),
                pw.SizedBox(height: 10),

                // D · ONE-LINER
                _sectionTag('D · ONE-LINER — COMO O MECANISMO FUNCIONA?'),
                pw.Container(
                  padding: const pw.EdgeInsets.all(10),
                  decoration: pw.BoxDecoration(
                    color: _cCardBg,
                    border: pw.Border.all(color: _cBorder, width: 0.8),
                    borderRadius: pw.BorderRadius.circular(6),
                  ),
                  child: pw.Text(
                    'O ${d.oneLinerMecanismo} utiliza ${d.oneLinerOQue} para transformar ${d.oneLinerInput} em ${d.oneLinerResultado}, sem depender de ${d.oneLinerMetodoAntigo}',
                    style: pw.TextStyle(fontSize: 8.5, color: _cDark, height: 1.4),
                  ),
                ),
              ],
            ),
            _pageFooter(13, nicho: d.nomeNicho),
          ],
        );
      },
    );
  }

  // ==========================================================================
  // PÁGINA 14: 07 OFERTA — PARTE 1
  // ==========================================================================
  static pw.Page _buildPage14OfertaParte1(PlaybookData d) {
    return pw.Page(
      pageTheme: _darkPageTheme,
      build: (context) {
        return pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                _pageHeader(
                  '07',
                  'Oferta',
                  'Transforme a infraestrutura em uma proposta de valor premium.',
                ),

                // Card: Sua oferta começa a tomar forma
                pw.Container(
                  width: double.infinity,
                  padding: const pw.EdgeInsets.all(12),
                  decoration: pw.BoxDecoration(
                    color: _cPurpleLight,
                    border: pw.Border.all(color: _cPurpleBorder, width: 0.8),
                    borderRadius: pw.BorderRadius.circular(6),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text('TORNE O VALOR FÁCIL DE ENTENDER.', style: pw.TextStyle(fontSize: 7.5, color: _cMuted, letterSpacing: 1)),
                      pw.SizedBox(height: 2),
                      pw.Text('Sua oferta começa a tomar forma', style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold, color: _cDark)),
                      pw.SizedBox(height: 10),
                      pw.Row(
                        children: [
                          _offerCard('PARA QUEM', d.promessaNicho),
                          pw.SizedBox(width: 8),
                          _offerCard('QUAL RESULTADO', d.promessaResultado),
                          pw.SizedBox(width: 8),
                          _offerCard('POR QUAL MECANISMO', d.promessaMecanismo),
                        ],
                      ),
                    ],
                  ),
                ),
                pw.SizedBox(height: 12),

                _sectionTag('A · THE PROMISE'),
                pw.Container(
                  padding: const pw.EdgeInsets.all(8),
                  decoration: pw.BoxDecoration(
                    color: _cCardBg,
                    border: pw.Border.all(color: _cBorder, width: 0.8),
                    borderRadius: pw.BorderRadius.circular(4),
                  ),
                  child: pw.Text(
                    'Nós ajudamos ${d.promessaNicho} a ${d.promessaResultado} por meio do ${d.promessaMecanismo} sem depender de ${d.promessaMetodoAntigo}',
                    style: pw.TextStyle(fontSize: 8.5, color: _cDark, height: 1.3),
                  ),
                ),
                pw.SizedBox(height: 10),

                pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    // B · VALUE EQUATION
                    pw.Expanded(
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          _sectionTag('B · VALUE EQUATION'),
                          _fieldBox('Problema que eliminamos', d.valueProblema, minHeight: 28),
                          _fieldBox('Resultado que criamos', d.valueResultado, minHeight: 28),
                          _fieldBox('Impacto financeiro potencial', d.valueImpactoFinanceiro, minHeight: 28),
                          _fieldBox('Por que isso importa agora?', d.valuePorQueAgora, minHeight: 28),
                        ],
                      ),
                    ),
                    pw.SizedBox(width: 14),

                    // C · WHAT THEY GET
                    pw.Expanded(
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          _sectionTag('C · WHAT THEY GET — ENTREGÁVEIS PRINCIPAIS'),
                          _fieldBox('01', d.wgDeliverable1, minHeight: 28),
                          _fieldBox('02', d.wgDeliverable2, minHeight: 28),
                          _fieldBox('03', d.wgDeliverable3, minHeight: 28),
                          _fieldBox('04', d.wgDeliverable4, minHeight: 28),
                          _fieldBox('05', d.wgDeliverable5, minHeight: 28),
                        ],
                      ),
                    ),
                  ],
                ),
                pw.SizedBox(height: 8),

                // D · MONETIZATION
                _sectionTag('D · MONETIZATION'),
                pw.Row(
                  children: [
                    _monCard('Setup / Release Fee', d.monSetupFee),
                    pw.SizedBox(width: 8),
                    _monCard('Management / Retainer', d.monRetainer),
                    pw.SizedBox(width: 8),
                    _monCard('Custo de Fulfillment', d.monFulfillmentCost),
                    pw.SizedBox(width: 8),
                    _monCard('Margem Bruta Estimada', d.monGrossMargin),
                  ],
                ),
              ],
            ),
            _pageFooter(14, nicho: d.nomeNicho),
          ],
        );
      },
    );
  }

  static pw.Widget _offerCard(String tag, String text) {
    return pw.Expanded(
      child: pw.Container(
        padding: const pw.EdgeInsets.all(8),
        decoration: pw.BoxDecoration(
          color: _cCardBg,
          border: pw.Border.all(color: _cBorder, width: 0.8),
          borderRadius: pw.BorderRadius.circular(4),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(tag, style: pw.TextStyle(fontSize: 6.5, fontWeight: pw.FontWeight.bold, color: _cPrimary)),
            pw.SizedBox(height: 3),
            pw.Text(text, maxLines: 3, style: pw.TextStyle(fontSize: 7.5, color: _cDark, height: 1.2)),
          ],
        ),
      ),
    );
  }

  static pw.Widget _monCard(String label, String value) {
    return pw.Expanded(
      child: pw.Container(
        padding: const pw.EdgeInsets.all(6),
        decoration: pw.BoxDecoration(
          color: _cCardBg,
          border: pw.Border.all(color: _cBorder, width: 0.8),
          borderRadius: pw.BorderRadius.circular(4),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(label, style: pw.TextStyle(fontSize: 6.5, color: _cMuted)),
            pw.SizedBox(height: 2),
            pw.Text(value, style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: _cDark)),
          ],
        ),
      ),
    );
  }

  // ==========================================================================
  // PÁGINA 15: 07 OFERTA — PARTE 2: CAC & ROI LOGIC
  // ==========================================================================
  static pw.Page _buildPage15OfertaParte2(PlaybookData d) {
    return pw.Page(
      pageTheme: _darkPageTheme,
      build: (context) {
        return pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                _pageHeader(
                  '07.1',
                  'Oferta · CAC & ROI Logic',
                  'A matemática que torna o investimento do cliente economicamente óbvio e o risco irrelevante.',
                ),

                // Card de Estrutura de CAC e Aquisição
                pw.Container(
                  width: double.infinity,
                  padding: const pw.EdgeInsets.all(12),
                  decoration: pw.BoxDecoration(
                    color: _cPrimaryLight,
                    border: pw.Border.all(color: _cPrimaryBorder, width: 0.8),
                    borderRadius: pw.BorderRadius.circular(6),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'ECONOMIA DE AQUISIÇÃO E CAIXA NA ENTRADA',
                        style: pw.TextStyle(fontSize: 7.5, color: _cPrimary, letterSpacing: 1, fontWeight: pw.FontWeight.bold),
                      ),
                      pw.SizedBox(height: 4),
                      pw.Text(
                        'Prefira fee premium no setup + mensalidade depois: captura valor na entrada e libera caixa para reinvestir em aquisição sem queimar reserva.',
                        style: pw.TextStyle(fontSize: 8.5, color: _cDark, height: 1.3),
                      ),
                    ],
                  ),
                ),
                pw.SizedBox(height: 12),

                pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Expanded(
                      flex: 1,
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          _sectionTag('A · METAS DE AQUISIÇÃO (CAC)'),
                          _fieldBox('CAC-alvo estimado', d.monTargetCac, minHeight: 22),
                          pw.SizedBox(height: 6),
                          _sectionTag('B · ROI LOGIC'),
                          _fieldBox('Break-even (clientes necessários)', d.roiBreakeven, minHeight: 22),
                          _fieldBox('Quanto vale um novo cliente para ele?', d.roiNewClientValue, minHeight: 22),
                        ],
                      ),
                    ),
                    pw.SizedBox(width: 10),
                    pw.Expanded(
                      flex: 1,
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          _sectionTag('B.1 · VALORIZAÇÃO DO PROBLEMA & DECISÃO'),
                          _fieldBox('Quanto vale o problema eliminado?', d.roiProblemValue, minHeight: 22),
                          _fieldBox('Por que o investimento é economicamente óbvio?', d.roiWhyObvious, minHeight: 52),
                        ],
                      ),
                    ),
                  ],
                ),
                pw.SizedBox(height: 10),

                // C · MODELOS DE ENTREGA & PLANOS (DIY / DWY / DFY)
                _sectionTag('C · MODELOS DE ENTREGA & PLANOS (DIY / DWY / DFY)'),
                pw.Row(
                  children: [
                    for (int i = 0; i < d.plans.length && i < 3; i++) ...[
                      if (i > 0) pw.SizedBox(width: 8),
                      _planCardPdf(d.plans[i]),
                    ],
                  ],
                ),
              ],
            ),
            _pageFooter(15, nicho: d.nomeNicho),
          ],
        );
      },
    );
  }

  static pw.Widget _planCardPdf(Map<String, dynamic> p) {
    final model = (p['model'] ?? 'DFY').toString().toUpperCase();
    String capitalizeFirst(String text) {
      final t = text.trim();
      if (t.isEmpty) return t;
      if (t.startsWith('mplementação')) {
        return 'I$t';
      }
      return '${t[0].toUpperCase()}${t.substring(1)}';
    }

    final name = capitalizeFirst((p['name'] ?? 'Plano').toString());
    final headline = capitalizeFirst((p['headline'] ?? '').toString());
    final setup = (p['setup_price'] ?? 'Sob consulta').toString();
    final monthly = (p['monthly_price'] ?? 'Sob consulta').toString();
    final bulletsRaw = p['bullets'];
    final bullets = bulletsRaw is List
        ? bulletsRaw.map((e) => capitalizeFirst(e.toString())).toList()
        : <String>[];

    PdfColor modelColor;
    if (model == 'DIY') {
      modelColor = PdfColor.fromHex('#22D3EE'); // Cyan
    } else if (model == 'DWY') {
      modelColor = PdfColor.fromHex('#818CF8'); // Indigo
    } else {
      modelColor = PdfColor.fromHex('#34D399'); // Emerald (DFY)
    }

    return pw.Expanded(
      child: pw.Container(
        padding: const pw.EdgeInsets.all(8),
        decoration: pw.BoxDecoration(
          color: _cCardBg,
          border: pw.Border.all(color: _cBorder, width: 0.8),
          borderRadius: pw.BorderRadius.circular(4),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                  decoration: pw.BoxDecoration(
                    color: _cDarkPageBg,
                    border: pw.Border.all(color: modelColor, width: 0.8),
                    borderRadius: pw.BorderRadius.circular(3),
                  ),
                  child: pw.Text(
                    model,
                    style: pw.TextStyle(fontSize: 6.5, fontWeight: pw.FontWeight.bold, color: modelColor),
                  ),
                ),
                pw.Text(
                  'Setup: $setup',
                  style: pw.TextStyle(fontSize: 6.5, fontWeight: pw.FontWeight.bold, color: _cDark),
                ),
              ],
            ),
            pw.SizedBox(height: 4),
            pw.Text(name, maxLines: 1, style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: _cDark)),
            if (headline.isNotEmpty) ...[
              pw.SizedBox(height: 2),
              pw.Text(headline, maxLines: 2, style: pw.TextStyle(fontSize: 6.5, color: _cMuted)),
            ],
            pw.SizedBox(height: 3),
            pw.Text(
              'Mensalidade: $monthly',
              style: pw.TextStyle(fontSize: 7, fontWeight: pw.FontWeight.bold, color: modelColor),
            ),
            if (bullets.isNotEmpty) ...[
              pw.SizedBox(height: 3),
              ...bullets.take(2).map(
                (b) => pw.Padding(
                  padding: const pw.EdgeInsets.only(bottom: 1.5),
                  child: pw.Row(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text('• ', style: pw.TextStyle(fontSize: 6.5, color: modelColor)),
                      pw.Expanded(
                        child: pw.Text(b, maxLines: 1, style: pw.TextStyle(fontSize: 6, color: _cBody)),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ==========================================================================
  // PÁGINA 16: 08 THE R$100K/MÊS MODEL
  // ==========================================================================
  static pw.Page _buildPage16Modelo100k(PlaybookData d) {
    return pw.Page(
      pageTheme: _darkPageTheme,
      build: (context) {
        return pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                _pageHeader(
                  '08',
                  'The R\$100K/Mês Model',
                  'Desenhe a matemática do seu negócio AI-First. O R\$100K deixa de ser aspiração e vira conta.',
                ),

                // Card: A composição da sua receita
                pw.Container(
                  width: double.infinity,
                  padding: const pw.EdgeInsets.all(14),
                  decoration: pw.BoxDecoration(
                    color: _cPurpleLight,
                    border: pw.Border.all(color: _cPurpleBorder, width: 0.8),
                    borderRadius: pw.BorderRadius.circular(6),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text('UMA META PRECISA DE UMA CONTA.', style: pw.TextStyle(fontSize: 7.5, color: _cMuted, letterSpacing: 1)),
                      pw.SizedBox(height: 2),
                      pw.Text('A composição da sua receita', style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold, color: _cDark)),
                      pw.SizedBox(height: 10),
                      pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        children: [
                          pw.Column(
                            crossAxisAlignment: pw.CrossAxisAlignment.start,
                            children: [
                              pw.Text('RECEITA NO CENÁRIO', style: pw.TextStyle(fontSize: 7, color: _cMuted)),
                              pw.Text(
                                'R\$ ${d.totalReceitaCenario.toStringAsFixed(0).replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.')}',
                                style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold, color: _cPrimary),
                              ),
                              pw.Text('por mês · antes dos custos', style: pw.TextStyle(fontSize: 6.5, color: _cMuted)),
                            ],
                          ),
                          pw.Column(
                            crossAxisAlignment: pw.CrossAxisAlignment.end,
                            children: [
                              pw.Text('META DO PLAYBOOK', style: pw.TextStyle(fontSize: 7, color: _cMuted)),
                              pw.Text('R\$ 100 mil / mês', style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: _cDark)),
                              pw.Text('${d.pctMeta100k.toStringAsFixed(0)}% da meta no cenário', style: pw.TextStyle(fontSize: 7, color: _cPrimary)),
                            ],
                          ),
                        ],
                      ),
                      pw.SizedBox(height: 12),

                      // Barra bipartida
                      pw.ClipRRect(
                        horizontalRadius: 4,
                        verticalRadius: 4,
                        child: pw.Row(
                          children: [
                            pw.Expanded(
                              flex: (d.totalSetupCenario / (d.totalReceitaCenario > 0 ? d.totalReceitaCenario : 1) * 100).toInt(),
                              child: pw.Container(
                                height: 18,
                                color: _cPrimary,
                                alignment: pw.Alignment.centerLeft,
                                padding: const pw.EdgeInsets.symmetric(horizontal: 6),
                                child: pw.Text(
                                  'Implantação R\$ ${d.totalSetupCenario.toStringAsFixed(0)}',
                                  style: pw.TextStyle(fontSize: 6.5, color: PdfColors.white, fontWeight: pw.FontWeight.bold),
                                ),
                              ),
                            ),
                            pw.Expanded(
                              flex: (d.totalMrrCenario / (d.totalReceitaCenario > 0 ? d.totalReceitaCenario : 1) * 100).toInt(),
                              child: pw.Container(
                                height: 18,
                                color: _cPurple,
                                alignment: pw.Alignment.centerLeft,
                                padding: const pw.EdgeInsets.symmetric(horizontal: 6),
                                child: pw.Text(
                                  'Recorrência R\$ ${d.totalMrrCenario.toStringAsFixed(0)}',
                                  style: pw.TextStyle(fontSize: 6.5, color: PdfColors.white, fontWeight: pw.FontWeight.bold),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      pw.SizedBox(height: 6),
                      pw.Text('O cenário acompanha os valores de setup, mensalidade e clientes.', style: pw.TextStyle(fontSize: 7, color: _cMuted)),
                    ],
                  ),
                ),
                pw.SizedBox(height: 18),

                // 4 caixas numéricas
                pw.Row(
                  children: [
                    _statBox('SETUP MÉDIO POR CLIENTE', d.kSetup),
                    pw.SizedBox(width: 8),
                    _statBox('MRR MÉDIO POR CLIENTE', d.kMrr),
                  ],
                ),
                pw.SizedBox(height: 8),
                pw.Row(
                  children: [
                    _statBox('NOVOS CLIENTES / MÊS', d.kNovosClientes),
                    pw.SizedBox(width: 8),
                    _statBox('CLIENTES RECORRENTES', d.kRecorrentes),
                  ],
                ),
                pw.SizedBox(height: 20),

                // Cálculo detalhado com estilo escuro premium
                pw.Container(
                  width: double.infinity,
                  padding: const pw.EdgeInsets.all(14),
                  decoration: pw.BoxDecoration(
                    color: _cCardBg,
                    border: pw.Border.all(color: _cPrimaryBorder, width: 1.2),
                    borderRadius: pw.BorderRadius.circular(6),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        '${d.numNovos} novos clientes × R\$${d.numSetup.toStringAsFixed(0)} de setup = R\$${d.totalSetupCenario.toStringAsFixed(0)}',
                        style: pw.TextStyle(fontSize: 9.5, color: _cBody),
                      ),
                      pw.SizedBox(height: 4),
                      pw.Text(
                        '${d.numRecorrentes} recorrentes × R\$${d.numMrr.toStringAsFixed(0)}/mês = R\$${d.totalMrrCenario.toStringAsFixed(0)}',
                        style: pw.TextStyle(fontSize: 9.5, color: _cBody),
                      ),
                      pw.SizedBox(height: 10),
                      pw.Text(
                        'R\$${d.totalReceitaCenario.toStringAsFixed(0)} / mês',
                        style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold, color: _cPrimary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            _pageFooter(16, nicho: d.nomeNicho),
          ],
        );
      },
    );
  }

  static pw.Widget _statBox(String label, String value) {
    return pw.Expanded(
      child: pw.Container(
        padding: const pw.EdgeInsets.all(10),
        decoration: pw.BoxDecoration(
          color: _cCardBg,
          border: pw.Border.all(color: _cBorder, width: 0.8),
          borderRadius: pw.BorderRadius.circular(4),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(label, style: pw.TextStyle(fontSize: 7.5, color: _cMuted)),
            pw.SizedBox(height: 4),
            pw.Text(value, style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold, color: _cDark)),
          ],
        ),
      ),
    );
  }

  // ==========================================================================
  // PÁGINA 17: DECISÃO FINAL — BLUEPRINT
  // ==========================================================================
  static pw.Page _buildPage17DecisaoFinal(PlaybookData d) {
    return pw.Page(
      pageTheme: _darkPageTheme,
      build: (context) {
        return pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                _pageHeader('08.1', 'The AI-First Business Blueprint', 'Decisão final consolidada: o mapa completo do seu negócio em uma única página.'),

                // 6 blocos: Seu negócio em uma página
                pw.Container(
                  width: double.infinity,
                  padding: const pw.EdgeInsets.all(12),
                  decoration: pw.BoxDecoration(
                    color: _cPurpleLight,
                    border: pw.Border.all(color: _cPurpleBorder, width: 0.8),
                    borderRadius: pw.BorderRadius.circular(6),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text('REÚNA AS DECISÕES. ENXERGUE O TODO.', style: pw.TextStyle(fontSize: 7.5, color: _cMuted, letterSpacing: 1)),
                      pw.SizedBox(height: 2),
                      pw.Text('Seu negócio em uma página', style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold, color: _cDark)),
                      pw.SizedBox(height: 10),

                      // Grid 3x2 dos 6 blocos
                      pw.Row(
                        children: [
                          _bpBlock('* MERCADO', d.finalNicho),
                          pw.SizedBox(width: 6),
                          _bpBlock('* PROBLEMA', d.finalProblema),
                          pw.SizedBox(width: 6),
                          _bpBlock('* INFRAESTRUTURA', d.finalInfra),
                        ],
                      ),
                      pw.SizedBox(height: 6),
                      pw.Row(
                        children: [
                          _bpBlock('* MECANISMO', d.finalMecanismo),
                          pw.SizedBox(width: 6),
                          _bpBlock('* PROMESSA', d.finalPromessa),
                          pw.SizedBox(width: 6),
                          _bpBlock('* CLIENTES', d.finalMeta),
                        ],
                      ),
                      pw.SizedBox(height: 6),
                      pw.Text('Este resumo acompanha suas decisões finais, sem substituir a validação do mercado.', style: pw.TextStyle(fontSize: 7, color: _cMuted)),
                    ],
                  ),
                ),
                pw.SizedBox(height: 14),

                // Tabela dos 9 pilares
                pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Expanded(child: _fieldBox('Meu nicho', d.finalNicho, minHeight: 28)),
                    pw.SizedBox(width: 8),
                    pw.Expanded(child: _fieldBox('Meu ICP', d.finalIcp, minHeight: 28)),
                    pw.SizedBox(width: 8),
                    pw.Expanded(child: _fieldBox('Meu problema Nº 1', d.finalProblema, minHeight: 28)),
                  ],
                ),
                pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Expanded(child: _fieldBox('Minha infraestrutura', d.finalInfra, minHeight: 34)),
                    pw.SizedBox(width: 8),
                    pw.Expanded(child: _fieldBox('Meu mecanismo', d.finalMecanismo, minHeight: 34)),
                    pw.SizedBox(width: 8),
                    pw.Expanded(child: _fieldBox('Minha promessa', d.finalPromessa, minHeight: 34)),
                  ],
                ),
                pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Expanded(child: _fieldBox('Meu setup', 'R\$ ${d.finalSetup}', minHeight: 24)),
                    pw.SizedBox(width: 8),
                    pw.Expanded(child: _fieldBox('Meu MRR', 'R\$ ${d.finalMrr}', minHeight: 24)),
                    pw.SizedBox(width: 8),
                    pw.Expanded(child: _fieldBox('Meta de clientes', d.finalMeta, minHeight: 24)),
                  ],
                ),
                pw.SizedBox(height: 10),

                // Banner: META R$ 100K/MÊS
                pw.Container(
                  width: double.infinity,
                  padding: const pw.EdgeInsets.all(12),
                  decoration: pw.BoxDecoration(
                    color: _cPrimaryLight,
                    border: pw.Border.all(color: _cPrimaryBorder, width: 1.5),
                    borderRadius: pw.BorderRadius.circular(6),
                  ),
                  child: pw.Center(
                    child: pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.center,
                      children: [
                        pw.Text('META   ', style: pw.TextStyle(fontSize: 11, color: _cMuted, letterSpacing: 2)),
                        pw.Text('R\$100K / MÊS', style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold, color: _cPrimary)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            _pageFooter(17, nicho: d.nomeNicho),
          ],
        );
      },
    );
  }

  static pw.Widget _bpBlock(String tag, String text) {
    return pw.Expanded(
      child: pw.Container(
        constraints: const pw.BoxConstraints(minHeight: 64),
        padding: const pw.EdgeInsets.all(6),
        decoration: pw.BoxDecoration(
          color: _cCardBg,
          border: pw.Border.all(color: _cBorder, width: 0.8),
          borderRadius: pw.BorderRadius.circular(4),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(tag, style: pw.TextStyle(fontSize: 6.5, fontWeight: pw.FontWeight.bold, color: _cPrimary)),
            pw.SizedBox(height: 3),
            pw.Text(text, maxLines: 3, style: pw.TextStyle(fontSize: 6.5, color: _cDark, height: 1.2)),
          ],
        ),
      ),
    );
  }

  // ==========================================================================
  // PÁGINA 18: THE AI-FIRST OFFER TEST (19 CHECKS)
  // ==========================================================================
  static pw.Page _buildPage18OfferTest(PlaybookData d) {
    return pw.Page(
      pageTheme: _darkPageTheme,
      build: (context) {
        final col1 = [
          'Estou em um mercado grande o suficiente?',
          'Meu ICP tem capacidade real de pagamento?',
          'Consigo gerar reuniões com esse público?',
          'Esse problema tem impacto financeiro?',
          'Mapeei as consequências do problema?',
          'Minha IA fecha um gap de negócio?',
          'Minha infraestrutura é replicável?',
          'Minha solução foge da commoditização?',
          'Existe lógica clara de ROI?',
          'A matemática permite chegar a R\$100K/mês?',
        ];

        final col2 = [
          'Existe crescimento e dinheiro nesse mercado?',
          'É fácil encontrar essas empresas?',
          'Resolvo um problema específico?',
          'Entendi claramente o "Old Way"?',
          'Existe evidência real da dor?',
          'O resultado pode ser mensurado?',
          'O mecanismo possui identidade própria?',
          'Meu setup é justificável pelo valor criado?',
          'Consigo explicar minha oferta em uma frase?',
        ];

        return pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                _pageHeader(
                  '09',
                  'The AI-First Offer Test',
                  'Valide sua oferta antes de construir. 19 critérios binários para testar aderência antes de codar.',
                ),
                pw.SizedBox(height: 10),

                // 2 colunas com as 19 validações
                pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Expanded(
                      child: pw.Column(
                        children: [
                          for (int i = 0; i < col1.length; i++)
                            _checkRow(col1[i], d.isChecklistChecked(i * 2)),
                        ],
                      ),
                    ),
                    pw.SizedBox(width: 16),
                    pw.Expanded(
                      child: pw.Column(
                        children: [
                          for (int i = 0; i < col2.length; i++)
                            _checkRow(col2[i], d.isChecklistChecked(i * 2 + 1)),
                        ],
                      ),
                    ),
                  ],
                ),
                pw.SizedBox(height: 24),

                // Contador
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: pw.BoxDecoration(
                    color: _cPrimaryLight,
                    border: pw.Border.all(color: _cPrimaryBorder, width: 1),
                    borderRadius: pw.BorderRadius.circular(4),
                  ),
                  child: pw.Text(
                    '${d.totalChecklistChecked} / 19 critérios atendidos',
                    style: pw.TextStyle(fontSize: 10.5, fontWeight: pw.FontWeight.bold, color: _cPrimary),
                  ),
                ),
              ],
            ),
            _pageFooter(18, nicho: d.nomeNicho),
          ],
        );
      },
    );
  }

  // ==========================================================================
  // PÁGINA 19: PRINCÍPIOS GROWTHAI SYSTEM
  // ==========================================================================
  static pw.Page _buildPage19PrincipiosFinais(PlaybookData d) {
    return pw.Page(
      pageTheme: _darkPageTheme,
      build: (context) {
        return pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                _pageHeader(
                  '10',
                  'Princípios GrowthAI System',
                  'Fundamentos executivos de escala, posicionamento de mercado e alavancagem com IA.',
                ),
                pw.SizedBox(height: 10),

                _bulletPrincipio(
                  'A maré sobe que levanta todos os barcos. Quando a solução faz o cliente crescer, cria prova, financiamento e oportunidade pra operação inteira.',
                ),
                _bulletPrincipio(
                  'Ao entrar num mercado onde a demanda excede a oferta, você cria resultados extraordinários.',
                ),
                _bulletPrincipio(
                  'Use dados reais de lançamentos para validar o gap, evitar armadilhas e acelerar a jornada.',
                ),
                pw.SizedBox(height: 28),

                // DADOS + MECANISMO + EXECUÇÃO = ESCALA REAL E PREVISÍVEL.
                pw.Container(
                  width: double.infinity,
                  padding: const pw.EdgeInsets.all(16),
                  decoration: pw.BoxDecoration(
                    color: _cPurpleLight,
                    border: pw.Border.all(color: _cPurpleBorder, width: 1),
                    borderRadius: pw.BorderRadius.circular(8),
                  ),
                  child: pw.Center(
                    child: pw.Text(
                      'DADOS + MECANISMO + EXECUÇÃO = ESCALA REAL E PREVISÍVEL.',
                      style: pw.TextStyle(
                        fontSize: 10,
                        fontWeight: pw.FontWeight.bold,
                        color: _cPrimary,
                        letterSpacing: 1.2,
                      ),
                    ),
                  ),
                ),
                pw.SizedBox(height: 24),

                // Trilha Final
                pw.Container(
                  width: double.infinity,
                  padding: const pw.EdgeInsets.all(18),
                  decoration: pw.BoxDecoration(
                    color: _cPrimaryLight,
                    border: pw.Border.all(color: _cPrimaryBorder, width: 1.2),
                    borderRadius: pw.BorderRadius.circular(8),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.center,
                    children: [
                      pw.Text(
                        'MERCADO CERTO > GAP CERTO > INFRAESTRUTURA CERTA > OFERTA CERTA > ESCALA',
                        textAlign: pw.TextAlign.center,
                        style: pw.TextStyle(
                          fontSize: 8.5,
                          fontWeight: pw.FontWeight.bold,
                          color: _cDark,
                          letterSpacing: 1,
                        ),
                      ),
                      pw.SizedBox(height: 8),
                      pw.Text(
                        'Construa sistemas que geram valor. Empacote o mecanismo. Venda a transformação.',
                        textAlign: pw.TextAlign.center,
                        style: pw.TextStyle(fontSize: 8, color: _cMuted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            _pageFooter(19, nicho: d.nomeNicho),
          ],
        );
      },
    );
  }

  static pw.Widget _bulletPrincipio(String text) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 12),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text('> ', style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold, color: _cPrimary)),
          pw.Expanded(
            child: pw.Text(
              text,
              style: pw.TextStyle(fontSize: 9, color: _cBody, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}
