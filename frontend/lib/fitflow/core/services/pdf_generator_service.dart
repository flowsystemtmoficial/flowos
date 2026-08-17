import 'dart:typed_data';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:barcode/barcode.dart';

/// Tamanho do cartaz PDF
enum PosterPageSize { a4, a3 }

/// Serviço para geração do PDF do portal do aluno, espelhando a lógica do admin_react.
class PdfGeneratorService {
  static const double a4Width = 595.28;
  static const double a4Height = 841.89;
  static const double a3Width = 841.89;
  static const double a3Height = 1190.55;
  static const double marginXBase = 48.0;
  static const double printMarginBottomBase = 56.0;

  static const String defaultSubtitle = 'Cadastro oficial de alunos';
  static const String qrInstruction = 'Aponte a câmera do celular e faça seu cadastro';
  static const String minorNotice = 'Se o aluno for menor de idade, o cadastro deve ser feito pelo responsável.';

  /// Remove acentos para compatibilidade com as fontes padrão Helvetica (WinAnsi)
  static String toPdfSafeText(String text) {
    const map = {
      'á': 'a', 'à': 'a', 'â': 'a', 'ã': 'a', 'ä': 'a',
      'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e',
      'í': 'i', 'ì': 'i', 'î': 'i', 'ï': 'i',
      'ó': 'o', 'ò': 'o', 'ô': 'o', 'õ': 'o', 'ö': 'o',
      'ú': 'u', 'ù': 'u', 'û': 'u', 'ü': 'u',
      'ç': 'c',
      'Á': 'A', 'À': 'A', 'Â': 'A', 'Ã': 'A', 'Ä': 'A',
      'É': 'E', 'È': 'E', 'Ê': 'E', 'Ë': 'E',
      'Í': 'I', 'Ì': 'I', 'Î': 'I', 'Ï': 'I',
      'Ó': 'O', 'Ò': 'O', 'Ô': 'O', 'Õ': 'O', 'Ö': 'O',
      'Ú': 'U', 'Ù': 'U', 'Û': 'U', 'Ü': 'U',
      'Ç': 'C',
    };
    var result = text;
    map.forEach((key, value) {
      result = result.replaceAll(key, value);
    });
    return result;
  }

  /// Formata o nome do Unidade para exibição
  static String formatCtDisplayName(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return 'Sua academia';

    final normalized = trimmed.replaceAll(RegExp(r'[-_]+'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();

    if (normalized.contains(' ')) {
      return normalized
          .split(' ')
          .map((word) {
            final lower = word.toLowerCase();
            if (lower == 'unidade') return 'Unidade';
            if (['de', 'da', 'do', 'dos', 'das', 'e'].contains(lower)) return lower;
            return lower.isNotEmpty ? (lower[0].toUpperCase() + lower.substring(1)) : '';
          })
          .join(' ');
    }

    if (RegExp(r'[a-z][A-Z]').hasMatch(normalized)) {
      final spaced = normalized.replaceAllMapped(
        RegExp(r'([a-z])([A-Z])'),
        (match) => '${match.group(1)} ${match.group(2)}',
      );
      return formatCtDisplayName(spaced);
    }

    final lower = normalized.toLowerCase();
    if (lower.startsWith('unidade') && lower.length > 2) {
      final rest = lower.substring(2);
      final restFormatted = rest.isNotEmpty ? (rest[0].toUpperCase() + rest.substring(1)) : '';
      return 'Unidade $restFormatted';
    }

    return normalized.isNotEmpty ? (normalized[0].toUpperCase() + normalized.substring(1).toLowerCase()) : '';
  }

  /// Converte Hex Color para PdfColor
  static PdfColor parseHexColor(String? hex, PdfColor fallback) {
    if (hex == null || hex.trim().isEmpty) return fallback;
    var normalized = hex.trim();
    if (!normalized.startsWith('#')) {
      normalized = '#$normalized';
    }
    try {
      return PdfColor.fromHex(normalized);
    } catch (_) {
      return fallback;
    }
  }

  /// Faz o download da imagem de rede e retorna os bytes
  static Future<Uint8List?> _fetchNetworkImage(String url) async {
    try {
      debugPrint('LOG_PDF_SERVICE: Buscando imagem de rede: $url');
      final response = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 4));
      debugPrint('LOG_PDF_SERVICE: Resposta http recebida com status ${response.statusCode}');
      if (response.statusCode == 200) {
        return response.bodyBytes;
      }
    } catch (e) {
      debugPrint('LOG_PDF_SERVICE: Erro ou timeout buscando imagem de rede: $e');
    }
    return null;
  }

