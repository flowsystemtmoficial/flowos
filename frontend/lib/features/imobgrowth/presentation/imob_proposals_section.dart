import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import 'package:flow_os/features/imobgrowth/data/imob_agreements.dart';
import 'package:flow_os/features/imobgrowth/data/imob_deals.dart';
import 'package:flow_os/features/imobgrowth/data/imobgrowth_repository.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_crm_widgets.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_shell.dart';

/// Propostas e contrapropostas dentro da ficha do lead.
class ImobProposalsSection extends ConsumerWidget {
  final ImobLead lead;
  const ImobProposalsSection({super.key, required this.lead});

  Future<bool> _run(BuildContext context, WidgetRef ref, Future<void> Function(ImobDealsRepository repo) action) async {
    final ok = await imobCrmRun(context, ref, (_, _) => action(ref.read(imobDealsRepositoryProvider)), leadId: lead.id);
    if (ok && context.mounted) ref.invalidate(imobProposalsProvider(lead.id));
    return ok;
  }

  Future<void> _accept(BuildContext context, WidgetRef ref, ImobProposal p) async {
    final commission = TextEditingController(text: p.commissionPercent == 0 ? '' : '${p.commissionPercent}');
    final broker = TextEditingController(text: p.brokerPercent == 0 ? '' : '${p.brokerPercent}');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.imob.surface,
        title: Text('Aceitar proposta?', style: imobText(16, weight: FontWeight.w800)),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('O lead vai para "Fechado" e o imóvel fica reservado.', style: imobText(13, color: context.imob.textSec)),
          const SizedBox(height: 12),
          TextField(controller: commission, style: imobText(14), decoration: imobInput(context, 'Comissão da venda', suffix: '%')),
          const SizedBox(height: 10),
          TextField(controller: broker, style: imobText(14), decoration: imobInput(context, 'Parte do corretor na comissão', suffix: '%')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Aceitar')),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    await _run(context, ref,
        (repo) => repo.decideProposal(p.id, 'accepted', commissionPercent: commission.text, brokerPercent: broker.text));
  }

