import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/autoflow_providers.dart';
import '../../data/models.dart';
import '../../widgets/common.dart';
import '../../widgets/installments_table.dart';
import '../../widgets/sale_card.dart';
import 'client_form_dialog.dart';

class ClientDetailScreen extends ConsumerWidget {
  const ClientDetailScreen({super.key, required this.clientId});
  final String clientId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(clientDetailProvider(clientId));
    final client = detail.valueOrNull?.client;

    Future<void> remove() async {
      if (!await confirm(context, 'Excluir este cliente?',
          message: 'Contratos, parcelas e cobranças dele também são apagados, e os veículos voltam ao estoque. '
              'Não dá para desfazer.')) {
        return;
      }
      if (!context.mounted) return;
      final ok = await guard(context, () => ref.read(autoflowApiProvider).run('clients:remove', {'id': clientId}));
      if (ok && context.mounted) context.pop();
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Cliente'),
        actions: [
          if (client != null) ...[
            IconButton(
              tooltip: 'Editar',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => showDialog<void>(context: context, builder: (_) => ClientFormDialog(client: client)),
            ),
            IconButton(tooltip: 'Excluir', icon: const Icon(Icons.delete_outline), onPressed: remove),
          ],
        ],
      ),
      body: AsyncView(
        detail,
        builder: (data) {
          final overdue = data.installments
              .where((i) => i.status == 'overdue')
              .fold<num>(0, (s, i) => s + i.expectedAmount);
          return PageList(
            children: [
              Text(data.client.name, style: Theme.of(context).textTheme.headlineSmall),
              Text([
                clientTypeLabels[data.client.type] ?? data.client.type,
                if (data.client.phone?.isNotEmpty ?? false) data.client.phone!,
                if (data.client.email?.isNotEmpty ?? false) data.client.email!,
                if (data.client.cpf?.isNotEmpty ?? false) 'CPF ${data.client.cpf}',
              ].join(' · ')),
              if (data.client.notes?.isNotEmpty ?? false) Text(data.client.notes!),
              const SizedBox(height: 12),
              Text('Resumo financeiro', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              StatGrid([
                (label: 'Total contratado', value: formatCurrency(data.summary.totalExpected), hint: null),
                (label: 'Pago', value: formatCurrency(data.summary.totalPaid), hint: null),
                (label: 'Saldo', value: formatCurrency(data.summary.balance), hint: null),
                (label: 'Em atraso', value: formatCurrency(overdue), hint: '${data.summary.overdueCount} parcela(s)'),
              ]),
              const SizedBox(height: 12),
              SectionCard(
                title: 'Veículos e contratos',
                action: TextButton.icon(
                  onPressed: () => context.push('/autoflow/vendas/nova?clientId=$clientId'),
                  icon: const Icon(Icons.add),
                  label: const Text('Vincular veículo'),
                ),
                children: [
                  if (data.sales.isEmpty) const Text('Nenhum contrato.'),
                  for (final sale in data.sales)
                    Padding(padding: const EdgeInsets.only(bottom: 12), child: SaleHeader(sale)),
                ],
              ),
              SectionCard(title: 'Parcelas', children: [InstallmentsTable(data.installments, showVehicle: true)]),
            ],
          );
        },
      ),
    );
  }
}
