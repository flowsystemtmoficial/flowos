import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../data/autoflow_providers.dart';
import '../data/models.dart';
import '../widgets/autoflow_scaffold.dart';

class VehiclesScreen extends ConsumerStatefulWidget {
  const VehiclesScreen({super.key});

  @override
  ConsumerState<VehiclesScreen> createState() => _VehiclesScreenState();
}

class _VehiclesScreenState extends ConsumerState<VehiclesScreen> {
  String? _statusFilter;

  @override
  Widget build(BuildContext context) {
    final vehiclesAsync = ref.watch(vehiclesProvider(_statusFilter));

    return AutoflowScaffold(
      title: 'Estoque',
      currentIndex: 0,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/autoflow/veiculos/novo'),
        icon: const Icon(Icons.add),
        label: const Text('Veículo'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  ChoiceChip(
                    label: const Text('Todos'),
                    selected: _statusFilter == null,
                    onSelected: (_) => setState(() => _statusFilter = null),
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: const Text('Em estoque'),
                    selected: _statusFilter == 'stock',
                    onSelected: (_) => setState(() => _statusFilter = 'stock'),
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: const Text('Vendidos'),
                    selected: _statusFilter == 'sold',
                    onSelected: (_) => setState(() => _statusFilter = 'sold'),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: vehiclesAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Center(child: Text('Erro ao carregar veículos: $err')),
              data: (vehicles) {
                if (vehicles.isEmpty) {
                  return const Center(child: Text('Nenhum veículo cadastrado ainda.'));
                }
                return RefreshIndicator(
                  onRefresh: () async => ref.invalidate(vehiclesProvider(_statusFilter)),
                  child: ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    itemCount: vehicles.length,
                    itemBuilder: (context, index) => _VehicleCard(vehicle: vehicles[index]),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _VehicleCard extends StatelessWidget {
  const _VehicleCard({required this.vehicle});
  final AutoVehicle vehicle;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: ListTile(
        onTap: () => context.push('/autoflow/veiculos/${vehicle.id}'),
        leading: CircleAvatar(
          child: Icon(vehicle.vehicleType == 'motorcycle' ? Icons.two_wheeler : Icons.directions_car),
        ),
        title: Text(vehicle.name, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(vehicle.plateOrChassis ?? vehicle.statusLabel),
        trailing: Text(
          formatCurrency(vehicle.status == 'sold' ? (vehicle.salePrice ?? 0) : (vehicle.fipeValue ?? 0)),
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}
