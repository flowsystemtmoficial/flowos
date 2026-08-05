import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../config/app_config.dart';
import '../theme/flow_background.dart';
import '../auth/auth_service.dart';
import '../widgets/flow_logo.dart';
import 'flow_navigation_shell.dart';
import 'models/navigation_models.dart';

class AdminShell extends ConsumerWidget {
  final StatefulNavigationShell navigationShell;

  const AdminShell({Key? key, required this.navigationShell}) : super(key: key);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appConfig = ref.watch(appConfigProvider);
    final primaryColor = appConfig.primaryColor;

    return FlowBackground(
      child: FlowNavigationShell(
        navigationShell: navigationShell,
        primaryColor: primaryColor,
        webLogo: const FlowLogo(size: 64),
        tabs: const [
          NavigationTab(
            icon: Icons.dashboard_outlined,
            activeIcon: Icons.dashboard,
            label: 'Dashboard',
          ),
          NavigationTab(
            icon: Icons.apps_outlined,
            activeIcon: Icons.apps,
            label: 'Produtos',
          ),
          NavigationTab(
            icon: Icons.gps_not_fixed,
            activeIcon: Icons.gps_fixed,
            label: 'Rastreadores',
          ),
          NavigationTab(
            icon: Icons.assignment_outlined,
            activeIcon: Icons.assignment_rounded,
            label: 'Tarefas',
          ),
          NavigationTab(
            icon: Icons.account_balance_wallet_outlined,
            activeIcon: Icons.account_balance_wallet,
            label: 'Custos',
          ),
          NavigationTab(
            icon: Icons.dns_outlined,
            activeIcon: Icons.dns,
            label: 'Servidor VPS',
          ),
          NavigationTab(
            icon: Icons.settings_outlined,
            activeIcon: Icons.settings,
            label: 'Ajustes',
          ),
        ],
        adminOptions: [
          AdminMenuOption(
            icon: Icons.person_add_alt_1_rounded,
            title: 'Novo Cliente',
            color: primaryColor,
            onTap: () {
              Navigator.pop(context);
              context.push('/admin/new_client');
            },
          ),
          AdminMenuOption(
            icon: Icons.info_outline,
            title: 'Sobre o App',
            color: Colors.white,
            onTap: () {
              Navigator.pop(context);
              context.push('/about_app');
            },
          ),
          AdminMenuOption(
            icon: Icons.logout_rounded,
            title: 'Sair do Painel',
            color: Colors.redAccent,
            onTap: () {
              Navigator.pop(context);
              ref.read(authStateProvider.notifier).logout();
            },
          ),
        ],
      ),
    );
  }
}
