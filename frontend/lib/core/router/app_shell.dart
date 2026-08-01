import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../config/app_config.dart';
import '../theme/flow_background.dart';
import 'flow_navigation_shell.dart';
import 'models/navigation_models.dart';

class AppShell extends ConsumerWidget {
  final StatefulNavigationShell navigationShell;

  const AppShell({Key? key, required this.navigationShell}) : super(key: key);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appConfig = ref.watch(appConfigProvider);
    final primaryColor = appConfig.primaryColor;
    final isBarber = appConfig.flavor == Flavor.barber;

    return FlowBackground(
      child: FlowNavigationShell(
        navigationShell: navigationShell,
        primaryColor: primaryColor,
        webLogo: Row(
        children: [
          Icon(
            isBarber ? Icons.content_cut : Icons.shield, 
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
          icon: Icons.calendar_month_outlined,
          activeIcon: Icons.calendar_month,
          label: 'Agenda',
        ),
        NavigationTab(
          icon: Icons.store_outlined,
          activeIcon: Icons.store,
          label: 'Gerenciar',
        ),
        NavigationTab(
          icon: Icons.event_note_outlined,
          activeIcon: Icons.event_note,
          label: 'Serviços',
        ),
        NavigationTab(
          icon: Icons.account_balance_wallet_outlined,
          activeIcon: Icons.account_balance_wallet,
          label: 'Financeiro',
        ),
      ],
      adminOptions: [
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
          title: 'Novo Barbeiro',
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
      ],
    ),
  );
  }
}
