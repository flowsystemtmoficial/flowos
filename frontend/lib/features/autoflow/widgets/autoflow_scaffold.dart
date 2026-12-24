import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:flow_os/core/screens/screen_access.dart';
import '../data/autoflow_providers.dart';
import 'notifications_button.dart';

enum AutoflowSection {
  home('/autoflow/inicio', Icons.home_outlined, 'Resumo', adminOnly: false),
  vehicles('/autoflow/veiculos', Icons.directions_car_outlined, 'Veículos'),
  clients('/autoflow/clientes', Icons.people_outline, 'Clientes'),
  finance('/autoflow/financeiro', Icons.bar_chart_outlined, 'Financeiro'),
  settings('/admin/perfil', Icons.settings_outlined, 'Ajustes', adminOnly: false);

  const AutoflowSection(this.path, this.icon, this.label, {this.adminOnly = true});
  final String path;
  final IconData icon;
  final String label;
  final bool adminOnly;
}

/// Barra inferior no celular e NavigationRail no desktop.
class AutoflowScaffold extends ConsumerWidget {
  const AutoflowScaffold({
    super.key,
    required this.title,
    required this.body,
    required this.section,
    this.actions,
    this.floatingActionButton,
    this.bottom,
  });

  final String title;
  final Widget body;
  final AutoflowSection section;
  final List<Widget>? actions;
  final Widget? floatingActionButton;
  final PreferredSizeWidget? bottom;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAdmin = ref.watch(isAutoflowAdminProvider);
    final allowed = ref.watch(screenGateProvider);
    // Início e Ajustes nunca desligam, então sobram sempre as 2 abas que a NavigationBar exige.
    final sections = [
      for (final s in AutoflowSection.values)
        if ((isAdmin || !s.adminOnly) && allowed(s.path)) s,
    ];
    final index = sections.contains(section) ? sections.indexOf(section) : 0;
    final wide = MediaQuery.sizeOf(context).width >= 800;
    void open(int i) => context.go(sections[i].path);

    final page = Scaffold(
      appBar: AppBar(title: Text(title), actions: [...?actions, const NotificationsButton()], bottom: bottom),
      body: SafeArea(child: body),
      floatingActionButton: floatingActionButton,
      bottomNavigationBar: wide
          ? null
          : NavigationBar(
              selectedIndex: index,
              onDestinationSelected: open,
              destinations: [for (final s in sections) NavigationDestination(icon: Icon(s.icon), label: s.label)],
            ),
    );
    if (!wide) return page;
    return Material(
      child: Row(
        children: [
          SafeArea(
            child: NavigationRail(
              selectedIndex: index,
              onDestinationSelected: open,
              labelType: NavigationRailLabelType.all,
              destinations: [
                for (final s in sections) NavigationRailDestination(icon: Icon(s.icon), label: Text(s.label)),
              ],
            ),
          ),
          const VerticalDivider(width: 1),
          Expanded(child: page),
        ],
      ),
    );
  }
}
