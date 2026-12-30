import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:flow_os/core/screens/screen_access.dart';
import '../../../core/config/app_config.dart';
import '../../../core/auth/auth_service.dart';
import '../../../core/theme/flow_background.dart';
import '../../../core/widgets/flow_command_center_header.dart';
import 'package:flow_os/features/grillflow/core/config/client_config.dart' as grill_config;
import '../core/grill_access.dart';
import 'grillflow_plans_provider.dart';
import 'grill_theme.dart';
import 'widgets/grill_promo_carousel.dart';

class _ModuleItem {
  final String title;
  final String subtitle;
  final String eyebrow;
  final String route;
  final Color glowColor;
  final String coverPath;

  const _ModuleItem({
    required this.title,
    required this.subtitle,
    required this.eyebrow,
    required this.route,
    required this.glowColor,
    required this.coverPath,
  });
}

class GrillCommandCenterScreen extends ConsumerStatefulWidget {
  const GrillCommandCenterScreen({super.key});

  @override
  ConsumerState<GrillCommandCenterScreen> createState() => _GrillCommandCenterScreenState();
}

class _GrillCommandCenterScreenState extends ConsumerState<GrillCommandCenterScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _precacheCovers());
  }

  Future<void> _precacheCovers() async {
    if (!mounted) return;
    const covers = [
      'assets/capas/grillflow/mesas.png',
      'assets/capas/grillflow/comandas.jpg',
      'assets/capas/grillflow/cardapio.png',
      'assets/capas/grillflow/equipe.png',
      'assets/capas/grillflow/caixa_equipe.jpg',
    ];
    for (final path in covers) {
      try {
        await precacheImage(AssetImage(path), context);
      } catch (_) {}
    }
  }

  String _appTitle(AppConfig config) {
    if (grill_config.ClientConfig.isCustomClient &&
        grill_config.ClientConfig.appName.isNotEmpty) {
      return grill_config.ClientConfig.appName;
    }
    return config.flavor == Flavor.grillflow ? 'GrillFlow' : config.appName;
  }

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(appConfigProvider);
    final userRole = ref.watch(currentUserProvider)?.role;
    final primary = config.primaryColor;
    final planExpired = ref.watch(grillOsPlanExpiredProvider);
    final screenWidth = MediaQuery.of(context).size.width;
    final isWeb = screenWidth >= 900;
    final padding = isWeb ? 40.0 : 20.0;
    final crossAxisCount = isWeb ? 3 : 1;
    const cardHeight = 140.0;
    final gridWidth = screenWidth - (padding * 2);
    final totalSpacing = (crossAxisCount - 1) * 16.0;
    final cellWidth = (gridWidth - totalSpacing) / crossAxisCount;
    final childAspectRatio = cellWidth / cardHeight;

    if (planExpired) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.warning_amber_rounded, size: 64, color: primary),
                const SizedBox(height: 16),
                const Text(
                  'Assinatura Expirada',
                  style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Renove seu plano para continuar usando o GrillFlow.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white70),
                ),
                const SizedBox(height: 24),
                ElevatedButton(
                  onPressed: () => context.push('/grillflow/plans'),
                  style: ElevatedButton.styleFrom(backgroundColor: primary),
                  child: Text('Renovar Plano', style: TextStyle(color: primary.computeLuminance() > 0.5 ? Colors.black : Colors.white)),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final orgSecondary = grill_config.ClientConfig.isCustomClient
        ? grill_config.ClientConfig.secondaryColor
        : const Color(0xFFFFB300);

    final allowed = ref.watch(screenGateProvider);
    final modules = [
      _ModuleItem(
        title: allowed('/grillflow/balcao') ? 'Caixa & Balcão' : 'Caixa',
        subtitle: 'Turno, sangria e fechamento',
        eyebrow: 'PDV',
        route: '/grillflow/caixa',
        glowColor: primary,
        coverPath: 'assets/capas/grillflow/caixa_equipe.jpg',
      ),
      _ModuleItem(
        title: 'Comanda Rápida',
        subtitle: 'Venda avulsa no balcão',
        eyebrow: 'BALCÃO',
        route: '/grillflow/balcao',
        glowColor: primary,
        coverPath: 'assets/capas/grillflow/caixa_equipe.jpg',
      ),
      _ModuleItem(
        title: 'Mesas',
        subtitle: 'PDV, mapa do salão e comandas',
        eyebrow: 'OPERAÇÃO',
        route: '/grillflow/mesas',
        glowColor: primary,
        coverPath: 'assets/capas/grillflow/mesas.png',
      ),
      _ModuleItem(
        title: 'Equipe',
        subtitle: 'Funcionários do restaurante',
        eyebrow: 'PESSOAS',
        route: '/grillflow/equipe',
        glowColor: primary,
        coverPath: 'assets/capas/grillflow/equipe.png',
      ),
      _ModuleItem(
        title: 'Delivery',
        subtitle: 'Pedidos para entrega',
        eyebrow: 'DELIVERY',
        route: '/grillflow/delivery',
        glowColor: primary,
        coverPath: 'assets/capas/grillflow/cover_delivery.jpg',
      ),
      _ModuleItem(
        title: 'Cardápio',
        subtitle: 'Itens e categorias',
        eyebrow: 'MENU',
        route: '/grillflow/cardapio',
        glowColor: primary,
        coverPath: 'assets/capas/grillflow/cover_cardapio.jpg',
      ),
      _ModuleItem(
        title: 'Financeiro',
        subtitle: 'Receitas, KPIs e relatórios',
        eyebrow: 'MÉTRICAS',
        route: '/grillflow/financeiro',
        glowColor: primary,
        coverPath: 'assets/capas/grillflow/cover_financeiro.jpg',
      ),
    ];

    final filteredModules =
        modules.where((m) => canAccessGrillModule(userRole, m.route) && allowed(m.route)).toList();

    return Scaffold(
      backgroundColor: kGrillPageBackground,
      body: FlowBackground(
      child: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: FlowCommandCenterHeader(
              title: _appTitle(config),
              glowColor: primary,
            ),
          ),
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.only(top: 8, bottom: 8),
                child: GrillPromoCarousel(),
              ),
            ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(padding, 20, padding, 40),
            sliver: SliverGrid(
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: crossAxisCount,
                crossAxisSpacing: 16,
                mainAxisSpacing: 16,
                childAspectRatio: childAspectRatio,
              ),
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  final mod = filteredModules[index];

                  return ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                      child: Opacity(
                        opacity: 1,
                        child: Material(
                          color: const Color(0xFF16161C).withValues(alpha: 0.85),
                          child: InkWell(
                            onTap: () => context.go(mod.route),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                Positioned.fill(
                                  child: Align(
                                    alignment: Alignment.centerRight,
                                    child: FractionallySizedBox(
                                      widthFactor: _usesOrgBranding(mod.route) ? 0.72 : 0.65,
                                      heightFactor: 1,
                                      child: ShaderMask(
                                        shaderCallback: (rect) => LinearGradient(
                                          begin: Alignment.centerRight,
                                          end: Alignment.centerLeft,
                                          colors: [
                                            Colors.black.withValues(alpha: 0.55),
                                            Colors.transparent,
                                          ],
                                        ).createShader(rect),
                                        blendMode: BlendMode.dstIn,
                                        child: Image.asset(
                                          mod.coverPath,
                                          fit: BoxFit.cover,
                                          width: double.infinity,
                                          height: double.infinity,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.all(20),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      _buildModuleEyebrow(
                                        mod: mod,
                                        isLocked: false,
                                        primary: primary,
                                        secondary: orgSecondary,
                                      ),
                                      const Spacer(),
                                      Text(
                                        mod.title,
                                        style: GoogleFonts.inter(
                                          color: Colors.white,
                                          fontSize: 20,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        mod.subtitle,
                                        style: GoogleFonts.inter(
                                          color: Colors.white60,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
                childCount: filteredModules.length,
              ),
            ),
          ),
        ],
      ),
      ),
    );
  }

  bool _usesOrgBranding(String route) =>
      route == '/grillflow/caixa' ||
      route == '/grillflow/balcao' ||
      route == '/grillflow/mesas' ||
      route == '/grillflow/equipe' ||
      route == '/grillflow/cardapio' ||
      route == '/grillflow/delivery' ||
      route == '/grillflow/financeiro';

  Widget _buildModuleEyebrow({
    required _ModuleItem mod,
    required bool isLocked,
    required Color primary,
    required Color secondary,
  }) {
    final label = isLocked ? '${mod.eyebrow} 🔒' : mod.eyebrow;
    final style = GoogleFonts.inter(
      fontSize: 9,
      fontWeight: FontWeight.w800,
      letterSpacing: 1.4,
      color: Colors.white,
    );

    if (isLocked) {
      return Text(label, style: style.copyWith(color: Colors.white38));
    }

    if (_usesOrgBranding(mod.route)) {
      return ShaderMask(
        shaderCallback: (bounds) => LinearGradient(
          colors: [primary, secondary],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ).createShader(bounds),
        blendMode: BlendMode.srcIn,
        child: Text(label, style: style),
      );
    }

    return Text(label, style: style.copyWith(color: mod.glowColor));
  }
}
