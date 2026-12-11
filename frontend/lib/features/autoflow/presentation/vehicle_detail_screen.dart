import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../data/autoflow_providers.dart';
import '../data/models.dart';

class VehicleDetailScreen extends ConsumerWidget {
  const VehicleDetailScreen({super.key, required this.vehicleId});
  final String vehicleId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final vehicleAsync = ref.watch(vehicleDetailProvider(vehicleId));
    final costsAsync = ref.watch(vehicleCostsProvider(vehicleId));

    return Scaffold(
      appBar: AppBar(title: const Text('Detalhes do veículo')),
      body: vehicleAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Erro: $e')),
        data: (vehicle) {
          if (vehicle == null) return const Center(child: Text('Veículo não encontrado.'));
          final costsTotal = costsAsync.maybeWhen(
            data: (costs) => costs.fold<num>(0, (sum, c) => sum + ((c['amount'] as num?) ?? 0)),
            orElse: () => 0,
          );

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(vehicle.name, style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 4),
              Text(vehicle.plateOrChassis ?? '—'),
              const SizedBox(height: 4),
              Chip(label: Text(vehicle.statusLabel)),
              const SizedBox(height: 20),
              _InfoRow(label: 'Valor FIPE', value: formatCurrency(vehicle.fipeValue ?? 0)),
              _InfoRow(label: 'Custos adicionais', value: formatCurrency(costsTotal)),
              if (vehicle.status == 'sold')
                _InfoRow(label: 'Valor de venda', value: formatCurrency(vehicle.salePrice ?? 0)),
              if (vehicle.notes != null && vehicle.notes!.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text('Observações', style: Theme.of(context).textTheme.titleSmall),
                Text(vehicle.notes!),
              ],
              const Divider(height: 32),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Custos', style: Theme.of(context).textTheme.titleMedium),
                  TextButton.icon(
                    onPressed: () => _addCostDialog(context, ref),
                    icon: const Icon(Icons.add),
                    label: const Text('Adicionar'),
                  ),
                ],
              ),
              costsAsync.when(
                loading: () => const LinearProgressIndicator(),
                error: (e, _) => Text('Erro: $e'),
                data: (costs) => costs.isEmpty
                    ? const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Text('Nenhum custo lançado.'))
                    : Column(
                        children: costs
                            .map((c) => ListTile(
                                  dense: true,
                                  title: Text(c['description']?.toString() ?? c['category']?.toString() ?? 'Custo'),
                                  trailing: Text(formatCurrency((c['amount'] as num?) ?? 0)),
                                ))
                            .toList(),
                      ),
              ),
              const SizedBox(height: 24),
              if (vehicle.status == 'stock')
                FilledButton.icon(
                  onPressed: () => context.push('/autoflow/vendas/nova?vehicleId=${vehicle.id}'),
                  icon: const Icon(Icons.sell_outlined),
                  label: const Text('Registrar venda'),
                ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _addCostDialog(BuildContext context, WidgetRef ref) async {
    final descController = TextEditingController();
    final amountController = TextEditingController();
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Adicionar custo'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: descController, decoration: const InputDecoration(labelText: 'Descrição')),
            TextField(
              controller: amountController,
              decoration: const InputDecoration(labelText: 'Valor (R\$)'),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Salvar')),
        ],
      ),
    );
    if (result != true) return;
    final amount = double.tryParse(amountController.text.replaceAll(',', '.'));
    if (amount == null) return;
    await ref.read(autoflowApiProvider).addCostItem(vehicleId, description: descController.text.trim(), amount: amount);
    ref.invalidate(vehicleCostsProvider(vehicleId));
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}
