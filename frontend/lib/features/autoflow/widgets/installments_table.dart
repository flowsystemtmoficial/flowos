import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/autoflow_providers.dart';
import '../data/models.dart';
import 'charge_dialog.dart';
import 'common.dart';

/// Parcelas com as ações; usada no veículo, no cliente e no Financeiro.
class InstallmentsTable extends ConsumerWidget {
  const InstallmentsTable(this.installments, {super.key, this.showClient = false, this.showVehicle = false, this.money = formatCurrency});

  final List<AutoInstallment> installments;
  final bool showClient;
  final bool showVehicle;
  final String Function(num) money;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (installments.isEmpty) return const Text('Nenhuma parcela.');
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        for (final item in installments)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              switch (item.status) {
                'paid' => Icons.check_circle,
                'overdue' => Icons.error_outline,
                _ => Icons.schedule,
              },
              color: switch (item.status) {
                'paid' => Colors.green,
                'overdue' => scheme.error,
                _ => scheme.outline,
              },
            ),
            title: Text('${item.label} · ${money(item.status == 'paid' ? item.paidAmount : item.expectedAmount)}'),
            subtitle: Text([
              'Vence ${formatDate(item.dueDate)}',
              installmentStatusLabels[item.status] ?? item.status,
              if (item.status == 'paid' && item.paidDate != null) 'em ${formatDate(item.paidDate)}',
              if (item.status == 'paid' && item.paymentMethod != null)
                paymentMethodLabels[item.paymentMethod] ?? item.paymentMethod!,
              if (showClient) item.clientName,
              if (showVehicle) item.vehicleName,
              if (item.notes?.isNotEmpty ?? false) item.notes!,
            ].join(' · ')),
            trailing: _InstallmentMenu(item),
          ),
      ],
    );
  }
}

class _InstallmentMenu extends ConsumerWidget {
  const _InstallmentMenu(this.item);
  final AutoInstallment item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final api = ref.read(autoflowApiProvider);

    Future<void> whatsapp() => guard(context, () async {
          final res = asJson(await api.action('autoflow:whatsappCharge', {'installmentId': item.id}));
          api.refresh();
          await launchUrl(Uri.parse(res['url'] as String), mode: LaunchMode.externalApplication);
        });

    Future<void> dueDate() async {
      final picked = await showDatePicker(
        context: context,
        initialDate: DateTime.tryParse(item.dueDate) ?? DateTime.now(),
        firstDate: DateTime(2000),
        lastDate: DateTime(2100),
        helpText: 'As próximas parcelas em aberto acompanham',
      );
      if (picked == null || !context.mounted) return;
      await guard(context, () => api.run('vehicleInstallments:updateDueDate', {'id': item.id, 'dueDate': isoDate(picked)}),
          success: 'Vencimento alterado.');
    }

    Future<void> edit(String field, String title, String initial) async {
      final controller = TextEditingController(text: initial);
      final saved = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: field == 'expectedAmount'
              ? MoneyField(controller: controller, label: 'Valor')
              : TextField(controller: controller, maxLines: 3, autofocus: true),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Salvar')),
          ],
        ),
      );
      if (saved != true || !context.mounted) return;
      final value = field == 'expectedAmount' ? parseMoney(controller.text) : controller.text.trim();
      if (value == null) return showMessage(context, 'Valor inválido.');
      await guard(context, () => api.run('autoflow:updateInstallment', {'id': item.id, field: value}));
    }

    Future<void> attach() async {
      final storageId = await pickAndUpload(context, ref, allowPdf: true);
      if (storageId == null || !context.mounted) return;
      await guard(context, () => api.run('autoflow:attachProof', {'id': item.id, 'paymentProofStorageId': storageId}),
          success: 'Comprovante anexado.');
    }

    Future<void> remove() async {
      if (!await confirm(context, 'Excluir ${item.label.toLowerCase()}?')) return;
      if (!context.mounted) return;
      await guard(context, () => api.run('autoflow:cancelInstallment', {'id': item.id}));
    }

    final actions = <(String, VoidCallback)>[
      if (item.isOpen) ...[
        ('Cobrar no WhatsApp', whatsapp),
        ('Gerar Pix', () => showDialog<void>(context: context, builder: (_) => ChargeDialog(item))),
        ('Marcar como pago', () => showDialog<void>(context: context, builder: (_) => _MarkPaidDialog(item))),
      ],
      if (item.status != 'cancelled') ('Alterar vencimento', dueDate),
      if (item.isOpen) ('Alterar valor', () => edit('expectedAmount', 'Alterar valor', moneyInput(item.expectedAmount))),
      ('Anexar comprovante', attach),
      if (item.proofUrl != null)
        ('Ver comprovante', () => launchUrl(Uri.parse(item.proofUrl!), mode: LaunchMode.externalApplication)),
      if (item.isOpen) ('Observação', () => edit('notes', 'Observação', item.notes ?? '')),
      if (item.isOpen) ('Excluir parcela', remove),
    ];

    return PopupMenuButton<int>(
      tooltip: 'Ações',
      onSelected: (i) => actions[i].$2(),
      itemBuilder: (context) => [
        for (var i = 0; i < actions.length; i++) PopupMenuItem(value: i, child: Text(actions[i].$1)),
      ],
    );
  }
}

class _MarkPaidDialog extends ConsumerStatefulWidget {
  const _MarkPaidDialog(this.item);
  final AutoInstallment item;

  @override
  ConsumerState<_MarkPaidDialog> createState() => _MarkPaidDialogState();
}

class _MarkPaidDialogState extends ConsumerState<_MarkPaidDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _amount = TextEditingController(text: moneyInput(widget.item.expectedAmount));
  String _method = 'pix';
  String? _date = isoDate(DateTime.now());
  String? _proofId;
  bool _saving = false;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final ok = await guard(
      context,
      () => ref.read(autoflowApiProvider).run('vehicleInstallments:markPaid', {
        'id': widget.item.id,
        'paidAmount': parseMoney(_amount.text),
        'paymentMethod': _method,
        'paidDate': _date,
        'paymentProofStorageId': _proofId,
      }),
      success: 'Pagamento registrado.',
    );
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context);
    } else {
      setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Marcar ${widget.item.label.toLowerCase()} como paga'),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 4),
              MoneyField(controller: _amount, label: 'Valor pago', required: true),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _method,
                decoration: const InputDecoration(labelText: 'Método de pagamento', border: OutlineInputBorder()),
                items: [
                  for (final e in paymentMethodLabels.entries) DropdownMenuItem(value: e.key, child: Text(e.value)),
                ],
                onChanged: (v) => _method = v ?? _method,
              ),
              const SizedBox(height: 12),
              DateField(label: 'Data do pagamento', value: _date, clearable: false, onChanged: (v) => setState(() => _date = v)),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () async {
                  final id = await pickAndUpload(context, ref, allowPdf: true);
                  if (id != null && mounted) setState(() => _proofId = id);
                },
                icon: Icon(_proofId == null ? Icons.attach_file : Icons.check),
                label: Text(_proofId == null ? 'Comprovante (opcional)' : 'Comprovante anexado'),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(onPressed: _saving ? null : _save, child: const Text('Confirmar')),
      ],
    );
  }
}
