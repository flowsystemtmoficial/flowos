import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/widgets/touch_scale_effect.dart';
import '../../../core/widgets/holographic_loader.dart';
import '../../../core/widgets/flow_command_center_header.dart';
import 'fga_monitor_carousel.dart';

class _FgaModuleItem {
  final String title;
  final String subtitle;
  final String eyebrow;
  final String route;
  final Color glowColor;
  final String coverPath;

  _FgaModuleItem({
    required this.title,
    required this.subtitle,
    required this.eyebrow,
    required this.route,
    required this.glowColor,
    required this.coverPath,
  });
}

class FgaCommandCenterScreen extends ConsumerStatefulWidget {
  const FgaCommandCenterScreen({super.key});

  @override
  ConsumerState<FgaCommandCenterScreen> createState() => _FgaCommandCenterScreenState();
}

class _FgaCommandCenterScreenState extends ConsumerState<FgaCommandCenterScreen> {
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
        precacheImage(const AssetImage('assets/imagens/fga_strategic_cover.jpg'), context),
        precacheImage(const AssetImage('assets/imagens/fga_clients_cover.jpg'), context),
        precacheImage(const AssetImage('assets/imagens/fga_products_cover.jpg'), context),
        precacheImage(const AssetImage('assets/imagens/fga_kanban_cover.jpg'), context),
        precacheImage(const AssetImage('assets/imagens/fga_vps_cover.jpg'), context),
        precacheImage(const AssetImage('assets/capas/guardian/marketing_cover.jpg'), context),
        precacheImage(const NetworkImage('https://images.unsplash.com/photo-1535713875002-d1d0cf377fde?auto=format&fit=crop&w=150&q=80'), context),
      ]);
    } catch (e) {
      // Ignora erro caso o usuário esteja sem internet ou alguma imagem não exista
    }
    
    if (mounted) {
      setState(() {
        _imagesLoaded = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (_isLoading || !_imagesLoaded) {
      return Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        body: const HolographicLoader(text: 'INICIALIZANDO FGA GROUP...'),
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
      _FgaModuleItem(
        title: 'Planejamento FGA',
        subtitle: 'Ciclos estratégicos e metas (OKRs)',
        eyebrow: 'ESTRATÉGIA',
        route: '/admin/planning',
        glowColor: const Color(0xFF00E5FF),
        coverPath: 'assets/imagens/fga_strategic_cover.jpg',
      ),
      _FgaModuleItem(
        title: 'Usuários',
        subtitle: 'Gerenciamento de contas e acessos',
        eyebrow: 'CONTAS & ACESSO',
        route: '/admin/users',
        glowColor: const Color(0xFFA855F7), // Roxo Neon
        coverPath: 'assets/imagens/fga_clients_cover.jpg',
      ),
      _FgaModuleItem(
        title: 'Produtos FlowOS',
        subtitle: 'Catálogo de serviços e planos',
        eyebrow: 'SERVIÇOS & PLANOS',
        route: '/admin/products',
        glowColor: const Color(0xFFEC4899), // Rosa/Magenta Neon
        coverPath: 'assets/imagens/fga_products_cover.jpg',
      ),
      _FgaModuleItem(
        title: 'Kanban FlowOS',
        subtitle: 'Quadro de tarefas corporativas',
        eyebrow: 'FLUXO DE PROJETOS',
        route: '/admin/kanban',
        glowColor: const Color(0xFF3B82F6), // Azul Elétrico
        coverPath: 'assets/imagens/fga_kanban_cover.jpg',
      ),
      _FgaModuleItem(
        title: 'Monitor VPS',
        subtitle: 'Status e latência dos servidores',
        eyebrow: 'DEVOPS & INFRA',
        route: '/admin/vps',
        glowColor: const Color(0xFFF59E0B), // Âmbar/Laranja
        coverPath: 'assets/imagens/fga_vps_cover.jpg',
      ),
      _FgaModuleItem(
        title: 'Marketing',
        subtitle: 'Central de campanhas e imagens',
        eyebrow: 'CRESCIMENTO',
        route: '/admin/marketing',
        glowColor: const Color(0xFFFF2A55), // Vermelho Neon/Rosa
        coverPath: 'assets/capas/guardian/marketing_cover.jpg',
      ),
    ];

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header estilo Guardian CommandCenter, mas adaptado para FGA
            const FlowCommandCenterHeader(
              title: 'FGA Group',
            ),
            const SizedBox(height: 32),

            // Monitor Carousel
            const FgaMonitorCarousel(),
            const SizedBox(height: 32),

            // Quick Actions
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24.0),
              child: Text(
                'Ações Rápidas',
                style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
            ),
            const SizedBox(height: 16),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 24.0),
              child: Row(
                children: [
                  _buildQuickAction(
                    context,
                    icon: Icons.person_add_alt_1_rounded,
                    label: 'Novo Cliente',
                    onTap: () => context.push('/admin/new_client'),
                  ),
                  const SizedBox(width: 16),
                  _buildQuickAction(
                    context,
                    icon: Icons.post_add_rounded,
                    label: 'Novo Produto',
                    onTap: () => context.push('/admin/products/new'),
                  ),
                  const SizedBox(width: 16),
                  _buildQuickAction(
                    context,
                    icon: Icons.receipt_long_rounded,
                    label: 'Custos',
                    onTap: () => context.push('/admin/costs'),
                  ),
                  const SizedBox(width: 16),
                  _buildQuickAction(
                    context,
                    icon: Icons.settings_rounded,
                    label: 'Ajustes',
                    onTap: () => context.push('/admin/settings'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 32),

            // Modules Grid
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24.0),
              child: Text(
                'Módulos do Sistema',
                style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
            ),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24.0),
              child: GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: crossAxisCount,
                  crossAxisSpacing: 16.0,
                  mainAxisSpacing: 16.0,
                  childAspectRatio: childAspectRatio,
                ),
                itemCount: modules.length,
                itemBuilder: (context, index) {
                  final mod = modules[index];
                  return TouchScaleEffect(
                    onTap: () => context.push(mod.route),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(24),
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 12.0, sigmaY: 12.0),
                        child: Container(
                          decoration: BoxDecoration(
                            color: const Color(0xFF16161C).withOpacity(0.85),
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(
                              color: Colors.white.withOpacity(0.06),
                              width: 1.0,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.2),
                                blurRadius: 15,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: Stack(
                            children: [
                              // Imagem de capa com Fade à direita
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
                                            Colors.black.withOpacity(0.55),
                                            Colors.transparent,
                                          ],
                                        ).createShader(rect);
                                      },
                                      blendMode: BlendMode.dstIn,
                                      child: Image.asset(
                                        mod.coverPath,
                                        fit: BoxFit.cover,
                                        errorBuilder: (context, error, stackTrace) => Container(
                                          color: mod.glowColor.withOpacity(0.2),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              Positioned.fill(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 22.0, vertical: 20.0),
                                  child: Row(
                                    children: [
                                      // Conteúdo de Textos
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          children: [
                                            // Eyebrow neon superior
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
                                            // Título Principal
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
                                            // Descrição do Módulo
                                            Text(
                                              mod.subtitle,
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: GoogleFonts.inter(
                                                color: Colors.white.withOpacity(0.6),
                                                fontSize: 12,
                                                fontWeight: FontWeight.w400,
                                                height: 1.3,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(width: 16),
                                          // Chevron à direita iluminado na cor do glow
                                          Container(
                                            padding: const EdgeInsets.all(8),
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: mod.glowColor.withOpacity(0.1),
                                              border: Border.all(
                                                color: mod.glowColor.withOpacity(0.15),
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
                  ),
                ),
                const SizedBox(height: 32),
              ],
            ),
          ),
        );
      }

    Widget _buildQuickAction(BuildContext context, {required IconData icon, required String label, required VoidCallback onTap}) {
      final theme = Theme.of(context);
      final cardColor = const Color(0xFF16161C).withOpacity(0.85);

      return TouchScaleEffect(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(8.0),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: Colors.white.withOpacity(0.06),
                    width: 1.0,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.2),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Icon(
                  icon,
                  size: 28,
                  color: theme.primaryColor,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                label,
                style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: Colors.white.withOpacity(0.8),
                    ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }
  }
