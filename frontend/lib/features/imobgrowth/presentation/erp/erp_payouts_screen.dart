import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:flow_os/features/imobgrowth/data/imob_erp.dart';
import 'package:flow_os/features/imobgrowth/data/imobgrowth_repository.dart';
import 'package:flow_os/features/imobgrowth/presentation/erp/erp_payout_pdf.dart';
import 'package:flow_os/features/imobgrowth/presentation/erp/erp_widgets.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_shell.dart';

class ErpPayoutsScreen extends ConsumerStatefulWidget {
  const ErpPayoutsScreen({super.key});

  @override
  ConsumerState<ErpPayoutsScreen> createState() => _ErpPayoutsScreenState();
}

class _ErpPayoutsScreenState extends ConsumerState<ErpPayoutsScreen> {
  String _status = 'pending';

  @override
  Widget build(BuildContext context) => ErpPage(
        title: 'Repasses',
        tab: '/imobgrowth/gestao/repasses',
        children: [
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'pending', label: Text('A pagar')),
              ButtonSegment(value: 'paid', label: Text('Pagos')),
            ],
            selected: {_status},
            onSelectionChanged: (s) => setState(() => _status = s.first),
          ),
          ...erpAsync(ref.watch(erpPayoutsProvider(_status)), (list) => [
                if (list.isEmpty)
                  ErpEmpty(_status == 'pending' ? 'Nenhum repasse a pagar.' : 'Nenhum repasse pago ainda.')
                else
                  Text('Total ${erpMoney(list.fold<double>(0, (s, p) => s + p.net))}',
                      textAlign: TextAlign.center, style: imobText(13, color: context.imob.textSec)),
                for (final p in list) _card(p),
              ]),
        ],
      );

  Widget _card(ErpPayout p) => ErpCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(p.ownerName, style: imobText(14.5, weight: FontWeight.w800))),
            Text(erpMoney(p.net), style: imobText(15, weight: FontWeight.w900)),
          ]),
          const SizedBox(height: 3),
          Text('${p.propertyTitle} · competência ${erpMonth(p.competence)}', style: imobText(12.5, color: context.imob.textSec)),
          Text(
            [
              'Bruto ${erpMoney(p.gross)}',
              'administração ${erpMoney(p.adminFee)}',
              if (p.intermediationFee > 0) 'intermediação ${erpMoney(p.intermediationFee)}',
              if (p.irrf > 0) 'IRRF ${erpMoney(p.irrf)}',
              if (p.expenses > 0) 'despesas ${erpMoney(p.expenses)}',
            ].join(' · '),
            style: imobText(12, color: context.imob.textSec),
          ),
          if (p.ownerPixKey.isNotEmpty) SelectableText('Pix: ${p.ownerPixKey}', style: imobText(12.5)),
          // Repasse garantido: o inquilino ainda não pagou esta parcela.
          if (p.chargeStatus != 'paid')
            Padding(padding: const EdgeInsets.only(top: 6), child: ErpBadge('Aluguel ainda não recebido', context.imob.danger)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 4, children: [
            if (p.isPending) ...[
              FilledButton(onPressed: () => _pay(p), child: const Text('Marcar como pago')),
              OutlinedButton(onPressed: () => _expenses(p), child: const Text('Despesas')),
            ] else
              TextButton(
                onPressed: () async {
                  if (await erpConfirm(context, 'Desfazer repasse', 'O repasse volta para "A pagar".') && mounted) {
                    await erpRun(context, ref, 'imob:erpReopenPayout', {'id': p.id});
                  }
                },
                child: const Text('Desfazer'),
              ),
            TextButton.icon(
              onPressed: () => erpSharePayoutPdf(p, ref.read(imobMyTenantProvider).valueOrNull?.name ?? 'Imobiliária'),
              icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
              label: const Text('Demonstrativo'),
            ),
          ]),
        ]),
      );

  Future<void> _pay(ErpPayout p) async {
    final payment = await erpAskPayment(context, 'Repasse de ${erpMoney(p.net)}');
    if (payment == null || !mounted) return;
    await erpRun(context, ref, 'imob:erpPayPayout', {'id': p.id, 'paidOn': payment.paidOn, 'method': payment.method});
  }

  Future<void> _expenses(ErpPayout p) async {
    final value = TextEditingController(text: p.expenses > 0 ? p.expenses.toStringAsFixed(2).replaceAll('.', ',') : '');
    final note = TextEditingController(text: p.expensesNote);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Despesas do proprietário'),
        content: SizedBox(
          width: 360,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: value, decoration: imobInput(ctx, 'Valor a descontar', prefix: 'R\$ ')),
            const SizedBox(height: 10),
            TextField(controller: note, decoration: imobInput(ctx, 'Motivo (ex.: conserto)')),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Salvar')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final amount = erpParse(value.text);
    if (amount == null) return imobSnack(context, 'Valor inválido.', error: true);
    await erpRun(context, ref, 'imob:erpUpdatePayout', {'id': p.id, 'expenses': amount, 'expensesNote': note.text.trim()});
  }
}
