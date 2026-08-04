import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../config/app_config.dart';
import '../theme/flow_background.dart';
import '../auth/auth_service.dart';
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
        webLogo: Row(
          children: [
            Icon(Icons.admin_panel_settings, color: primaryColor, size: 28),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                appConfig.appName.toUpperCase(),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.5,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        tabs: const [
          NavigationTab(
            icon: Icons.dashboard_outlined,
            activeIcon: Icons.dashboard,
            label: 'Dashboard',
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
