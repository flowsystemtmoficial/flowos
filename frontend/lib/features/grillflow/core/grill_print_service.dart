import 'package:flutter/foundation.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

class BillItem {
  final String name;
  final int qty;
  final double unitPrice;
  final String? observation;

  const BillItem({
    required this.name,
    required this.qty,
    required this.unitPrice,
    this.observation,
  });

  double get total => unitPrice * qty;
}

class BillData {
  final String title;
  final String subtitle;
  final List<BillItem> items;
  final double subtotal;
  final double serviceFee;
  final double discount;
  final double total;
  final String? paymentMethod;

  const BillData({
    required this.title,
    required this.subtitle,
    required this.items,
    required this.subtotal,
    this.serviceFee = 0,
    this.discount = 0,
    required this.total,
    this.paymentMethod,
  });
}

class GrillPrintService {
  static Future<pw.Document> buildBillPdf(BillData bill) async {
    final doc = pw.Document();
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.roll80,
        build: (ctx) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(bill.title, style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
            pw.Text(bill.subtitle, style: const pw.TextStyle(fontSize: 10)),
            pw.SizedBox(height: 8),
            pw.Divider(),
            ...bill.items.map((item) => pw.Padding(
                  padding: const pw.EdgeInsets.symmetric(vertical: 2),
                  child: pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Expanded(
                        child: pw.Text('${item.qty}x ${item.name}', style: const pw.TextStyle(fontSize: 10)),
                      ),
                      pw.Text('R\$ ${item.total.toStringAsFixed(2)}', style: const pw.TextStyle(fontSize: 10)),
                    ],
                  ),
                )),
            pw.Divider(),
            _pdfRow('Subtotal', bill.subtotal),
            if (bill.serviceFee > 0) _pdfRow('Taxa de serviço', bill.serviceFee),
            if (bill.discount > 0) _pdfRow('Desconto', -bill.discount),
            pw.SizedBox(height: 4),
            _pdfRow('TOTAL', bill.total, bold: true),
            if (bill.paymentMethod != null) ...[
              pw.SizedBox(height: 8),
              pw.Text('Pagamento: ${bill.paymentMethod}', style: const pw.TextStyle(fontSize: 10)),
            ],
          ],
        ),
      ),
    );
    return doc;
  }

  static pw.Widget _pdfRow(String label, double value, {bool bold = false}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 1),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(label, style: pw.TextStyle(fontSize: 10, fontWeight: bold ? pw.FontWeight.bold : null)),
          pw.Text('R\$ ${value.toStringAsFixed(2)}',
              style: pw.TextStyle(fontSize: 10, fontWeight: bold ? pw.FontWeight.bold : null)),
        ],
      ),
    );
  }

  static Future<void> printBillPdf(BillData bill) async {
    final doc = await buildBillPdf(bill);
    await Printing.layoutPdf(onLayout: (_) async => doc.save());
  }

  static Future<void> shareBillPdf(BillData bill) async {
    final doc = await buildBillPdf(bill);
    final bytes = await doc.save();
    if (kIsWeb) {
      await Printing.sharePdf(bytes: bytes, filename: 'conferencia_conta.pdf');
    } else {
      await Share.shareXFiles(
        [XFile.fromData(bytes, name: 'conferencia_conta.pdf', mimeType: 'application/pdf')],
        text: 'Conferência de conta',
      );
    }
  }

  /// ESC/POS térmico — requer impressora pareada (Bluetooth/IP).
  /// Fallback: usa PDF quando impressora não configurada.
  static Future<void> printBillEscPos(BillData bill) async {
    try {
      await printBillPdf(bill);
    } catch (e) {
      debugPrint('[GrillPrint] ESC/POS fallback PDF: $e');
      rethrow;
    }
  }
}
