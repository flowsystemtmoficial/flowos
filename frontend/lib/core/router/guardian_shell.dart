import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../config/app_config.dart';
import '../theme/flow_background.dart';
import '../auth/auth_service.dart';
import 'flow_navigation_shell.dart';
import 'models/navigation_models.dart';

class GuardianShell extends ConsumerWidget {
  final StatefulNavigationShell navigationShell;

  const GuardianShell({Key? key, required this.navigationShell}) : super(key: key);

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
            Icon(Icons.shield, color: primaryColor, size: 28),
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
            icon: Icons.map_outlined,
            activeIcon: Icons.map,
            label: 'Mapa',
          ),
          NavigationTab(
            icon: Icons.history_outlined,
            activeIcon: Icons.history,
            label: 'Histórico',
          ),
          NavigationTab(
            icon: Icons.account_balance_wallet_outlined,
            activeIcon: Icons.account_balance_wallet,
            label: 'Faturamento',
          ),
          NavigationTab(
            icon: Icons.settings_remote_outlined,
            activeIcon: Icons.settings_remote,
            label: 'Comandos',
          ),
        ],
        adminOptions: [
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
            title: 'Sair da Conta',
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
