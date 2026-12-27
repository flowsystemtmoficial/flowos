import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'flow_navigation_shell.dart';
import 'models/navigation_models.dart';
import '../config/app_config.dart';
import 'package:flow_os/core/auth/auth_provider.dart';
import 'package:flow_os/core/network/convex_client.dart';
import 'package:flow_os/features/grillflow/data/grill_app_heartbeat.dart';
import '../widgets/flow_logo.dart';

import '../../../core/theme/flow_background.dart';
import '../../features/grillflow/presentation/widgets/add_transaction_modal.dart';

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

    final userContext = ref.watch(userContextProvider).valueOrNull;
    final orgSlug = (userContext?['organization'] as Map?)?['slug'] as String?;
    if (orgSlug != null) {
      GrillAppHeartbeat.send(ref.read(convexClientProvider), orgSlug: orgSlug);
    }

    return FlowBackground(
      child: FlowNavigationShell(
        navigationShell: navigationShell,
        primaryColor: primaryColor,
        railBackgroundColor: Colors.black.withValues(alpha: 0.35),
        webLogo: const FlowLogo(size: 64),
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
        AdminMenuOption(
          icon: Icons.add_circle_outline,
          title: 'Nova Receita',
          color: const Color(0xFF00E676),
          onTap: () {
            Navigator.pop(context);
            showAddTransactionModal(context, ref, true);
          },
        ),
        AdminMenuOption(
          icon: Icons.remove_circle_outline,
          title: 'Nova Despesa',
          color: Colors.redAccent,
          onTap: () {
            Navigator.pop(context);
            showAddTransactionModal(context, ref, false);
          },
        ),
      ],
    ),
  );
  }
}
