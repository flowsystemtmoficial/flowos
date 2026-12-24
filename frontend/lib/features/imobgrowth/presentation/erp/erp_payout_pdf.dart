import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import 'package:flow_os/features/imobgrowth/data/imob_erp.dart';

/// Demonstrativo de repasse ao proprietário.
Future<void> erpSharePayoutPdf(ErpPayout p, String agencyName) async {
  final doc = pw.Document(title: 'Demonstrativo de repasse', author: agencyName);
  final rows = [
    ['Recebimentos (sua parte)', erpMoney(p.gross)],
    ['Taxa de administração', '- ${erpMoney(p.adminFee)}'],
    if (p.intermediationFee > 0) ['Taxa de intermediação', '- ${erpMoney(p.intermediationFee)}'],
    if (p.irrf > 0) ['IRRF retido', '- ${erpMoney(p.irrf)}'],
    if (p.expenses > 0) ['Despesas${p.expensesNote.isEmpty ? '' : ': ${p.expensesNote}'}', '- ${erpMoney(p.expenses)}'],
    ['Valor do repasse', erpMoney(p.net)],
  ];
  doc.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a4,
      build: (_) => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.Text(agencyName, style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 4),
        pw.Text('Demonstrativo de repasse - competência ${erpMonth(p.competence)}'),
        pw.SizedBox(height: 16),
        pw.Text('Proprietário: ${p.ownerName}${p.ownerDocument.isEmpty ? '' : ' (${p.ownerDocument})'}'),
        pw.Text('Imóvel: ${p.propertyTitle}'),
        pw.Text('Inquilino: ${p.renterName}'),
        pw.Text('Participação: ${p.sharePercent.toStringAsFixed(0)}%'),
        pw.SizedBox(height: 16),
        pw.TableHelper.fromTextArray(
          headers: const ['Descrição', 'Valor'],
          data: rows,
          headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold),
          cellAlignments: const {1: pw.Alignment.centerRight},
        ),
        pw.SizedBox(height: 16),
        pw.Text(p.isPending
            ? 'Situação: a pagar.'
            : 'Pago em ${erpDate(p.paidOn)} via ${erpPayMethods[p.paidMethod] ?? p.paidMethod}.'),
      ]),
    ),
  );
  await Printing.sharePdf(bytes: await doc.save(), filename: 'repasse-${p.competence}.pdf');
}
