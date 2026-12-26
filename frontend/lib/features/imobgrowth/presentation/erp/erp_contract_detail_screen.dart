import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:flow_os/features/imobgrowth/data/imob_agreements.dart';
import 'package:flow_os/features/imobgrowth/data/imob_erp.dart';
import 'package:flow_os/features/imobgrowth/presentation/erp/erp_charge_card.dart';
import 'package:flow_os/features/imobgrowth/presentation/erp/erp_overview_screens.dart';
import 'package:flow_os/features/imobgrowth/presentation/erp/erp_person_dialog.dart';
import 'package:flow_os/features/imobgrowth/presentation/erp/erp_widgets.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_shell.dart';

class ErpContractDetailScreen extends ConsumerWidget {
  final String contractId;
  const ErpContractDetailScreen({super.key, required this.contractId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final charges = ref.watch(erpContractChargesProvider(contractId));
    return ErpPage(
      title: 'Contrato',
      children: erpAsync(ref.watch(erpContractProvider(contractId)), (data) {
        final c = data.contract;
        return [
          ErpCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(c.propertyTitle, style: imobText(16, weight: FontWeight.w800)),
              const SizedBox(height: 6),
              for (final line in [
                'Inquilino: ${c.renterName}',
                'Proprietário: ${data.owners.map((o) => '${o.name} (${o.sharePercent.toStringAsFixed(0)}%)').join(', ')}',
                if (c.guarantorName.isNotEmpty) 'Fiador: ${c.guarantorName}',
                '${erpMoney(c.rentAmount)} · dia ${c.dueDay} · ${c.termMonths} meses desde ${erpDate(c.startDate)}',
                'Administração ${c.adminFeePercent}% · intermediação ${c.intermediationPercent}% · reajuste ${erpAdjustIndexes[c.adjustIndex]}',
                '${erpGuarantees[c.guarantee]}${c.guaranteedPayout ? ' · repasse garantido' : ''}',
                'Atraso: multa ${c.lateFinePercent}% + ${c.interestMonthPercent}% ao mês · saída: ${c.terminationFineMonths} aluguéis',
                if (!c.isActive) 'Encerrado em ${erpDate(c.endDate)}',
                if (c.notes.isNotEmpty) c.notes,
              ])
                Text(line, style: imobText(13, color: context.imob.textSec)),
              const SizedBox(height: 10),
              Wrap(spacing: 8, runSpacing: 4, children: [
                OutlinedButton(onPressed: () => _edit(context, ref, c), child: const Text('Editar')),
                if (c.isActive)
                  FilledButton.tonal(
                    onPressed: () => context.go(agreementNewPath('rent', rentContractId: c.id)),
                    child: const Text('Gerar contrato'),
                  ),
                if (c.isActive)
                  OutlinedButton(
                    onPressed: () async {
                      final args = await showDialog<Map<String, dynamic>>(context: context, builder: (_) => _EndDialog(contractId: c.id));
                      if (args != null && context.mounted) await erpRun(context, ref, 'imob:erpEndContract', {'id': c.id, ...args});
                    },
                    child: const Text('Encerrar'),
                  ),
                TextButton(onPressed: () => _delete(context, ref), child: const Text('Excluir')),
              ]),
            ]),
          ),
          ErpContractChecklist(contractId: contractId),
          ...erpAsync(charges, (list) => [for (final h in list) ErpChargeCard(charge: h, showContract: false)]),
        ];
      }),
    );
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final ok = await erpConfirm(
      context,
      'Excluir contrato',
      'Use só para cadastro errado. O contrato e as parcelas são apagados e não voltam.',
      action: 'Excluir',
    );
    if (!ok || !context.mounted) return;
    final router = GoRouter.of(context);
    if (await erpRun(context, ref, 'imob:erpDeleteContract', {'id': contractId})) router.go('/imobgrowth/gestao/contratos');
  }

  Future<void> _edit(BuildContext context, WidgetRef ref, ErpContract c) async {
    final fee = TextEditingController(text: '${c.adminFeePercent}');
    final notes = TextEditingController(text: c.notes);
    var index = c.adjustIndex;
    var guarantee = c.guarantee;
    var guarantorId = c.guarantorId.isEmpty ? null : c.guarantorId;
    var guaranteed = c.guaranteedPayout;
    final terms = [
      ('lateFinePercent', 'Multa por atraso (%)', TextEditingController(text: '${c.lateFinePercent}')),
      ('interestMonthPercent', 'Juros ao mês (%)', TextEditingController(text: '${c.interestMonthPercent}')),
      ('earlyDiscountPercent', 'Desconto até o vencimento (%)', TextEditingController(text: '${c.earlyDiscountPercent}')),
      ('terminationFineMonths', 'Multa rescisória (aluguéis)', TextEditingController(text: '${c.terminationFineMonths}')),
    ];
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Editar contrato'),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                TextField(controller: fee, decoration: imobInput(ctx, 'Taxa de administração', suffix: '%')),
                const SizedBox(height: 10),
                ErpSelect(label: 'Reajuste', value: index, options: erpAdjustIndexes, onChanged: (v) => setState(() => index = v ?? index)),
                const SizedBox(height: 10),
                ErpSelect(label: 'Garantia', value: guarantee, options: erpGuarantees, onChanged: (v) => setState(() => guarantee = v ?? guarantee)),
                const SizedBox(height: 10),
                Consumer(
                  builder: (ctx, ref, _) => ErpPersonField(
                    label: 'Fiador',
                    value: guarantorId,
                    people: ref.watch(erpOptionsProvider).valueOrNull?.people ?? const [],
                    onChanged: (v) => setState(() => guarantorId = v),
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Repasse garantido'),
                  value: guaranteed,
                  onChanged: (v) => setState(() => guaranteed = v),
                ),
                for (final (_, label, controller) in terms)
                  Padding(padding: const EdgeInsets.only(bottom: 10), child: TextField(controller: controller, decoration: imobInput(ctx, label))),
                TextField(controller: notes, maxLines: 3, decoration: imobInput(ctx, 'Observações')),
              ]),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Salvar')),
          ],
        ),
      ),
    );
    if (ok != true || !context.mounted) return;
    final percent = erpParse(fee.text);
    if (percent == null) return imobSnack(context, 'Taxa inválida.', error: true);
    await erpRun(context, ref, 'imob:erpUpdateContract', {
      'id': contractId,
      'adminFeePercent': percent,
      'adjustIndex': index,
      'guarantee': guarantee,
      'guarantorId': guarantorId,
      'guaranteedPayout': guaranteed,
      'notes': notes.text.trim(),
      for (final (key, _, controller) in terms) key: erpParse(controller.text) ?? -1,
    });
  }
}

