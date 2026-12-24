import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:flow_os/features/imobgrowth/data/imob_erp.dart';
import 'package:flow_os/features/imobgrowth/presentation/erp/erp_widgets.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_clients_screen.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_shell.dart';

/// Régua de cobrança: o que vence em breve, hoje e o que está atrasado.
class ErpCollectionsScreen extends ConsumerWidget {
  const ErpCollectionsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => ErpPage(
        title: 'Régua de cobrança',
        tab: '/imobgrowth/gestao/regua',
        children: erpAsync(ref.watch(erpQueryProvider(erpQ('imob:erpListCollections'))), (data) {
          final rows = erpRows(data);
          if (rows.isEmpty) return const [ErpEmpty('Nada a cobrar por agora.')];
          final groups = {
            'Atrasadas': rows.where((r) => erpNum(r['daysToDue']) < 0),
            'Vencem hoje': rows.where((r) => erpNum(r['daysToDue']) == 0),
            'Vencem em até 5 dias': rows.where((r) => erpNum(r['daysToDue']) > 0),
          };
          return [
            for (final g in groups.entries)
              if (g.value.isNotEmpty) ...[
                Text('${g.key} (${g.value.length})', style: imobText(15, weight: FontWeight.w800)),
                for (final r in g.value) _card(context, ref, r),
              ],
          ];
        }),
      );

  Widget _card(BuildContext context, WidgetRef ref, Map<String, dynamic> r) {
    final days = erpNum(r['daysToDue']).toInt();
    final total = erpMoney(erpNum(r['total']));
    final due = erpDate(erpStr(r['dueDate']));
    final name = erpStr(r['renterName']);
    final phone = erpStr(r['renterPhone']);
    final link = erpStr(r['gatewayUrl']);
    final base = days < 0
        ? 'Olá, $name! O aluguel de $total venceu em $due. Pode me confirmar o pagamento?'
        : days == 0
            ? 'Olá, $name! Lembrando que o aluguel de $total vence hoje.'
            : 'Olá, $name! Lembrando que o aluguel de $total vence em $due.';
    final message = link.isEmpty ? base : '$base Pague por aqui: $link';
    return ErpCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('$name · ${erpStr(r['propertyTitle'])}', style: imobText(14, weight: FontWeight.w800)),
        Text('$total · vence $due${days < 0 ? ' · ${-days} dia(s) de atraso' : ''}', style: imobText(13)),
        if (erpStr(r['lastNote']).isNotEmpty)
          Text('Último contato: ${erpStr(r['lastNote'])}', style: imobText(12, color: context.imob.textSec)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 4, children: [
          if (phone.isNotEmpty)
            FilledButton(
              onPressed: () {
                imobOpenWhatsApp(phone, message);
                erpRun(context, ref, 'imob:erpLogContact', {'chargeId': erpId(r), 'note': 'WhatsApp aberto para cobrança'});
              },
              child: const Text('WhatsApp'),
            ),
          OutlinedButton(onPressed: () => _note(context, ref, erpId(r)), child: const Text('Anotar')),
          TextButton(
            onPressed: () => context.go('/imobgrowth/gestao/contratos/${erpStr(r['contractId'])}'),
            child: const Text('Ver contrato'),
          ),
        ]),
      ]),
    );
  }

  Future<void> _note(BuildContext context, WidgetRef ref, String chargeId) async {
    final note = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Anotar contato'),
        content: TextField(controller: note, maxLines: 3, decoration: imobInput(ctx, 'O que foi combinado')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Salvar')),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    await erpRun(context, ref, 'imob:erpLogContact', {'chargeId': chargeId, 'note': note.text.trim()});
  }
}

/// Contratos em época de reajuste.
class ErpAdjustmentsScreen extends ConsumerWidget {
  const ErpAdjustmentsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => ErpPage(
        title: 'Reajustes',
        tab: '/imobgrowth/gestao/reajustes',
        children: erpAsync(ref.watch(erpQueryProvider(erpQ('imob:erpAdjustmentsDue'))), (data) {
          final rows = erpRows(data);
          return [
            if (rows.isEmpty) const ErpEmpty('Nenhum contrato faz aniversário nos próximos 30 dias.'),
            for (final r in rows)
              ErpCard(
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${erpStr(r['renterName'])} · ${erpStr(r['propertyTitle'])}', style: imobText(14, weight: FontWeight.w800)),
                      Text(
                        '${erpMoney(erpNum(r['rentAmount']))} · ${erpAdjustIndexes[erpStr(r['adjustIndex'])] ?? ''} · '
                        'aniversário ${erpDate(erpStr(r['dueOn']))}',
                        style: imobText(12.5, color: context.imob.textSec),
                      ),
                    ]),
                  ),
                  FilledButton(
                    onPressed: () async {
                      final args = await showDialog<Map<String, dynamic>>(context: context, builder: (_) => _AdjustDialog(row: r));
                      if (args != null && context.mounted) await erpRun(context, ref, 'imob:erpApplyAdjustment', args);
                    },
                    child: const Text('Reajustar'),
                  ),
                ]),
              ),
          ];
        }),
      );
}

class _AdjustDialog extends ConsumerStatefulWidget {
  final Map<String, dynamic> row;
  const _AdjustDialog({required this.row});

  @override
  ConsumerState<_AdjustDialog> createState() => _AdjustDialogState();
}

class _AdjustDialogState extends ConsumerState<_AdjustDialog> {
  final _percent = TextEditingController();
  late String _from = erpStr(widget.row['dueOn']);
  String _source = 'Buscando o índice no Banco Central...';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _percent.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    var source = 'Informe o percentual do contrato.';
    try {
      final r = await ref.read(imobErpRepositoryProvider).query('imob:erpAdjustmentIndex', {'index': widget.row['adjustIndex']}) as Map;
      if (r['percent'] != null) {
        if (mounted && _percent.text.isEmpty) _percent.text = erpNum(r['percent']).toStringAsFixed(4).replaceAll('.', ',');
        source = 'Acumulado de 12 meses até ${r['until']} (Banco Central). Confira antes de aplicar.';
      }
    } catch (_) {
      // Sem o índice, o gestor digita o percentual.
    }
    if (mounted) setState(() => _source = source);
  }

  /// Aceita percentual com vírgula, inclusive negativo.
  double? get _value => double.tryParse(_percent.text.trim().replaceAll(',', '.'));

  @override
  Widget build(BuildContext context) {
    final rent = erpNum(widget.row['rentAmount']);
    final value = _value;
    return AlertDialog(
      title: const Text('Aplicar reajuste'),
      content: SizedBox(
        width: 380,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: _percent, decoration: imobInput(context, 'Percentual', suffix: '%'), onChanged: (_) => setState(() {})),
          Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text(_source, style: imobText(12))),
          ErpDateField(label: 'Vale a partir da competência de', value: _from, onChanged: (v) => setState(() => _from = v)),
          const SizedBox(height: 12),
          if (value != null)
            Text('${erpMoney(rent)} passa a ${erpMoney(rent * (1 + value / 100))}', style: imobText(14, weight: FontWeight.w800)),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(
          onPressed: value == null
              ? null
              : () => Navigator.pop(context, <String, dynamic>{
                    'contractId': erpId(widget.row),
                    'percent': value,
                    'fromCompetence': _from.substring(0, 7),
                  }),
          child: const Text('Aplicar'),
        ),
      ],
    );
  }
}
