import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:flow_os/core/config/app_config.dart';
import 'package:flow_os/core/desktop/velopack_api.dart';
import 'package:flow_os/core/desktop/velopack_update_dialog.dart';
import 'package:flow_os/core/router/flow_navigation.dart';
import 'package:flow_os/core/screens/screen_access.dart';
import 'package:flow_os/core/auth/auth_service.dart';
import 'package:flow_os/core/widgets/flow_header.dart';
import 'package:flow_os/core/widgets/flow_module_grid_card.dart';
import 'package:flow_os/core/theme/flow_background.dart';
import 'package:flow_os/features/grillflow/core/config/client_config.dart' as grill_config;
import '../../dashboard/presentation/agenda_os_plans_provider.dart';
import '../../grillflow/core/grill_access.dart';
import '../../grillflow/presentation/grillflow_plans_provider.dart';


class _ModuleInfo {
  final String title;
  final String subtitle;
  final String eyebrow;
  final String coverPath;
  final String? route;
  final Color glowColor;
  final void Function(BuildContext)? onTap;

  _ModuleInfo({
    required this.title,
    required this.subtitle,
    required this.eyebrow,
    required this.coverPath,
    this.route,
    required this.glowColor,
    this.onTap,
  });
}

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appConfig = ref.watch(appConfigProvider);
    final userRole = ref.watch(currentUserProvider)?.role;
    final isTracker = appConfig.flavor == Flavor.tracker;
    final isGrill = appConfig.flavor == Flavor.grillflow;
    final screenWidth = MediaQuery.of(context).size.width;
    final isWeb = screenWidth >= 900;
    final activePlan = ref.watch(
      isGrill ? grillOsPlanProvider : agendaOsPlanProvider,
    );

    final List<_ModuleInfo> modules;
    if (appConfig.flavor == Flavor.flowos) {
      modules = [
        _ModuleInfo(
          title: 'Meu Perfil',
          subtitle: 'Gerencie seus dados e senha',
          eyebrow: 'CONTA',
          coverPath: 'assets/imagens/fga_clients_cover.jpg',
          route: '/settings/profile',
          glowColor: const Color(0xFFA855F7),
        ),
      ];
    } else if (isTracker) {
      modules = [
        _ModuleInfo(
          title: 'Meu Perfil',
          subtitle: 'Gerencie seus dados e senha',
          eyebrow: 'CONTA',
          coverPath: 'assets/capas/guardian/cover_profile.jpg',
          route: '/settings/profile',
          glowColor: const Color(0xFF00F0FF),
        ),
        _ModuleInfo(
          title: 'Planos',
          subtitle: 'Controle de pagamentos e faturas',
          eyebrow: 'FINANCEIRO',
          coverPath: 'assets/capas/guardian/cover_billing.jpg',
          route: '/billing',
          glowColor: const Color(0xFF10B981),
        ),
        _ModuleInfo(
          title: 'Preferências',
          subtitle: 'Notificações e ajustes de app',
          eyebrow: 'SISTEMA',
          coverPath: 'assets/capas/guardian/cover_preferences.jpg',
          route: '/settings/preferences',
          glowColor: const Color(0xFFF59E0B),
        ),
        _ModuleInfo(
          title: 'Suporte',
          subtitle: 'Fale com nossa equipe técnica',
          eyebrow: 'AJUDA',
          coverPath: 'assets/capas/guardian/cover_support.jpg',
          route: '/settings/support',
          glowColor: const Color(0xFFEC4899),
        ),
      ];
    } else if (isGrill) {
      final primary = appConfig.primaryColor;
      modules = [
        _ModuleInfo(
          title: 'Meu Perfil',
          subtitle: 'Gerencie seus dados e senha',
          eyebrow: 'CONTA',
          coverPath: 'assets/capas/grillflow/cover_perfil.jpg',
          route: '/settings/profile',
          glowColor: primary,
        ),
        _ModuleInfo(
          title: 'Planos',
          subtitle: 'Assinatura e faturas do app',
          eyebrow: 'ASSINATURA',
          coverPath: 'assets/capas/grillflow/cover_planos.jpg',
          route: '/grillflow/plans',
          glowColor: primary,
        ),
        _ModuleInfo(
          title: 'Retaguarda PDV',
          subtitle: 'Pagamentos, taxas, setores e clientes',
          eyebrow: 'OPERAÇÃO',
          coverPath: 'assets/capas/grillflow/cover_retaguarda.jpg',
          route: '/grillflow/retaguarda',
          glowColor: primary,
        ),
        _ModuleInfo(
          title: 'Preferências',
          subtitle: 'Notificações e ajustes de app',
          eyebrow: 'SISTEMA',
          coverPath: 'assets/capas/grillflow/cover_preferencias.jpg',
          route: '/settings/preferences',
          glowColor: primary,
        ),
        _ModuleInfo(
          title: 'Suporte',
          subtitle: 'Fale com nossa equipe técnica',
          eyebrow: 'AJUDA',
          coverPath: 'assets/capas/grillflow/cover_suporte.jpg',
          route: '/grillflow/suporte',
          glowColor: primary,
        ),
        if (velopackSupported)
          _ModuleInfo(
            title: 'Atualizações',
            subtitle: 'Verificar e instalar nova versão',
            eyebrow: 'WINDOWS',
            coverPath: 'assets/capas/grillflow/cover_preferencias.jpg',
            glowColor: primary,
            onTap: (ctx) async {
              final ok = await VelopackUpdateDialog.showIfAvailable(ctx);
              if (!ctx.mounted) return;
              if (!ok) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  const SnackBar(
                    content: Text('Você já está na versão mais recente.'),
                  ),
                );
              }
            },
          ),
      ];
    } else {
      modules = [
        _ModuleInfo(
          title: 'Meu Perfil',
          subtitle: 'Gerencie seus dados e senha',
          eyebrow: 'CONTA',
          coverPath: 'assets/capas/barberflow/cover_gerenciar.jpg',
          route: '/settings/profile',
          glowColor: const Color(0xFF00F0FF),
        ),
        _ModuleInfo(
          title: 'Horário de Func.',
          subtitle: 'Dias e horas de abertura',
          eyebrow: 'NEGÓCIO',
          coverPath: 'assets/capas/barberflow/cover_agendamentos.jpg',
          route: '/settings/business_hours',
          glowColor: const Color(0xFF10B981),
        ),
        if (appConfig.flavor == Flavor.barber && activePlan != AgendaOsPlan.appointmentsOnly) ...[
          _ModuleInfo(
            title: 'Comissões',
            subtitle: 'Porcentagens da equipe',
            eyebrow: 'FINANCEIRO',
            coverPath: 'assets/capas/barberflow/cover_financeiro.jpg',
            route: '/settings/commissions',
            glowColor: const Color(0xFF8B5CF6),
          ),
        ],
        _ModuleInfo(
          title: 'Preferências',
          subtitle: 'Notificações e ajustes de app',
          eyebrow: 'SISTEMA',
          coverPath: 'assets/capas/barberflow/cover_configuracoes.jpg',
          route: '/settings/preferences',
          glowColor: const Color(0xFFF59E0B),
        ),
        _ModuleInfo(
          title: 'Suporte',
          subtitle: 'Fale com nossa equipe técnica',
          eyebrow: 'AJUDA',
          coverPath: 'assets/capas/barberflow/cover_portal.jpg',
          route: '/settings/support',
          glowColor: const Color(0xFFEC4899),
        ),
      ];
    }

    final double padding = isWeb ? 40.0 : 20.0;
    final int crossAxisCount = isWeb ? 3 : 1;
    final double childAspectRatio = flowModuleGridAspectRatio(
      screenWidth,
      padding: padding,
      crossAxisCount: crossAxisCount,
    );
    final orgSecondary = isGrill && grill_config.ClientConfig.isCustomClient
        ? grill_config.ClientConfig.secondaryColor
        : const Color(0xFFFFB300);

    final allowed = ref.watch(screenGateProvider);
    final visibleModules = (isGrill && userRole == 'grill_garcom'
            ? modules.where((m) => m.route == '/settings/profile')
            : modules)
        .where((m) => m.route == null || allowed(m.route!))
        .toList();

    return FlowBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: FlowHeader(
          title: "Configurações",
          icon: Icons.settings,
          automaticallyImplyLeading: true,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
            onPressed: () => flowPopOrHome(
              context,
              homeRoute: isGrill
                  ? grillHomeRouteForRole(userRole)
                  : appConfig.initialRoute,
            ),
          ),
        ),
        body: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [


            // Grade de Módulos (Links)
            SliverPadding(
              padding: EdgeInsets.only(
                left: padding,
                right: padding,
                top: 24.0,
                bottom: 24.0,
              ),
              sliver: SliverGrid(
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: crossAxisCount,
                  crossAxisSpacing: 16.0,
                  mainAxisSpacing: 16.0,
                  childAspectRatio: childAspectRatio,
                ),
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final mod = visibleModules[index];
                    final useOrgBranding = isGrill;
                    return FlowModuleGridCard(
                      title: mod.title,
                      subtitle: mod.subtitle,
                      eyebrow: mod.eyebrow,
                      coverPath: mod.coverPath,
                      accentColor: mod.glowColor,
                      secondaryColor: orgSecondary,
                      useOrgBranding: useOrgBranding,
                      coverWidthFactor: useOrgBranding ? 0.72 : 0.65,
                      onTap: () {
                        if (mod.onTap != null) {
                          mod.onTap!(context);
                        } else if (mod.route != null) {
                          context.push(mod.route!);
                        }
                      },
                    );
                  },
                  childCount: visibleModules.length,
                ),
              ),
            ),


          ],
        ),
      ),
    );
  }
}
