import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'flow_navigation_shell.dart';
import 'models/navigation_models.dart';
import '../config/app_config.dart';

import '../../../core/theme/flow_background.dart';

class GrillflowShell extends ConsumerWidget {
  final StatefulNavigationShell navigationShell;

  const GrillflowShell({
    super.key,
    required this.navigationShell,
  });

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
          Icon(
            Icons.local_fire_department, 
            color: primaryColor, 
            size: 28
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              appConfig.appName.toUpperCase(),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: 
                FontWeight.w900,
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
          icon: Icons.bar_chart_outlined,
          activeIcon: Icons.bar_chart_rounded,
          label: 'Início',
        ),
        NavigationTab(
          icon: Icons.dashboard_outlined,
          activeIcon: Icons.dashboard_rounded,
          label: 'Gerenciar',
        ),
        NavigationTab(
          icon: Icons.account_balance_wallet_outlined,
          activeIcon: Icons.account_balance_wallet_rounded,
          label: 'Financeiro',
        ),
        NavigationTab(
          icon: Icons.settings_outlined,
          activeIcon: Icons.settings_rounded,
          label: 'Ajustes',
        ),
      ],
      adminOptions: [
        AdminMenuOption(
          icon: Icons.restaurant_menu,
          title: 'Novo Item no Cardápio',
          color: primaryColor,
          onTap: () {
            Navigator.pop(context);
            context.push('/grillflow/novo-item');
          },
        ),
        AdminMenuOption(
          icon: Icons.add_shopping_cart,
          title: 'Novo Pedido',
          color: primaryColor,
          onTap: () {
            Navigator.pop(context);
            // TODO: Rota de novo pedido
          },
        ),
        AdminMenuOption(
          icon: Icons.table_restaurant,
          title: 'Abrir Mesa',
          color: primaryColor,
          onTap: () {
            Navigator.pop(context);
            // TODO: Rota de abrir mesa
          },
        ),
        AdminMenuOption(
          icon: Icons.person_add,
          title: 'Novo Funcionário',
          color: primaryColor,
          onTap: () {
            Navigator.pop(context);
            context.push('/grillflow/equipe/novo');
          },
        ),
      ],
    ),
  );
  }
}