  /// Carrega bytes dos assets do Flutter
  static Future<Uint8List?> _loadAssetBytes(String path) async {
    try {
      debugPrint('LOG_PDF_SERVICE: rootBundle.load para: $path');
      final data = await rootBundle.load(path);
      return data.buffer.asUint8List();
    } catch (e) {
      debugPrint('LOG_PDF_SERVICE: Erro ao carregar asset $path: $e');
      return null;
    }
  }

  /// Gera o PDF do cartaz
  static Future<Uint8List> generateStudentPortalPosterPdf({
    required String url,
    required String ctName,
    String? subtitle,
    String? logoUrl,
    String? primaryColor,
    PosterPageSize pageSize = PosterPageSize.a4,
  }) async {
    debugPrint('LOG_PDF_SERVICE: Iniciando geracao do PDF');
    final bool isA3 = pageSize == PosterPageSize.a3;
    final double pageWidth = isA3 ? a3Width : a4Width;
    final double pageHeight = isA3 ? a3Height : a4Height;
    final double s = pageHeight / a4Height; // Fator de escala base do layout

    final doc = pw.Document();

    // Carregar fontes customizadas Outfit
    pw.Font fontBold;
    pw.Font fontRegular;
    bool useUnicode = false;

    try {
      final outfitRegularData = await rootBundle.load('assets/fonts/Outfit-Regular.ttf');
      final outfitBoldData = await rootBundle.load('assets/fonts/Outfit-Bold.ttf');
      debugPrint('LOG_PDF_SERVICE: Usando fonte premium Outfit carregada com sucesso');
      fontRegular = pw.Font.ttf(outfitRegularData);
      fontBold = pw.Font.ttf(outfitBoldData);
      useUnicode = true;
    } catch (e) {
      debugPrint('LOG_PDF_SERVICE: Erro ao carregar fontes Outfit, usando Helvetica de fallback: $e');
      fontBold = pw.Font.helveticaBold();
      fontRegular = pw.Font.helvetica();
    }

    // Cores fixas do tema escuro premium
    final PdfColor backgroundColor = PdfColor.fromHex('#14141a');
    const PdfColor titleColor = PdfColors.white;
    final PdfColor subtitleColor = PdfColor.fromHex('#ebebeb');
    const PdfColor instructionColor = PdfColors.white;
    final PdfColor minorNoticeColor = PdfColor.fromHex('#dbdbdb');
    
    final accentColor = parseHexColor(primaryColor, PdfColor.fromHex('#f97316'));
    const PdfColor qrColor = PdfColors.black; // QR Code normal, sem cor
    final PdfColor dividerColor = accentColor;

    // Carregar ativos
    debugPrint('LOG_PDF_SERVICE: Carregando assets locais...');
    final fundoPdfBytes = await _loadAssetBytes('assets/images/fundo_pdf.png');
    final logo3dBytes = await _loadAssetBytes('assets/images/logo3d.png');
    debugPrint('LOG_PDF_SERVICE: Assets carregados. Fundo: ${fundoPdfBytes != null}, Logo3D: ${logo3dBytes != null}');

    Uint8List? ctLogoBytes;
    if (logoUrl != null && logoUrl.trim().isNotEmpty) {
      ctLogoBytes = await _fetchNetworkImage(logoUrl.trim());
    }

    // Processamento de textos (mantém acentos se usar fonte Outfit)
    final displayName = useUnicode ? formatCtDisplayName(ctName) : toPdfSafeText(formatCtDisplayName(ctName));
    final displaySubtitle = useUnicode ? (subtitle?.trim() ?? defaultSubtitle) : toPdfSafeText(subtitle?.trim() ?? defaultSubtitle);
    final displayQrInstruction = useUnicode ? qrInstruction : toPdfSafeText(qrInstruction);
    final displayMinorNotice = useUnicode ? minorNotice : toPdfSafeText(minorNotice);

    // Margens e Dimensões
    final double marginX = marginXBase * s;
    final double contentWidth = pageWidth - marginX * 2;

    // 1. Logo do Unidade
    pw.Widget? logoWidget;
    if (ctLogoBytes != null) {
      try {
        final image = pw.MemoryImage(ctLogoBytes);
        final double maxLogoHeight = 90 * s;
        final double maxLogoWidth = 230 * s;
        logoWidget = pw.Container(
          height: maxLogoHeight,
          width: maxLogoWidth,
          alignment: pw.Alignment.center,
          child: pw.Image(image, fit: pw.BoxFit.contain),
        );
      } catch (_) {}
    }

    // 2. Título (Nome da academia)
    final double titleSizeBase = displayName.length > 36 ? 24 : displayName.length > 24 ? 28 : 32;
    final double titleSize = titleSizeBase * s;
    final titleWidget = pw.Text(
      displayName,
      textAlign: pw.TextAlign.center,
      style: pw.TextStyle(
        font: fontBold,
        fontSize: titleSize,
        color: titleColor,
        fontWeight: pw.FontWeight.bold,
      ),
    );

    // 3. Subtítulo
    final double subtitleSize = 13 * s;
    final subtitleWidget = pw.Text(
      displaySubtitle,
      textAlign: pw.TextAlign.center,
      style: pw.TextStyle(
        font: fontRegular,
        fontSize: subtitleSize,
        color: subtitleColor,
      ),
    );

    // 4. Instrução do QR
    final double qrInstructionSize = 13 * s;
    final qrInstructionWidget = pw.Text(
      displayQrInstruction,
      textAlign: pw.TextAlign.center,
      style: pw.TextStyle(
        font: fontBold,
        fontSize: qrInstructionSize,
        color: instructionColor,
      ),
    );

    // 5. Card do QR Code com Logo Centralizado
    final double qrSize = (contentWidth * 0.58).clamp(190.0 * s, 360.0 * s);
    final double cardPad = 6.0 * s;
    final double cardW = qrSize + cardPad * 2;
    final double cardH = qrSize + cardPad * 2;

    final qrCardWidget = pw.Container(
      width: cardW,
      height: cardH,
      padding: pw.EdgeInsets.all(cardPad),
      decoration: pw.BoxDecoration(
        color: PdfColors.white,
        borderRadius: pw.BorderRadius.all(pw.Radius.circular(16 * s)),
        border: pw.Border.all(color: accentColor, width: 3.5 * s),
      ),
      child: pw.Stack(
        alignment: pw.Alignment.center,
        children: [
          pw.BarcodeWidget(
            barcode: pw.Barcode.qrCode(
              errorCorrectLevel: BarcodeQRCorrectionLevel.high, // Nível Alto (H) de correção de erro
            ),
            data: url.trim(),
            color: qrColor,
            width: qrSize,
            height: qrSize,
          ),
          // Logo centralizado por cima do QR Code (garante proporção pequena de ~18%)
          pw.Container(
            width: qrSize * 0.19,
            height: qrSize * 0.19,
            padding: pw.EdgeInsets.all(2 * s),
            decoration: pw.BoxDecoration(
              color: PdfColors.white,
              shape: pw.BoxShape.circle,
              border: pw.Border.all(color: accentColor, width: 1.5 * s),
            ),
            child: pw.ClipOval(
              child: (ctLogoBytes != null)
                  ? pw.Image(pw.MemoryImage(ctLogoBytes), fit: pw.BoxFit.contain)
                  : (logo3dBytes != null
                      ? pw.Image(pw.MemoryImage(logo3dBytes), fit: pw.BoxFit.contain)
                      : pw.Container(color: accentColor)),
            ),
          ),
        ],
      ),
    );

    // 6. Seção de Benefícios e Rodapé
    final double colW = contentWidth / 3;
    final benefitsWidget = pw.Container(
      width: contentWidth,
      child: pw.Column(
        mainAxisSize: pw.MainAxisSize.min,
        children: [
          // Row de Benefícios
          pw.Container(
            height: 96 * s,
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceEvenly,
              children: [
                _buildBenefitColumn('Cadastro rapido', 'register', colW, accentColor, s, fontBold),
                pw.Opacity(
                  opacity: 0.25,
                  child: pw.Container(width: 1, height: 96 * s - 24 * s, color: dividerColor),
                ),
                _buildBenefitColumn('Pagamento via Pix', 'pix', colW, accentColor, s, fontBold),
                pw.Opacity(
                  opacity: 0.25,
                  child: pw.Container(width: 1, height: 96 * s - 24 * s, color: dividerColor),
                ),
                _buildBenefitColumn('Tudo organizado', 'organized', colW, accentColor, s, fontBold),
              ],
            ),
          ),
          // Linha decorativa
          pw.Container(
            height: 12 * s,
            width: contentWidth,
            child: pw.CustomPaint(
              size: PdfPoint(contentWidth, 12 * s),
              painter: PdfFooterLinePainter(color: dividerColor, scale: s).paint,
            ),
          ),
          pw.SizedBox(height: 8 * s),
          // Rodapé FitFlow
          pw.Container(
            height: 52 * s,
            child: logo3dBytes != null
                ? pw.Image(pw.MemoryImage(logo3dBytes), height: 52 * s, fit: pw.BoxFit.contain)
                : _buildFooterBrandFallback(contentWidth, accentColor, s, fontBold),
          ),
        ],
      ),
    );

