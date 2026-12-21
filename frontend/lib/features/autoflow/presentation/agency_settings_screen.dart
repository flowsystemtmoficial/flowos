import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/autoflow_providers.dart';
import '../widgets/autoflow_scaffold.dart';
import 'settings/admins_tab.dart';
import 'settings/integrations_tab.dart';
import 'settings/profile_tab.dart';
import 'settings/security_tab.dart';

/// Configurações: funcionário vê só Perfil e Segurança.
class AgencySettingsScreen extends ConsumerWidget {
  const AgencySettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAdmin = ref.watch(isAutoflowAdminProvider);
    final tabs = <(String, Widget)>[
      ('Perfil', const ProfileTab()),
      if (isAdmin) ('Admin', const AdminsTab()),
      ('Segurança', const SecurityTab()),
      if (isAdmin) ('Integrações', const IntegrationsTab()),
    ];

    return DefaultTabController(
      key: ValueKey(tabs.length),
      length: tabs.length,
      child: AutoflowScaffold(
        title: 'Configurações',
        section: AutoflowSection.settings,
        bottom: TabBar(tabs: [for (final t in tabs) Tab(text: t.$1)]),
        body: TabBarView(children: [for (final t in tabs) t.$2]),
      ),
    );
  }
}
