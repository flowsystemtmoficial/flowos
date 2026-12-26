import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:flow_os/features/imobgrowth/data/imob_agreements.dart';
import 'package:flow_os/features/imobgrowth/data/imobgrowth_repository.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_shell.dart';

/// Um contrato: links de cada pessoa, quem já confirmou, texto e PDF.
class ImobAgreementDetailScreen extends ConsumerWidget {
  final String agreementId;
  const ImobAgreementDetailScreen({super.key, required this.agreementId});

  Future<bool> _confirm(BuildContext context, String title, String message, String action) async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Voltar')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(action)),
          ],
        ),
      ) ??
      false;

  Future<bool> _run(BuildContext context, WidgetRef ref, Future<void> Function(ImobAgreementRepository repo) action) async {
    try {
      await action(ref.read(imobAgreementRepositoryProvider));
      ref.invalidate(imobAgreementsProvider);
      ref.invalidate(imobAgreementProvider(agreementId));
      return true;
    } catch (e) {
      if (context.mounted) imobSnack(context, imobErrorText(e), error: true);
      return false;
    }
  }

  void _whatsapp(AgreementSigner s, String title, String url) {
    var phone = s.phone.replaceAll(RegExp(r'\D'), '');
    if (phone.length == 10 || phone.length == 11) phone = '55$phone';
    final text = Uri.encodeComponent('Olá, ${s.name.split(' ').first}! Leia e confirme o documento "$title": $url');
    launchUrl(Uri.parse('https://wa.me/$phone?text=$text'), mode: LaunchMode.externalApplication);
  }

  Future<void> _pdf(BuildContext context, WidgetRef ref, Agreement a) async {
    try {
      final agency = ref.read(imobMyTenantProvider).valueOrNull?.name ?? '';
      final font = await PdfGoogleFonts.plusJakartaSansRegular();
      final bold = await PdfGoogleFonts.plusJakartaSansBold();
      final doc = pw.Document(title: a.title, author: agency);
      doc.addPage(pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        theme: pw.ThemeData.withFont(base: font, bold: bold),
        build: (_) => [
          pw.Text(agency, style: const pw.TextStyle(fontSize: 11)),
          pw.SizedBox(height: 8),
          pw.Text(a.title, style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 14),
          // Um bloco por parágrafo, para o texto quebrar entre páginas.
          for (final line in a.body.split('\n'))
            if (line.trim().isEmpty)
              pw.SizedBox(height: 8)
            else
              pw.Paragraph(text: line, style: const pw.TextStyle(fontSize: 10.5), margin: const pw.EdgeInsets.only(bottom: 3)),
          pw.SizedBox(height: 16),
          pw.Text('Confirmações eletrônicas', style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
          for (final s in a.signers)
            pw.Paragraph(
              style: const pw.TextStyle(fontSize: 9.5),
              text: s.acceptedAt == null
                  ? '${s.role.isEmpty ? '' : '${s.role}: '}${s.name} - aguardando'
                  : '${s.role.isEmpty ? '' : '${s.role}: '}${s.acceptedName} - ${s.acceptedDocument} - '
                      '${imobWhen(s.acceptedAt)} - IP ${s.ip}',
            ),
          pw.Text('Registro do texto (SHA-256): ${a.bodyHash}', style: const pw.TextStyle(fontSize: 8)),
        ],
      ));
      await Printing.sharePdf(bytes: await doc.save(), filename: 'contrato.pdf');
    } catch (e) {
      if (context.mounted) imobSnack(context, 'Não foi possível gerar o PDF: $e', error: true);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(imobAgreementProvider(agreementId));
    final tenant = ref.watch(imobMyTenantProvider).valueOrNull;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: ImobCentered(
        child: async.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => ImobError(e, onRetry: () => ref.invalidate(imobAgreementProvider(agreementId))),
          data: (a) => RefreshIndicator(
            onRefresh: () async => ref.invalidate(imobAgreementProvider(agreementId)),
            child: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 32), children: [
              ImobHeader(
                eyebrow: kAgreementStatuses[a.status] ?? a.status,
                title: a.title,
                trailing: ImobHeaderButton(
                  icon: Icons.close_rounded,
                  tooltip: 'Fechar',
                  onPressed: () => context.go('/imobgrowth/contratos-digitais'),
                ),
              ),
              if (a.status == 'draft')
                Wrap(spacing: 8, runSpacing: 8, children: [
                  FilledButton(
                    onPressed: () => _run(context, ref, (r) => r.send(a.id)),
                    child: const Text('Liberar os links'),
                  ),
                  OutlinedButton(
                    onPressed: () => context.go('/imobgrowth/contratos-digitais/novo?id=${a.id}'),
                    child: const Text('Editar'),
                  ),
                  TextButton(
                    onPressed: () async {
                      final router = GoRouter.of(context);
                      if (!await _confirm(context, 'Excluir rascunho?', 'Não dá para desfazer.', 'Excluir')) return;
                      if (context.mounted && await _run(context, ref, (r) => r.delete(a.id))) {
                        router.go('/imobgrowth/contratos-digitais');
                      }
                    },
                    child: const Text('Excluir'),
                  ),
                ]),
              const SizedBox(height: 8),
              for (final s in a.signers)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text([if (s.role.isNotEmpty) s.role, s.name].join(': '), style: imobText(14, weight: FontWeight.w800)),
                      Text(
                        s.acceptedAt != null
                            ? 'Confirmou em ${imobWhen(s.acceptedAt)} · ${s.acceptedName} · ${s.acceptedDocument} · IP ${s.ip}'
                            : s.viewedAt != null
                                ? 'Abriu o link em ${imobWhen(s.viewedAt)}, ainda não confirmou.'
                                : 'Ainda não abriu.',
                        style: imobText(12,
                            color: s.acceptedAt != null ? context.imob.success : context.imob.textSec),
                      ),
                      if (a.status == 'sent' && s.acceptedAt == null && tenant != null && s.token.isNotEmpty)
                        Wrap(children: [
                          TextButton.icon(
                            onPressed: () => _whatsapp(s, a.title, ImobUrls.contract(tenant, s.token)),
                            icon: const Icon(Icons.send_rounded, size: 16),
                            label: const Text('Enviar'),
                          ),
                          TextButton.icon(
                            onPressed: () async {
                              await Clipboard.setData(ClipboardData(text: ImobUrls.contract(tenant, s.token)));
                              if (context.mounted) imobSnack(context, 'Link de ${s.name} copiado.');
                            },
                            icon: const Icon(Icons.copy_rounded, size: 16),
                            label: const Text('Copiar link'),
                          ),
                          TextButton(
                            // ?previa=1: a conferência do corretor não conta como abertura do cliente.
                            onPressed: () => launchUrl(Uri.parse('${ImobUrls.contract(tenant, s.token)}?previa=1'),
                                mode: LaunchMode.externalApplication),
                            child: const Text('Ver'),
                          ),
                        ]),
                    ]),
                  ),
                ),
              Wrap(spacing: 8, runSpacing: 8, children: [
                if (a.status == 'sent' || a.status == 'accepted')
                  OutlinedButton.icon(
                    onPressed: () => _pdf(context, ref, a),
                    icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                    label: const Text('PDF'),
                  ),
                if (a.status == 'sent')
                  TextButton(
                    onPressed: () async {
                      if (!await _confirm(context, 'Cancelar contrato?', 'Os links deixam de aceitar confirmação.', 'Cancelar contrato')) {
                        return;
                      }
                      if (context.mounted) await _run(context, ref, (r) => r.cancel(a.id));
                    },
                    child: const Text('Cancelar contrato'),
                  ),
              ]),
              const SizedBox(height: 12),
              SelectableText(a.body, style: imobText(13.5).copyWith(height: 1.5)),
            ]),
          ),
        ),
      ),
    );
  }
}
