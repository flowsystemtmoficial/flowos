import 'dart:io';
import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/auth/auth_service.dart';
import '../../../../core/providers/settings_provider.dart';
import '../../../../core/widgets/flow_header.dart';
import '../../../../core/widgets/admin_avatar_button.dart';
import '../../../../core/theme/flow_background.dart';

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
    final isTracker = appConfig.flavor == Flavor.tracker;
    final isWeb = MediaQuery.of(context).size.width >= 800;
    


    final List<_ModuleInfo> modules = isTracker
        ? [
            _ModuleInfo(
              title: 'Meu Perfil',
              subtitle: 'Gerencie seus dados e senha',
              eyebrow: 'CONTA',
              coverPath: 'assets/capas/guardian/cover_profile.jpg',
              route: '/settings/profile',
              glowColor: const Color(0xFF00F0FF),
            ),
            _ModuleInfo(
              title: 'Meus Veículos',
              subtitle: 'Monitore o status da frota',
              eyebrow: 'MONITORAMENTO',
              coverPath: 'assets/capas/guardian/cover_vehicles.jpg',
              route: '/vehicles',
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
              glowColor: const Color(0xFFEC4899),
              onTap: (ctx) {
                ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content: Text('Abrir chat de suporte')));
              },
            ),
          ]
        : [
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
            if (appConfig.flavor == Flavor.barber) ...[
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
              glowColor: const Color(0xFFEC4899),
              onTap: (ctx) {
                ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content: Text('Abrir chat de suporte')));
              },
            ),
          ];

    final double padding = isWeb ? 40.0 : 20.0;
    final int crossAxisCount = isWeb ? 2 : 1;
    final double childAspectRatio = isWeb ? 2.5 : 2.2;
    final primaryColor = appConfig.primaryColor;

    return FlowBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: FlowHeader(
          title: "Configurações",
          icon: Icons.settings,
          automaticallyImplyLeading: true,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
            onPressed: () => context.pop(),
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
                    final mod = modules[index];
                    return ClipRRect(
                      borderRadius: BorderRadius.circular(24),
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 12.0, sigmaY: 12.0),
                        child: Container(
                          decoration: BoxDecoration(
                            color: const Color(0xFF16161C).withValues(alpha: 0.85),
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.06),
                              width: 1.0,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.2),
                                blurRadius: 15,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: Stack(
                            children: [
                              // Imagem de capa
                              Positioned.fill(
                                child: Align(
                                  alignment: Alignment.centerRight,
                                  child: FractionallySizedBox(
                                    widthFactor: 0.7,
                                    child: ShaderMask(
                                      shaderCallback: (rect) {
                                        return LinearGradient(
                                          begin: Alignment.centerRight,
                                          end: Alignment.centerLeft,
                                          colors: [
                                            Colors.black.withValues(alpha: 0.55),
                                            Colors.transparent,
                                          ],
                                        ).createShader(rect);
                                      },
                                      blendMode: BlendMode.dstIn,
                                      child: Image.asset(
                                        mod.coverPath,
                                        fit: BoxFit.cover,
                                        errorBuilder: (context, error, stackTrace) => Container(color: Colors.transparent),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              // Clique
                              Positioned.fill(
                                child: Material(
                                  color: Colors.transparent,
                                  child: InkWell(
                                    onTap: () {
                                      if (mod.onTap != null) {
                                        mod.onTap!(context);
                                      } else if (mod.route != null) {
                                        context.push(mod.route!);
                                      }
                                    },
                                    borderRadius: BorderRadius.circular(24),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(horizontal: 22.0, vertical: 20.0),
                                      child: Row(
                                        children: [
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              mainAxisAlignment: MainAxisAlignment.center,
                                              children: [
                                                Text(
                                                  mod.eyebrow,
                                                  style: GoogleFonts.inter(
                                                    color: mod.glowColor,
                                                    fontSize: 9.5,
                                                    fontWeight: FontWeight.w800,
                                                    letterSpacing: 1.5,
                                                  ),
                                                ),
                                                const SizedBox(height: 8),
                                                Text(
                                                  mod.title,
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: GoogleFonts.inter(
                                                    color: Colors.white,
                                                    fontSize: isWeb ? 22 : 20,
                                                    fontWeight: FontWeight.bold,
                                                    letterSpacing: -0.2,
                                                  ),
                                                ),
                                                const SizedBox(height: 6),
                                                Text(
                                                  mod.subtitle,
                                                  maxLines: 2,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: GoogleFonts.inter(
                                                    color: Colors.white.withValues(alpha: 0.6),
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w400,
                                                    height: 1.3,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(width: 16),
                                          Container(
                                            padding: const EdgeInsets.all(8),
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: mod.glowColor.withValues(alpha: 0.1),
                                              border: Border.all(
                                                color: mod.glowColor.withValues(alpha: 0.15),
                                                width: 1,
                                              ),
                                            ),
                                            child: Icon(
                                              Icons.chevron_right_rounded,
                                              color: mod.glowColor,
                                              size: 20,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                  childCount: modules.length,
                ),
              ),
            ),

            // Botão de Sair (Logout)
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.only(
                  left: padding,
                  right: padding,
                  bottom: 40.0,
                ),
                child: ElevatedButton(
                  onPressed: () {
                    ref.read(authStateProvider.notifier).logout();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.redAccent.withValues(alpha: 0.1),
                    foregroundColor: Colors.redAccent,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: const BorderSide(color: Colors.redAccent),
                    ),
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.logout),
                      SizedBox(width: 8),
                      Text(
                        "Sair da Conta",
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