/// Data de saída com a prévia da multa rescisória e das parcelas atrasadas.
class _EndDialog extends ConsumerStatefulWidget {
  final String contractId;
  const _EndDialog({required this.contractId});

  @override
  ConsumerState<_EndDialog> createState() => _EndDialogState();
}

class _EndDialogState extends ConsumerState<_EndDialog> {
  String _endDate = erpIso(DateTime.now());
  bool _republish = false;
  bool _prorate = true;
  final _fine = TextEditingController();
  String _overdue = '';
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _preview();
  }

  @override
  void dispose() {
    _fine.dispose();
    super.dispose();
  }

  Future<void> _preview() async {
    final date = _endDate;
    setState(() => _loading = true);
    try {
      final p = await ref.read(imobErpRepositoryProvider).query('imob:erpTerminationPreview', {'id': widget.contractId, 'endDate': date}) as Map;
      if (!mounted || date != _endDate) return;
      _fine.text = erpNum(p['fine']).toStringAsFixed(2).replaceAll('.', ',');
      final n = erpNum(p['overdueCount']).toInt();
      _overdue = n == 0 ? 'Sem parcelas atrasadas.' : '$n parcela(s) atrasada(s): ${erpMoney(erpNum(p['overdueTotal']))}.';
    } catch (e) {
      if (mounted) imobSnack(context, '$e'.replaceFirst('Exception: ', ''), error: true);
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Encerrar contrato'),
        content: SizedBox(
          width: 400,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              ErpDateField(
                label: 'Data de saída',
                value: _endDate,
                onChanged: (v) {
                  _endDate = v;
                  _preview();
                },
              ),
              const SizedBox(height: 10),
              TextField(controller: _fine, decoration: imobInput(context, 'Multa rescisória (0 para isentar)', prefix: 'R\$ ')),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Cobrar só os dias do mês da saída'),
                value: _prorate,
                onChanged: (v) => setState(() => _prorate = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Publicar o imóvel de novo'),
                value: _republish,
                onChanged: (v) => setState(() => _republish = v),
              ),
              Text('$_overdue As parcelas dos meses seguintes são canceladas.'),
            ]),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
          FilledButton(
            onPressed: _loading
                ? null
                : () {
                    final fine = erpParse(_fine.text);
                    if (fine == null) return imobSnack(context, 'Multa inválida.', error: true);
                    Navigator.pop(context, <String, dynamic>{
                      'endDate': _endDate,
                      'republish': _republish,
                      'prorate': _prorate,
                      'fineAmount': fine,
                    });
                  },
            child: const Text('Encerrar'),
          ),
        ],
      );
}
