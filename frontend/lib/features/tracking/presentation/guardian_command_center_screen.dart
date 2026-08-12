import 'dart:ui';
import 'package:flutter/cupertino.dart';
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
        precacheImage(const AssetImage('assets/capas/guardian/cover_settings.jpg'), context),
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
    if (_isLoading || !_imagesLoaded) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(
                width: 200,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: const LinearProgressIndicator(
                    minHeight: 6,
                    backgroundColor: Color(0xFF16161C),
                    valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF00F0FF)),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Inicializando Sentinela GPS...',
                style: GoogleFonts.inter(
                  color: Colors.white.withValues(alpha: 0.6),
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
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
      _ModuleItem(
        title: 'Configurações',
        subtitle: 'Parâmetros e perfil',
        eyebrow: 'SISTEMA & PREFERÊNCIAS',
        route: '/admin/settings',
        isPush: true,
        glowColor: const Color(0xFFF59E0B), // Âmbar/Laranja
        coverPath: 'assets/capas/guardian/cover_settings.jpg',
      ),
    ];

    return BillingGate(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: _TechGridPainter(),
            ),
          ),
          Positioned(
            top: -100,
            left: screenWidth * 0.1,
            child: ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 80, sigmaY: 80),
              child: Container(
                width: 300,
                height: 300,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF007788).withValues(alpha: 0.12),
                ),
              ),
            ),
          ),
          Positioned(
            bottom: -100,
            right: screenWidth * 0.1,
            child: ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 100, sigmaY: 100),
              child: Container(
                width: 400,
                height: 400,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF007788).withValues(alpha: 0.08),
                ),
              ),
            ),
          ),
          CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFF16161C),
                    borderRadius: const BorderRadius.only(
                      bottomLeft: Radius.circular(32),
                      bottomRight: Radius.circular(32),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.3),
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
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white.withValues(alpha: 0.2), width: 1.5),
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
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Olá, $userName',
                            style: GoogleFonts.inter(
                              fontSize: 13,
                              color: Colors.white.withValues(alpha: 0.75),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Bem-vindo ao Sentinela GPS',
                            style: GoogleFonts.inter(
                              fontSize: 19,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              
              // Carrossel Promocional de Banners
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(top: 24.0, bottom: 28.0),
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
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                Positioned.fill(
                                  child: Material(
                                    color: Colors.transparent,
                                    child: InkWell(
                                      onTap: () {
                                        if (mod.isPush) {
                                          context.push(mod.route);
                                        } else {
                                          context.go(mod.route);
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
            ],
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

class _TechGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF007788).withValues(alpha: 0.04)
      ..strokeWidth = 1.0;

    const double step = 45.0;

    for (double x = 0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = 0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
