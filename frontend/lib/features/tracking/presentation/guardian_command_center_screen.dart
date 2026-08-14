import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/auth/auth_service.dart';
import '../../../core/widgets/admin_avatar_button.dart' show profileDataProvider;
import 'dart:io';
import 'package:flutter/foundation.dart';
import '../../../core/utils/url_helper.dart';
import '../../../core/widgets/billing_gate.dart';
import 'widgets/guardian_vehicle_carousel.dart';
import '../../../core/providers/settings_provider.dart';
import '../../../core/notifications/notifications_provider.dart';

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
    final notifications = ref.watch(notificationsProvider);
    final hasUnread = notifications.any((n) => n.status == 'unread');

    // Saudação inteligente dinâmica por horário
    final hour = DateTime.now().hour;
    String greeting = 'Olá';
    if (hour >= 5 && hour < 12) {
      greeting = 'Bom dia';
    } else if (hour >= 12 && hour < 18) {
      greeting = 'Boa tarde';
    } else {
      greeting = 'Boa noite';
    }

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
        body: HolographicLoader(),
      );
    }

    final mediaQuery = MediaQuery.of(context);
    final screenWidth = mediaQuery.size.width;

    final currentUser = ref.watch(currentUserProvider);
    final emailName = currentUser?.email.split('@').first ?? 'Abir';
    final fallbackUserName = emailName.isNotEmpty 
        ? emailName[0].toUpperCase() + emailName.substring(1) 
        : 'Abir';
        
    final profileDataAsync = ref.watch(profileDataProvider);
    final profileData = profileDataAsync.value ?? {};
    final userName = profileData['name'] ?? fallbackUserName;
    final firstName = userName.split(' ').first;
    final imagePath = profileData['imagePath'];
    final bool isUrl = imagePath != null && (imagePath.startsWith('http://') || imagePath.startsWith('https://'));
    final bool hasLocalFile = imagePath != null && !isUrl && !kIsWeb && File(imagePath).existsSync();
    final bool hasImage = imagePath != null && (isUrl || hasLocalFile || (kIsWeb && !isUrl));
    const fallbackAvatar = 'https://images.unsplash.com/photo-1535713875002-d1d0cf377fde?auto=format&fit=crop&w=150&q=80';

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
              SliverToBoxAdapter(
                child: Container(
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0xFF16161C),
                        Color(0xFF111116),
                      ],
                    ),
                    borderRadius: const BorderRadius.only(
                      bottomLeft: Radius.circular(32),
                      bottomRight: Radius.circular(32),
                    ),
                    border: Border(
                      bottom: BorderSide(
                        color: const Color(0xFF00F0FF).withValues(alpha: 0.35),
                        width: 1.5,
                      ),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF00F0FF).withValues(alpha: 0.08),
                        blurRadius: 20,
                        offset: const Offset(0, 8),
                      ),
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.45),
                        blurRadius: 18,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  padding: EdgeInsets.only(
                    left: padding,
                    right: padding,
                    top: 24.0 + MediaQuery.of(context).padding.top,
                    bottom: 30.0,
                  ),
                  child: Row(
                    children: [
                      // Avatar com HUD estilo Radar e ponto online ativo
                      Stack(
                        alignment: Alignment.center,
                        children: [
                          Container(
                            width: 58,
                            height: 58,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: const Color(0xFF00F0FF).withValues(alpha: 0.25),
                                width: 1.0,
                              ),
                            ),
                          ),
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: const Color(0xFF00F0FF).withValues(alpha: 0.5), width: 1.5),
                              image: hasImage
                                  ? DecorationImage(
                                      image: isUrl || kIsWeb
                                          ? NetworkImage(normalizeUrl(imagePath)) as ImageProvider
                                          : FileImage(File(imagePath)),
                                      fit: BoxFit.cover,
                                    )
                                  : DecorationImage(
                                      image: NetworkImage(normalizeUrl(fallbackAvatar)) as ImageProvider,
                                      fit: BoxFit.cover,
                                    ),
                            ),
                          ),
                          Positioned(
                            bottom: 1,
                            right: 1,
                            child: Container(
                              width: 12,
                              height: 12,
                              decoration: BoxDecoration(
                                color: const Color(0xFF10B981),
                                shape: BoxShape.circle,
                                border: Border.all(color: const Color(0xFF16161C), width: 2),
                                boxShadow: [
                                  BoxShadow(
                                    color: const Color(0xFF10B981).withValues(alpha: 0.6),
                                    blurRadius: 6,
                                    spreadRadius: 1,
                                  )
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '$greeting, $firstName',
                              style: GoogleFonts.inter(
                                fontSize: 13,
                                color: Colors.white.withValues(alpha: 0.6),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              'Sentinela GPS',
                              style: GoogleFonts.inter(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                                letterSpacing: -0.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      // Command Bar Pod - Unificação em vidro fosco futurista com BackdropFilter
                      ClipRRect(
                        borderRadius: BorderRadius.circular(20),
                        child: BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                          child: Container(
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.03),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: const Color(0xFF00F0FF).withValues(alpha: 0.18),
                                width: 1.0,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFF00F0FF).withValues(alpha: 0.02),
                                  blurRadius: 8,
                                  spreadRadius: 0.5,
                                ),
                              ],
                            ),
                            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                TouchScaleEffect(
                                  onTap: () => context.push('/notifications'),
                                  child: Stack(
                                    clipBehavior: Clip.none,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(8),
                                        decoration: const BoxDecoration(shape: BoxShape.circle),
                                        child: const Icon(
                                          Icons.notifications_none_rounded,
                                          color: Colors.white,
                                          size: 20,
                                        ),
                                      ),
                                      if (hasUnread)
                                        const Positioned(
                                          right: 6,
                                          top: 6,
                                          child: StatusPulseLed(color: Colors.redAccent, size: 6),
                                        ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 2),
                                TouchScaleEffect(
                                  onTap: () => context.push('/admin/settings'),
                                  child: Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: const BoxDecoration(shape: BoxShape.circle),
                                    child: const Icon(
                                      Icons.settings_outlined,
                                      color: Colors.white,
                                      size: 20,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 2),
                                TouchScaleEffect(
                                  onTap: () => ref.read(authStateProvider.notifier).logout(),
                                  child: Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: Colors.redAccent.withValues(alpha: 0.1),
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      Icons.logout_rounded,
                                      color: Colors.redAccent,
                                      size: 20,
                                    ),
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

// ─────────────────────────────────────────────────────────────────────────────
// Efeito de Escala Elástica ao Tocar (Micro-animação)
// ─────────────────────────────────────────────────────────────────────────────
class TouchScaleEffect extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  const TouchScaleEffect({super.key, required this.child, this.onTap});

  @override
  State<TouchScaleEffect> createState() => _TouchScaleEffectState();
}

class _TouchScaleEffectState extends State<TouchScaleEffect> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 80),
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.96).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool isEnabled = widget.onTap != null;
    return GestureDetector(
      onTapDown: isEnabled ? (_) => _controller.forward() : null,
      onTapUp: isEnabled ? (_) => _controller.reverse() : null,
      onTapCancel: isEnabled ? () => _controller.reverse() : null,
      onTap: widget.onTap,
      child: ScaleTransition(
        scale: _scaleAnimation,
        child: widget.child,
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// LED de Sinal Pulsante (Animação de Respiração Neon)
// ─────────────────────────────────────────────────────────────────────────────
class StatusPulseLed extends StatefulWidget {
  final Color color;
  final double size;
  const StatusPulseLed({super.key, this.color = const Color(0xFF00F0FF), this.size = 6});

  @override
  State<StatusPulseLed> createState() => _StatusPulseLedState();
}

class _StatusPulseLedState extends State<StatusPulseLed> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);
    _animation = Tween<double>(begin: 0.35, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        return Container(
          width: widget.size,
          height: widget.size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: widget.color.withValues(alpha: _animation.value),
            boxShadow: [
              BoxShadow(
                color: widget.color.withValues(alpha: 0.55 * _animation.value),
                blurRadius: 6 * _animation.value,
                spreadRadius: 1.0 * _animation.value,
              ),
            ],
          ),
        );
      },
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Loader Temático Cibernético / Holográfico
// ─────────────────────────────────────────────────────────────────────────────
class HolographicLoader extends StatefulWidget {
  const HolographicLoader({super.key});

  @override
  State<HolographicLoader> createState() => _HolographicLoaderState();
}

class _HolographicLoaderState extends State<HolographicLoader> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..repeat(reverse: true);
    _animation = Tween<double>(begin: 0.25, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: AnimatedBuilder(
        animation: _animation,
        builder: (context, child) {
          return Opacity(
            opacity: _animation.value,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: const Color(0xFF00F0FF).withValues(alpha: 0.5),
                      width: 2.0,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF00F0FF).withValues(alpha: 0.25 * _animation.value),
                        blurRadius: 20 * _animation.value,
                        spreadRadius: 2.0 * _animation.value,
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.settings_remote,
                    color: Color(0xFF00F0FF),
                    size: 32,
                  ),
                ),
                const SizedBox(height: 24),
                const Text(
                  'INICIALIZANDO SENTINELA GPS...',
                  style: TextStyle(
                    fontFamily: 'monospace',
                    color: Color(0xFF00F0FF),
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.5,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}


