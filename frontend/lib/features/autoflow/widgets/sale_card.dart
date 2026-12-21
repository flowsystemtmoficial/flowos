import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/autoflow_providers.dart';
import '../data/models.dart';
import '../presentation/sales/sale_terms_screen.dart';
import 'common.dart';
import 'installments_table.dart';

/// Venda vigente dentro do detalhe do veículo.
class VehicleSaleSection extends ConsumerWidget {
  const VehicleSaleSection({super.key, required this.vehicle});
  final AutoVehicle vehicle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SectionCard(
      title: 'Venda e pagamentos',
      children: [
        AsyncView(
          ref.watch(vehicleSaleProvider(vehicle.id)),
          builder: (data) => data == null
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text('Nenhuma venda registrada para este veículo.'),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: () => context.push('/autoflow/vendas/nova?vehicleId=${vehicle.id}'),
                      icon: const Icon(Icons.sell_outlined),
                      label: const Text('Registrar venda'),
                    ),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SaleHeader(data.sale, showClient: true),
                    const Divider(),
                    InstallmentsTable(data.installments),
                  ],
                ),
        ),
      ],
    );
  }
}

/// Resumo de um contrato com o menu de ações.
class SaleHeader extends ConsumerWidget {
  const SaleHeader(this.sale, {super.key, this.showClient = false, this.money = formatCurrency});
  final AutoSale sale;
  final bool showClient;
  final String Function(num) money;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = sale.summary;
    final api = ref.read(autoflowApiProvider);

    Future<void> changeClient() async {
      final clientId = await showDialog<String>(context: context, builder: (_) => const _ClientPicker());
      if (clientId == null || !context.mounted) return;
      await guard(context, () => api.run('autoflow:reassignSaleClient', {'saleId': sale.id, 'clientId': clientId}),
          success: 'Cliente alterado.');
    }

    Future<void> relink() async {
      final vehicleId = await showDialog<String>(context: context, builder: (_) => const _VehiclePicker());
      if (vehicleId == null || !context.mounted) return;
      await guard(context, () => api.run('autoflow:relinkVehicle', {'saleId': sale.id, 'vehicleId': vehicleId}),
          success: 'Veículo vinculado.');
    }

    Future<void> cancel() async {
      if (!await confirm(context, 'Cancelar este contrato?',
          message: 'As parcelas em aberto são canceladas e o veículo volta ao estoque.', action: 'Cancelar contrato')) {
        return;
      }
      if (!context.mounted) return;
      await guard(context, () => api.run('vehicleSales:cancel', {'id': sale.id}));
    }

    final actions = <(String, VoidCallback)>[
      ('Editar condições', () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => SaleTermsScreen(sale)))),
      ('Trocar cliente', changeClient),
      if (sale.vehicleMissing) ('Vincular veículo', relink),
      ('Cancelar contrato', cancel),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: InkWell(
                onTap: showClient ? () => context.push('/autoflow/clientes/${sale.clientId}') : null,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(showClient ? sale.clientName : sale.vehicleName, style: Theme.of(context).textTheme.titleSmall),
                    Text([
                      if (showClient) sale.vehicleName,
                      saleStatusLabels[sale.status] ?? sale.status,
                      'Venda ${formatDate(sale.saleDate)}',
                      if (summary.overdueCount > 0) '${summary.overdueCount} em atraso',
                    ].join(' · ')),
                  ],
                ),
              ),
            ),
            if (sale.status != 'cancelled')
              PopupMenuButton<int>(
                tooltip: 'Ações do contrato',
                onSelected: (i) => actions[i].$2(),
                itemBuilder: (context) => [
                  for (var i = 0; i < actions.length; i++) PopupMenuItem(value: i, child: Text(actions[i].$1)),
                ],
              ),
          ],
        ),
        const SizedBox(height: 8),
        LinearProgressIndicator(value: (summary.progressPercent / 100).clamp(0, 1).toDouble()),
        const SizedBox(height: 4),
        Text('Total ${money(sale.totalAmount)} · Pago ${money(summary.totalPaid)} · Saldo ${money(summary.balance)}'),
      ],
    );
  }
}

class _ClientPicker extends ConsumerWidget {
  const _ClientPicker();

  @override
  Widget build(BuildContext context, WidgetRef ref) => SimpleDialog(
        title: const Text('Escolha o cliente'),
        children: [
          AsyncView(
            ref.watch(clientsProvider),
            builder: (clients) => Column(
              children: [
                if (clients.isEmpty) const EmptyState('Nenhum cliente cadastrado.'),
                for (final client in clients)
                  SimpleDialogOption(onPressed: () => Navigator.pop(context, client.id), child: Text(client.name)),
              ],
            ),
          ),
        ],
      );
}

class _VehiclePicker extends ConsumerWidget {
  const _VehiclePicker();

  @override
  Widget build(BuildContext context, WidgetRef ref) => SimpleDialog(
        title: const Text('Escolha o veículo'),
        children: [
          AsyncView(
            ref.watch(vehiclesProvider),
            builder: (vehicles) => Column(
              children: [
                if (vehicles.isEmpty) const EmptyState('Nenhum veículo cadastrado.'),
                for (final vehicle in vehicles)
                  SimpleDialogOption(
                    onPressed: () => Navigator.pop(context, vehicle.id),
                    child: Text('${vehicle.name} · ${vehicle.statusLabel}'),
                  ),
              ],
            ),
          ),
        ],
      );
}
