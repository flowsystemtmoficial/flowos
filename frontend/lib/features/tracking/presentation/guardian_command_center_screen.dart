import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/auth/auth_service.dart';
import 'widgets/guardian_vehicle_carousel.dart';
import '../../../core/providers/settings_provider.dart';
import '../../../core/widgets/billing_gate.dart';
import '../../../core/widgets/touch_scale_effect.dart';
import '../../../core/widgets/status_pulse_led.dart';
import '../../../core/widgets/holographic_loader.dart';
import '../../../core/widgets/flow_command_center_header.dart';

final hasRedirectedToMapOnLoginProvider = StateProvider<bool>((ref) {
  ref.watch(authStateProvider);
  return false;
});

class GuardianCommandCenterScreen extends ConsumerStatefulWidget {
  const GuardianCommandCenterScreen({super.key});

  @override
  ConsumerState<GuardianCommandCenterScreen> createState() => _GuardianCommandCenterScreenState();
}

class _GuardianCommandCenterScreenState extends ConsumerState<GuardianCommandCenterScreen> {
  bool _isLoading = true;
  bool _imagesLoaded = false;

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 350), () {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_imagesLoaded) {
      _preloadAssets();
    }
  }

  Future<void> _preloadAssets() async {
    try {
      await Future.wait([
        precacheImage(const AssetImage('assets/capas/guardian/cover_map.jpg'), context),
        precacheImage(const AssetImage('assets/capas/guardian/cover_history.jpg'), context),
        precacheImage(const AssetImage('assets/capas/guardian/cover_billing.jpg'), context),
        precacheImage(const AssetImage('assets/capas/guardian/cover_commands.jpg'), context),
        precacheImage(const NetworkImage('https://images.unsplash.com/photo-1535713875002-d1d0cf377fde?auto=format&fit=crop&w=150&q=80'), context),
      ]);
    } catch (e) {
      // Ignora erro caso o usuário esteja sem internet para os avatares
    }
    
    if (mounted) {
      setState(() {
        _imagesLoaded = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final settingsAsync = ref.watch(settingsProvider);
    final hasRedirected = ref.watch(hasRedirectedToMapOnLoginProvider);

    if (settingsAsync.value?.openMapOnLogin == true && !hasRedirected) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref.read(hasRedirectedToMapOnLoginProvider.notifier).state = true;
          context.go('/map');
        }
      });
    }

    if (_isLoading || !_imagesLoaded) {
      return const Scaffold(
        backgroundColor: Colors.transparent,
        body: HolographicLoader(
          text: 'INICIALIZANDO SENTINELA GPS...',
          icon: Icons.settings_remote,
        ),
      );
    }

    final mediaQuery = MediaQuery.of(context);
    final screenWidth = mediaQuery.size.width;

    double padding = 20.0;
    if (screenWidth >= 900) {
      padding = 40.0;
    } else if (screenWidth >= 600) {
      padding = 30.0;
    }

    final bool isWeb = screenWidth >= 900;
    final int crossAxisCount = isWeb ? 2 : 1;
    final double cardHeight = isWeb ? 220.0 : 160.0;

    final double gridWidth = screenWidth - (padding * 2);
    final double totalSpacing = (crossAxisCount - 1) * 16.0;
    final double cellWidth = (gridWidth - totalSpacing) / crossAxisCount;
    final double childAspectRatio = cellWidth / cardHeight;

    final modules = [
      _ModuleItem(
        title: 'Mapa',
        subtitle: 'Rastreamento em tempo real',
        eyebrow: 'MONITORAMENTO',
        route: '/map',
        isPush: true,
        glowColor: const Color(0xFF00F0FF), // Cyan Neon
        coverPath: 'assets/capas/guardian/cover_map.jpg',
      ),
      _ModuleItem(
        title: 'Histórico',
        subtitle: 'Relatórios de rotas e posições',
        eyebrow: 'REGISTROS',
        route: '/history',
        isPush: true,
        glowColor: const Color(0xFFA855F7), // Roxo Neon
        coverPath: 'assets/capas/guardian/cover_history.jpg',
      ),
      _ModuleItem(
        title: 'Faturamento',
        subtitle: 'Controle de pagamentos e faturas',
        eyebrow: 'FINANCEIRO',
        route: '/billing',
        isPush: true,
        glowColor: const Color(0xFF10B981), // Verde Esmeralda
        coverPath: 'assets/capas/guardian/cover_billing.jpg',
      ),
      _ModuleItem(
        title: 'Comandos',
        subtitle: 'Envio de comandos e bloqueios',
        eyebrow: 'CONTROLE REMOTO',
        route: '/commands',
        isPush: true,
        glowColor: const Color(0xFFEF4444), // Vermelho Neon
        coverPath: 'assets/capas/guardian/cover_commands.jpg',
      ),
    ];

    return BillingGate(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              const SliverToBoxAdapter(
                child: FlowCommandCenterHeader(
                  title: 'Sentinela GPS',
                  glowColor: Color(0xFF00F0FF),
                ),
              ),
              
              // Banner Neon para testar o novo Command Center Experimental
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                  child: TouchScaleEffect(
                    onTap: () => context.push('/guardian-center-teste'),
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            const Color(0xFF00F0FF).withValues(alpha: 0.15),
                            const Color(0xFF00F0FF).withValues(alpha: 0.02),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: const Color(0xFF00F0FF).withValues(alpha: 0.35),
                          width: 1.2,
                        ),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
                      child: Row(
                        children: [
                          const Icon(Icons.biotech_outlined, color: Color(0xFF00F0FF), size: 28),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'NOVO COMMAND CENTER EXPERIMENTAL',
                                  style: TextStyle(
                                    color: Color(0xFF00F0FF),
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 1.2,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Toque para testar o novo visual com o mapa integrado logo de cara.',
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.7),
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Icon(Icons.arrow_forward_ios_rounded, color: Color(0xFF00F0FF), size: 16),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              
              // Seção de Telemetria Principal
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
                  child: const GuardianVehicleCarousel(),
                ),
              ),
              
              SliverPadding(
                padding: EdgeInsets.only(
                  left: padding,
                  right: padding,
                  top: 30.0,
                  bottom: 40.0,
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
                      return TouchScaleEffect(
                        onTap: () {
                          if (mod.isPush) {
                            context.push(mod.route);
                          } else {
                            context.go(mod.route);
                          }
                        },
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(24),
                          child: BackdropFilter(
                            filter: ImageFilter.blur(sigmaX: 12.0, sigmaY: 12.0),
                            child: Container(
                              decoration: BoxDecoration(
                                color: const Color(0xFF16161C).withValues(alpha: 0.82),
                                borderRadius: BorderRadius.circular(24),
                                border: Border.all(
                                  color: mod.glowColor.withValues(alpha: 0.28),
                                  width: 1.5,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: mod.glowColor.withValues(alpha: 0.06),
                                    blurRadius: 16,
                                    spreadRadius: 0.5,
                                  ),
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.3),
                                    blurRadius: 12,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: Stack(
                                children: [
                                  Positioned.fill(
                                    child: Align(
                                      alignment: Alignment.centerRight,
                                      child: FractionallySizedBox(
                                        widthFactor: 0.65,
                                        child: ShaderMask(
                                          shaderCallback: (rect) {
                                            return LinearGradient(
                                              begin: Alignment.centerRight,
                                              end: Alignment.centerLeft,
                                              colors: [
                                                Colors.black.withValues(alpha: 0.35),
                                                Colors.transparent,
                                              ],
                                            ).createShader(rect);
                                          },
                                          blendMode: BlendMode.dstIn,
                                          child: Image.asset(
                                            mod.coverPath,
                                            fit: BoxFit.cover,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  // LED Indicador Ativo
                                  Positioned(
                                    top: 16,
                                    right: 16,
                                    child: StatusPulseLed(
                                      color: mod.glowColor,
                                      size: 5,
                                    ),
                                  ),
                                  Positioned.fill(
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
                                                    color: Colors.white.withValues(alpha: 0.65),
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
                                                color: mod.glowColor.withValues(alpha: 0.2),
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
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                    childCount: modules.length,
                  ),
                ),
              ),
            ],
          ),
      ),  // Scaffold
    );  // BillingGate
  }
}

class _ModuleItem {
  final String title;
  final String subtitle;
  final String eyebrow;
  final String route;
  final bool isPush;
  final Color glowColor;
  final String coverPath;

  _ModuleItem({
    required this.title,
    required this.subtitle,
    required this.eyebrow,
    required this.route,
    this.isPush = false,
    required this.glowColor,
    required this.coverPath,
  });
}