    // Nota de menores
    final minorNoticeWidget = pw.Text(
      displayMinorNotice,
      textAlign: pw.TextAlign.center,
      style: pw.TextStyle(
        font: fontRegular,
        fontSize: 8.5 * s,
        color: minorNoticeColor,
      ),
    );

    // Montagem da página usando Flexbox Responsivo (sem Stack com coordenadas absolutas)
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat(pageWidth, pageHeight),
        margin: pw.EdgeInsets.zero,
        build: (pw.Context context) {
          return pw.Stack(
            children: [
              // Fundo do PDF
              pw.Positioned.fill(
                child: fundoPdfBytes == null
                    ? pw.Container(color: backgroundColor)
                    : pw.Image(pw.MemoryImage(fundoPdfBytes), fit: pw.BoxFit.cover),
              ),

              // Conteúdo em coluna flexível
              pw.Padding(
                padding: pw.EdgeInsets.symmetric(
                  horizontal: marginX,
                  vertical: 36 * s,
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.center,
                  children: [
                    // Cabeçalho
                    if (logoWidget != null) ...[
                      logoWidget,
                      pw.SizedBox(height: 14 * s),
                    ] else
                      pw.SizedBox(height: 20 * s),
                    titleWidget,
                    pw.SizedBox(height: 6 * s),
                    subtitleWidget,

                    pw.Spacer(flex: 2),

                    // QR Code
                    qrInstructionWidget,
                    pw.SizedBox(height: 12 * s),
                    qrCardWidget,

                    pw.Spacer(flex: 3),

                    // Nota de menores
                    minorNoticeWidget,
                    pw.SizedBox(height: 10 * s),

                    // Seção de Benefícios + Rodapé
                    benefitsWidget,
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );

    return doc.save();
  }

  static pw.Widget _buildBenefitColumn(
    String label,
    String icon,
    double width,
    PdfColor accentColor,
    double s,
    pw.Font fontBold,
  ) {
    return pw.Container(
      width: width - 10 * s,
      child: pw.Column(
        mainAxisAlignment: pw.MainAxisAlignment.center,
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          pw.Container(
            height: 48 * s,
            width: 48 * s,
            child: pw.CustomPaint(
              size: PdfPoint(48 * s, 48 * s),
              painter: PdfBenefitIconPainter(icon: icon, color: accentColor, size: 48 * s).paint,
            ),
          ),
          pw.SizedBox(height: 8 * s),
          pw.Text(
            label,
            textAlign: pw.TextAlign.center,
            style: pw.TextStyle(
              font: fontBold,
              fontSize: 12 * s,
              color: PdfColors.white,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildFooterBrandFallback(
    double width,
    PdfColor accentColor,
    double s,
    pw.Font fontBold,
  ) {
    return pw.Column(
      mainAxisAlignment: pw.MainAxisAlignment.center,
      children: [
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.center,
          children: [
            pw.Container(
              height: 20 * s,
              width: 20 * s * 0.72,
              child: pw.CustomPaint(
                size: PdfPoint(20 * s * 0.72, 20 * s),
                painter: PdfFightFlowMarkPainter(color: accentColor).paint,
              ),
            ),
            pw.SizedBox(width: 8 * s),
            pw.Text(
              'FitFlow',
              style: pw.TextStyle(
                font: fontBold,
                fontSize: 16 * s,
                color: PdfColors.white,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
          ],
        ),
        pw.SizedBox(height: 4 * s),
        pw.RichText(
          text: pw.TextSpan(
            style: pw.TextStyle(fontSize: 8.5 * s, color: PdfColor.fromHex('#e8e8e8')),
            children: [
              const pw.TextSpan(text: 'Controle financeiro '),
              pw.TextSpan(text: 'simples', style: pw.TextStyle(color: accentColor, fontWeight: pw.FontWeight.bold)),
              const pw.TextSpan(text: ' para Unidades'),
            ],
          ),
        ),
      ],
    );
  }
}

/// Desenha o brilho/moldura do QR (não utilizado diretamente porque usamos pw.Container com borda de vetor sólida)
class PdfFooterLinePainter {
  final PdfColor color;
  final double scale;

  PdfFooterLinePainter({required this.color, required this.scale});

  void paint(PdfGraphics canvas, PdfPoint sizePoint) {
    canvas.setStrokeColor(color);
    canvas.setLineWidth(1.5 * scale);

    final double y = sizePoint.y / 2;
    final double w = sizePoint.x;
    final double pad = 28 * scale;

    // Linha principal
    canvas.moveTo(pad, y);
    canvas.lineTo(w - pad, y);
    canvas.strokePath();

    // Seta esquerda
    canvas.moveTo(pad, y);
    canvas.lineTo(pad + 14 * scale, y + 6 * scale);
    canvas.moveTo(pad, y);
    canvas.lineTo(pad + 10 * scale, y - 6 * scale);
    canvas.strokePath();

    // Seta direita
    canvas.moveTo(w - pad, y);
    canvas.lineTo(w - pad - 14 * scale, y + 6 * scale);
    canvas.moveTo(w - pad, y);
    canvas.lineTo(w - pad - 10 * scale, y - 6 * scale);
    canvas.strokePath();
  }
}

/// Desenha a marca do FitFlow em vetor (o raio/símbolo)
class PdfFightFlowMarkPainter {
  final PdfColor color;

  PdfFightFlowMarkPainter({required this.color});

  void paint(PdfGraphics canvas, PdfPoint sizePoint) {
    canvas.setColor(color);

    final double h = sizePoint.y;
    final double w = sizePoint.x;

    // Mapeamento top-down para bottom-up
    canvas.moveTo(0, h);
    canvas.lineTo(w, h);
    canvas.lineTo(w * 0.38, h - h * 0.52);
    canvas.lineTo(w * 0.72, h - h * 0.52);
    canvas.lineTo(w * 0.72, 0);
    canvas.lineTo(0, 0);
    canvas.lineTo(0, h - h * 0.48);
    canvas.lineTo(w * 0.38, h - h * 0.48);
    canvas.closePath();
    canvas.fillPath();
  }
}

/// Desenha os ícones de benefícios no PDF
class PdfBenefitIconPainter {
  final String icon;
  final PdfColor color;
  final double size;

  PdfBenefitIconPainter({
    required this.icon,
    required this.color,
    required this.size,
  });

  void paint(PdfGraphics canvas, PdfPoint sizePoint) {
    canvas.setStrokeColor(color);
    canvas.setColor(color);

    final double lw = size * 0.065 < 2.0 ? 2.0 : size * 0.065;
    canvas.setLineWidth(lw);
    canvas.setLineCap(PdfLineCap.round);
    canvas.setLineJoin(PdfLineJoin.round);

    final double cx = sizePoint.x / 2;
    final double cy = sizePoint.y / 2;

    if (icon == 'register') {
      final double pw = size * 0.44;
      final double ph = size * 0.74;
      final double px = cx - pw / 2;
      final double py = cy - ph / 2 + size * 0.04;

      canvas.drawRRect(px, py, pw, ph, 4, 4);
      canvas.strokePath();

      canvas.drawEllipse(cx, cy + size * 0.1, size * 0.1, size * 0.1);
      canvas.strokePath();

      canvas.moveTo(cx - size * 0.15, cy - size * 0.14);
      canvas.lineTo(cx + size * 0.15, cy - size * 0.14);
      canvas.strokePath();
    } else if (icon == 'pix') {
      final double d = size * 0.1;
      final double gap = d * 1.65;
      final List<List<double>> tiles = [
        [0, -gap],
        [gap, 0],
        [0, gap],
        [-gap, 0],
      ];
      for (final tile in tiles) {
        final double ox = tile[0];
        final double oy = tile[1];

        final double tx = cx + ox;
        final double ty = cy + oy;

        canvas.moveTo(tx, ty - d * 1.414);
        canvas.lineTo(tx + d * 1.414, ty);
        canvas.lineTo(tx, ty + d * 1.414);
        canvas.lineTo(tx - d * 1.414, ty);
        canvas.closePath();
        canvas.fillPath();
      }
    } else {
      // organized / checkmark
      canvas.drawEllipse(cx - size * 0.02, cy + size * 0.12, size * 0.11, size * 0.11);
      canvas.strokePath();

      canvas.moveTo(cx - size * 0.22, cy - size * 0.2);
      canvas.lineTo(cx + size * 0.18, cy - size * 0.2);
      canvas.strokePath();

      final double checkX = cx + size * 0.24;
      final double checkY = cy - size * 0.12;

      canvas.drawEllipse(checkX, checkY, size * 0.13, size * 0.13);
      canvas.strokePath();

      canvas.moveTo(checkX - size * 0.05, checkY);
      canvas.lineTo(checkX - size * 0.01, checkY - size * 0.04);
      canvas.lineTo(checkX + size * 0.06, checkY + size * 0.05);
      canvas.strokePath();
    }
  }
}
