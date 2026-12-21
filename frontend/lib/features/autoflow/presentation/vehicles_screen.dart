import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/autoflow_providers.dart';
import '../data/models.dart';
import '../widgets/autoflow_scaffold.dart';
import '../widgets/common.dart';

const _tabs = [
  (id: 'cars', label: 'Carros', description: 'Controle de carros — compra, custos e venda', empty: 'Nenhum carro cadastrado.'),
  (id: 'motos', label: 'Motos', description: 'Controle de motos — compra, custos e venda', empty: 'Nenhuma moto cadastrada.'),
  (id: 'sold', label: 'Vendidos', description: 'Histórico de vendas — motos e carros', empty: 'Nenhum veículo vendido.'),
];

class VehiclesScreen extends ConsumerStatefulWidget {
  const VehiclesScreen({super.key});

  @override
  ConsumerState<VehiclesScreen> createState() => _VehiclesScreenState();
}

class _VehiclesScreenState extends ConsumerState<VehiclesScreen> {
  static const _pageSize = 20;
  int _tab = 0;
  int _limit = _pageSize;
  String _search = '';
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _onSearch(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      if (mounted) {
        setState(() {
          _search = value.trim();
          _limit = _pageSize;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final tab = _tabs[_tab];
    final page = ref.watch(vehiclePageProvider((tab: tab.id, search: _search, limit: _limit)));

    return AutoflowScaffold(
      title: 'Veículos',
      section: AutoflowSection.vehicles,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/autoflow/veiculos/novo?tipo=${tab.id == 'motos' ? 'motorcycle' : 'car'}'),
        icon: const Icon(Icons.add),
        label: const Text('Veículo'),
      ),
      body: PageList(
        children: [
          SegmentedButton<int>(
            segments: [for (var i = 0; i < _tabs.length; i++) ButtonSegment(value: i, label: Text(_tabs[i].label))],
            selected: {_tab},
            onSelectionChanged: (s) => setState(() {
              _tab = s.first;
              _limit = _pageSize;
            }),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(tab.description, style: Theme.of(context).textTheme.bodySmall),
          ),
          TextField(
            onChanged: _onSearch,
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Buscar por nome, placa ou origem...',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          AsyncView(
            page,
            builder: (data) => Column(
              children: [
                if (data.items.isEmpty) EmptyState(_search.isEmpty ? tab.empty : 'Nenhum veículo encontrado.'),
                for (final vehicle in data.items) _VehicleCard(vehicle),
                if (data.hasMore)
                  TextButton(
                    onPressed: () => setState(() => _limit += _pageSize),
                    child: const Text('Carregar mais'),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _VehicleCard extends StatelessWidget {
  const _VehicleCard(this.vehicle);
  final AutoVehicle vehicle;

  @override
  Widget build(BuildContext context) {
    final profit = vehicle.profit;
    return Card(
      child: ListTile(
        onTap: () => context.push('/autoflow/veiculos/${vehicle.id}'),
        leading: RemotePhoto(
          vehicle.photoUrl,
          width: 56,
          height: 56,
          icon: vehicle.vehicleType == 'motorcycle' ? Icons.two_wheeler : Icons.directions_car,
        ),
        title: Text(vehicle.name, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text([
          vehicle.plateOrChassis ?? vehicle.statusLabel,
          'Custo ${formatCurrency(vehicle.totalCost)}',
          if (profit != null) 'Lucro ${formatCurrency(profit)}',
        ].join(' · ')),
        trailing: const Icon(Icons.chevron_right),
      ),
    );
  }
}
