import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class AutoflowScaffold extends StatelessWidget {
  const AutoflowScaffold({
    super.key,
    required this.title,
    required this.body,
    this.currentIndex = 0,
    this.actions,
    this.floatingActionButton,
  });

  final String title;
  final Widget body;
  final int currentIndex;
  final List<Widget>? actions;
  final Widget? floatingActionButton;

  static const _destinations = [
    ('/autoflow/veiculos', Icons.directions_car_outlined, 'Estoque'),
    ('/autoflow/clientes', Icons.people_outline, 'Clientes'),
    ('/autoflow/vendas', Icons.receipt_long_outlined, 'Vendas'),
    ('/autoflow/financeiro', Icons.bar_chart_outlined, 'Financeiro'),
    ('/admin/perfil', Icons.settings_outlined, 'Perfil'),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title), actions: actions),
      body: SafeArea(child: body),
      floatingActionButton: floatingActionButton,
      bottomNavigationBar: NavigationBar(
        selectedIndex: currentIndex,
        onDestinationSelected: (index) {
          if (index == currentIndex) return;
          context.go(_destinations[index].$1);
        },
        destinations: _destinations
            .map((d) => NavigationDestination(icon: Icon(d.$2), label: d.$3))
            .toList(),
      ),
    );
  }
}
