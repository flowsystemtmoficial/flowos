import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/autoflow_providers.dart';
import '../data/models.dart';
import '../widgets/common.dart';
import '../widgets/sale_card.dart';

class VehicleDetailScreen extends ConsumerWidget {
  const VehicleDetailScreen({super.key, required this.vehicleId});
  final String vehicleId;

  Future<void> _remove(BuildContext context, WidgetRef ref) async {
    if (!await confirm(context, 'Excluir este veículo e todos os custos?')) return;
    if (!context.mounted) return;
    final ok = await guard(context, () => ref.read(autoflowApiProvider).run('vehicles:remove', {'id': vehicleId}));
    if (ok && context.mounted) context.pop();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final vehicleAsync = ref.watch(vehicleDetailProvider(vehicleId));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Detalhes do veículo'),
        actions: [
          IconButton(
            tooltip: 'Editar',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => context.push('/autoflow/veiculos/$vehicleId/editar'),
          ),
          IconButton(tooltip: 'Excluir', icon: const Icon(Icons.delete_outline), onPressed: () => _remove(context, ref)),
        ],
      ),
      body: AsyncView(
        vehicleAsync,
        builder: (vehicle) {
          if (vehicle == null) return const EmptyState('Veículo não encontrado.');
          final profit = vehicle.profit;
          return PageList(
            children: [
              if (vehicle.photoUrl != null) ...[
                RemotePhoto(vehicle.photoUrl, height: 220, width: double.infinity, icon: Icons.directions_car),
                const SizedBox(height: 12),
              ],
              Text(vehicle.name, style: Theme.of(context).textTheme.headlineSmall),
              Text('${vehicle.plateOrChassis ?? 'Sem placa'} · ${vehicle.statusLabel}'),
              const SizedBox(height: 12),
              StatGrid([
                (label: 'FIPE', value: vehicle.fipeValue == null ? '—' : formatCurrency(vehicle.fipeValue!), hint: null),
                (label: 'Custo total', value: formatCurrency(vehicle.totalCost), hint: null),
                (label: 'Preço de venda', value: vehicle.salePrice == null ? '—' : formatCurrency(vehicle.salePrice!), hint: null),
                (
                  label: 'Lucro',
                  value: profit == null ? '—' : formatCurrency(profit),
                  hint: vehicle.marginPercent == null ? null : 'Margem ${vehicle.marginPercent}%',
                ),
              ]),
              const SizedBox(height: 12),
              SectionCard(
                title: 'Identificação',
                children: [
                  InfoRow('Origem', sourceTypeLabels[vehicle.sourceType] ?? '—'),
                  InfoRow(vehicle.sourceType == 'leilao' ? 'Leilão' : 'Fornecedor', vehicle.sourceName ?? '—'),
                  InfoRow('Compra', formatDate(vehicle.purchaseDate)),
                  InfoRow('Venda', formatDate(vehicle.saleDate)),
                ],
              ),
              _Costs(vehicleId: vehicleId),
              if (vehicle.notes?.isNotEmpty ?? false)
                SectionCard(title: 'Observações', children: [Text(vehicle.notes!)]),
              VehicleSaleSection(vehicle: vehicle),
            ],
          );
        },
      ),
    );
  }
}

class _Costs extends ConsumerWidget {
  const _Costs({required this.vehicleId});
  final String vehicleId;

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final description = TextEditingController();
    final amount = TextEditingController();
    final formKey = GlobalKey<FormState>();
    var category = 'custos';
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Adicionar custo'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: category,
                decoration: const InputDecoration(labelText: 'Categoria', border: OutlineInputBorder()),
                items: [for (final e in costCategoryLabels.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
                onChanged: (v) => category = v ?? category,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: description,
                decoration: const InputDecoration(labelText: 'Descrição', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 12),
              MoneyField(controller: amount, label: 'Valor', required: true),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) Navigator.pop(context, true);
            },
            child: const Text('Salvar'),
          ),
        ],
      ),
    );
    if (saved != true || !context.mounted) return;
    await guard(
      context,
      () => ref.read(autoflowApiProvider).run('vehicleCosts:add', {
        'vehicleId': vehicleId,
        'category': category,
        'description': description.text.trim(),
        'amount': parseMoney(amount.text),
      }),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SectionCard(
      title: 'Custos',
      action: TextButton.icon(onPressed: () => _add(context, ref), icon: const Icon(Icons.add), label: const Text('Adicionar')),
      children: [
        AsyncView(
          ref.watch(vehicleCostsProvider(vehicleId)),
          builder: (costs) => Column(
            children: [
              if (costs.isEmpty) const Text('Nenhum custo lançado.'),
              for (final category in costCategoryLabels.entries)
                if (costs.any((c) => c['category'] == category.key)) ...[
                  InfoRow(
                    category.value,
                    formatCurrency(costs
                        .where((c) => c['category'] == category.key)
                        .fold<num>(0, (sum, c) => sum + (c['amount'] as num))),
                  ),
                  for (final cost in costs.where((c) => c['category'] == category.key))
                    ListTile(
                      dense: true,
                      title: Text(cost['description'] as String? ?? category.value),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(formatCurrency(cost['amount'] as num)),
                          IconButton(
                            tooltip: 'Remover',
                            icon: const Icon(Icons.close, size: 18),
                            onPressed: () async {
                              if (!await confirm(context, 'Remover este custo?', action: 'Remover')) return;
                              if (!context.mounted) return;
                              await guard(context,
                                  () => ref.read(autoflowApiProvider).run('vehicleCosts:remove', {'id': cost['_id']}));
                            },
                          ),
                        ],
                      ),
                    ),
                ],
            ],
          ),
        ),
      ],
    );
  }
}