  Future<void> _share(BuildContext context, WidgetRef ref, ImobProposal p) async {
    try {
      final tenant = ref.read(imobMyTenantProvider).valueOrNull;
      final font = await PdfGoogleFonts.plusJakartaSansRegular();
      final bold = await PdfGoogleFonts.plusJakartaSansBold();
      final doc = pw.Document();
      final creci = tenant?.creci == null ? '' : ' · CRECI ${tenant!.creci}';
      doc.addPage(pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        theme: pw.ThemeData.withFont(base: font, bold: bold),
        build: (_) => [
          pw.Text('${tenant?.name ?? ''}$creci', style: const pw.TextStyle(fontSize: 11)),
          pw.SizedBox(height: 16),
          pw.Text('${p.kindLabel} de compra ou locação', style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 16),
          pw.Text('Interessado: ${lead.name ?? ''}'),
          if (lead.phone != null) pw.Text('Telefone: ${lead.phone}'),
          pw.Text('Imóvel: ${p.propertyTitle}'),
          pw.Text('Valor: ${imobBrl(p.amount)}'),
          pw.Text('Data: ${imobDateTime(p.createdAt)}'),
          pw.SizedBox(height: 12),
          if (p.conditions.isNotEmpty) ...[pw.Text('Condições:'), pw.Paragraph(text: p.conditions)],
          pw.SizedBox(height: 48),
          pw.Text('______________________________\nInteressado'),
          pw.SizedBox(height: 32),
          pw.Text('______________________________\nProprietário'),
          pw.SizedBox(height: 24),
          pw.Text('Este documento registra uma intenção e não substitui o contrato.', style: const pw.TextStyle(fontSize: 9)),
        ],
      ));
      await Printing.sharePdf(bytes: await doc.save(), filename: 'proposta.pdf');
    } catch (e) {
      if (context.mounted) imobSnack(context, 'Não foi possível gerar o PDF: $e', error: true);
    }
  }

  static String _day(DateTime d) => '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final amount = TextEditingController();
    final conditions = TextEditingController();
    var kind = 'offer';
    String? propertyId;
    DateTime? validUntil;
    final properties = await ref.read(imobPropertiesProvider.future);
    if (!context.mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          backgroundColor: context.imob.surface,
          title: Text('Registrar proposta', style: imobText(16, weight: FontWeight.w800)),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'offer', label: Text('Proposta')),
                  ButtonSegment(value: 'counter', label: Text('Contraproposta')),
                ],
                selected: {kind},
                onSelectionChanged: (s) => setState(() => kind = s.first),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: 320,
                child: DropdownButtonFormField<String>(
                  isExpanded: true,
                  dropdownColor: context.imob.surfaceAlt,
                  style: imobText(14),
                  decoration: imobInput(context, lead.propertyTitle == null ? 'Imóvel' : 'Imóvel (vazio = o de interesse)'),
                  items: [
                    for (final p in properties)
                      DropdownMenuItem(value: p.id, child: Text(p.title, maxLines: 1, overflow: TextOverflow.ellipsis)),
                  ],
                  onChanged: (v) => propertyId = v,
                ),
              ),
              const SizedBox(height: 10),
              TextField(controller: amount, style: imobText(14), decoration: imobInput(context, 'Valor (só números)', prefix: 'R\$ '), keyboardType: TextInputType.number),
              const SizedBox(height: 10),
              TextField(controller: conditions, style: imobText(14), decoration: imobInput(context, 'Condições de pagamento'), minLines: 2, maxLines: 5),
              const SizedBox(height: 6),
              TextButton.icon(
                icon: const Icon(Icons.event_rounded, size: 16),
                label: Text(validUntil == null ? 'Validade (opcional)' : 'Válida até ${_day(validUntil!)}'),
                onPressed: () async {
                  final now = DateTime.now();
                  final picked = await showDatePicker(
                    context: ctx,
                    initialDate: validUntil ?? now,
                    firstDate: now,
                    lastDate: now.add(const Duration(days: 365)),
                  );
                  if (picked != null) setState(() => validUntil = picked);
                },
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Salvar')),
          ],
        ),
      ),
    );
    if (ok != true || !context.mounted) return;
    // Aceita "450.000" ou "450000,00".
    final value = double.tryParse(amount.text.replaceAll('.', '').replaceAll(',', '.').trim()) ?? 0;
    await _run(context, ref, (repo) => repo.createProposal({
          'leadId': lead.id,
          'propertyId': ?propertyId,
          'kind': kind,
          'amount': value,
          'conditions': conditions.text,
          if (validUntil != null) 'validUntil': validUntil!.toIso8601String().substring(0, 10),
        }));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final proposals = ref.watch(imobProposalsProvider(lead.id)).valueOrNull ?? const <ImobProposal>[];
    final isManager = ref.watch(imobMyTenantProvider).valueOrNull?.isManager ?? false;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final p in proposals)
        Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.fromLTRB(14, 10, 8, 8),
          decoration: BoxDecoration(
            color: context.imob.surface,
            borderRadius: BorderRadius.circular(context.imob.card(16)),
            border: Border.all(color: context.imob.border),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${p.kindLabel} · ${imobBrl(p.amount)} · ${p.statusLabel}', style: imobText(14, weight: FontWeight.w800)),
            if (p.validUntil != null)
              Text('Válida até ${_day(p.validUntil!)}', style: imobText(12, color: context.imob.textSec)),
            Text('${p.propertyTitle} · ${imobDateTime(p.createdAt)}', style: imobText(12, color: context.imob.textSec)),
            if (p.conditions.isNotEmpty) Text(p.conditions, style: imobText(12.5)),
            Wrap(children: [
              TextButton.icon(
                onPressed: () => _share(context, ref, p),
                icon: const Icon(Icons.picture_as_pdf_rounded, size: 16),
                label: const Text('PDF'),
              ),
              if (p.status != 'rejected')
                TextButton(
                  onPressed: () => context.go(agreementNewPath('sale', proposalId: p.id)),
                  child: const Text('Gerar contrato'),
                ),
              if (isManager && p.isPending) ...[
                TextButton(onPressed: () => _accept(context, ref, p), child: const Text('Aceitar')),
                TextButton(
                  onPressed: () => _run(context, ref, (repo) => repo.decideProposal(p.id, 'rejected')),
                  child: const Text('Recusar'),
                ),
              ],
            ]),
          ]),
        ),
      Align(
        alignment: Alignment.centerLeft,
        child: OutlinedButton.icon(
          onPressed: () => _add(context, ref),
          icon: const Icon(Icons.add_rounded, size: 16),
          label: const Text('Registrar proposta'),
        ),
      ),
    ]);
  }
}
