import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../auth/auth_service.dart';
import '../auth/business_localization.dart';
import '../config/app_config.dart';
import '../theme/flow_background.dart';
import '../widgets/flow_logo.dart';
import 'flow_navigation_shell.dart';
import 'models/navigation_models.dart';

class AppShell extends ConsumerWidget {
  final StatefulNavigationShell navigationShell;

  const AppShell({super.key, required this.navigationShell});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appConfig = ref.watch(appConfigProvider);
    final primaryColor = appConfig.primaryColor;
    final loc = ref.watch(businessLocalizationProvider);
    
    final currentUser = ref.watch(currentUserProvider);
    final isBarber = currentUser?.role == 'barber';

    final tabs = isBarber ? const [
      NavigationTab(
        icon: Icons.grid_view_outlined,
        activeIcon: Icons.grid_view_rounded,
        label: 'Central',
      ),
      NavigationTab(
        icon: Icons.event_note_outlined,
        activeIcon: Icons.event_note,
        label: 'Agendamentos',
      ),
      NavigationTab(
        icon: Icons.account_balance_wallet_outlined,
        activeIcon: Icons.account_balance_wallet,
        label: 'Financeiro',
      ),
      NavigationTab(
        icon: Icons.settings_outlined,
        activeIcon: Icons.settings,
        label: 'Perfil',
      ),
    ] : const [
      NavigationTab(
        icon: Icons.grid_view_outlined,
        activeIcon: Icons.grid_view_rounded,
        label: 'Central',
      ),
      NavigationTab(
        icon: Icons.store_outlined,
        activeIcon: Icons.store,
        label: 'Gerenciar',
      ),
      NavigationTab(
        icon: Icons.event_note_outlined,
        activeIcon: Icons.event_note,
        label: 'Agendamentos',
      ),
      NavigationTab(
        icon: Icons.account_balance_wallet_outlined,
        activeIcon: Icons.account_balance_wallet,
        label: 'Financeiro',
      ),
      NavigationTab(
        icon: Icons.settings_outlined,
        activeIcon: Icons.settings,
        label: 'Configuração',
      ),
    ];

    final adminOptions = isBarber ? [
      AdminMenuOption(
        icon: Icons.calendar_today,
        title: 'Novo Agendamento',
        color: primaryColor,
        onTap: () {
          Navigator.pop(context);
          context.push('/dashboard/new');
        },
      ),
      AdminMenuOption(
        icon: Icons.history,
        title: 'Corte Realizado',
        color: primaryColor,
        onTap: () {
          Navigator.pop(context);
          context.push('/dashboard/new?retroactive=true');
        },
      ),
      AdminMenuOption(
        icon: Icons.share,
        title: 'Compartilhar Link',
        color: Colors.blueAccent,
        onTap: () {
          Navigator.pop(context);
          Share.share('Agende seu horário conosco agora mesmo! Acesse: https://barberflow.com.br');
        },
      ),
    ] : [
      AdminMenuOption(
        icon: Icons.calendar_today,
        title: 'Novo Agendamento',
        color: primaryColor,
        onTap: () {
          Navigator.pop(context);
          context.push('/dashboard/new');
        },
      ),
      AdminMenuOption(
        icon: Icons.history,
        title: loc.haircutCompleted,
        color: primaryColor,
        onTap: () {
          Navigator.pop(context);
          context.push('/dashboard/new?retroactive=true');
        },
      ),
      AdminMenuOption(
        icon: Icons.person_add,
        title: 'Novo Cliente',
        color: primaryColor,
        onTap: () {
          Navigator.pop(context);
          context.push('/members/new?role=cliente');
        },
      ),
      AdminMenuOption(
        icon: Icons.badge,
        title: loc.newBarberText,
        color: primaryColor,
        onTap: () {
          Navigator.pop(context);
          context.push('/barbers/new');
        },
      ),
      AdminMenuOption(
        icon: Icons.admin_panel_settings,
        title: 'Novo Admin',
        color: primaryColor,
        onTap: () {
          Navigator.pop(context);
          context.push('/admins/new');
        },
      ),
      AdminMenuOption(
        icon: Icons.content_cut,
        title: 'Novo Serviço',
        color: primaryColor,
        onTap: () {
          Navigator.pop(context);
          context.push('/members/services/new');
        },
      ),
      AdminMenuOption(
        icon: Icons.share,
        title: 'Compartilhar Link',
        color: Colors.blueAccent,
        onTap: () {
          Navigator.pop(context);
          Share.share('Agende seu horário conosco agora mesmo! Acesse: https://barberflow.com.br');
        },
      ),
      AdminMenuOption(
        icon: Icons.money_off,
        title: 'Nova Despesa',
        color: Colors.redAccent,
        onTap: () {
          Navigator.pop(context);
          context.push('/finance/expense/new');
        },
      ),
    ];

    return FlowBackground(
      child: FlowNavigationShell(
        navigationShell: navigationShell,
        primaryColor: primaryColor,
        railBackgroundColor: Colors.black.withValues(alpha: 0.35),
        webLogo: const FlowLogo(size: 64),
        branchMapping: isBarber ? [0, 2, 3, 4] : null,
        tabs: tabs,
        adminOptions: adminOptions,
      ),
    );
  }
}
