import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

class PdfPreviewPage extends StatelessWidget {
  final Uint8List pdfBytes;
  final String title;
  final String filename;

  const PdfPreviewPage({
    super.key,
    required this.pdfBytes,
    required this.title,
    required this.filename,
  });

  /// On web, [PdfPreview] rasters pages via pdf.js loaded from a CDN — this
  /// is unreliable on iOS Safari (dynamic `import()` inside `eval` can throw
  /// a JSC "undefined is not a function" error), so on web we skip the inline
  /// preview and just hand the browser the PDF directly (download / native
  /// viewer), same as [Printing.sharePdf] already does with no JS involved.
  static Future<void> open(
    BuildContext context, {
    required Uint8List pdfBytes,
    required String title,
    required String filename,
  }) {
    if (kIsWeb) {
      return Printing.sharePdf(bytes: pdfBytes, filename: filename);
    }
    return Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute(
        builder: (_) => PdfPreviewPage(
          pdfBytes: pdfBytes,
          title: title,
          filename: filename,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF141414),
      appBar: AppBar(
        title: Text(
          title,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        backgroundColor: const Color(0xFF161616),
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.share_rounded, color: Color(0xFFFF6D00)),
            tooltip: 'Compartilhar PDF',
            onPressed: () {
              Printing.sharePdf(bytes: pdfBytes, filename: filename);
            },
          ),
        ],
      ),
      body: PdfPreview(
        build: (format) => pdfBytes,
        pdfFileName: filename,
        allowPrinting: true,
        allowSharing: true,
        canChangeOrientation: false,
        canChangePageFormat: false,
        canDebug: false,
        maxPageWidth: 700,
        loadingWidget: const Center(
          child: CircularProgressIndicator(color: Color(0xFFFF6D00)),
        ),
      ),
    );
  }
}
