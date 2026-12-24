import 'dart:ui';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/widgets/animated_background.dart';
import '../../../core/widgets/touch_scale_effect.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/auth/admin_access.dart';
import '../../core/config/client_config.dart';
import 'events_sales_page.dart';
import 'sponsors_sales_page.dart';
import 'store_sales_page.dart';
import 'package:flow_os/core/screens/screen_access.dart';

class _GestaoModuleItem {
  final String title;
  final String subtitle;
  final String lockedSubtitle;
  final String eyebrow;
  final String route;
  final String moduleId;
  final Color glowColor;
  final Color lockedGlowColor;
  final String coverPath;
  final bool isEnabled;

  const _GestaoModuleItem({
    required this.title,
    required this.subtitle,
    this.lockedSubtitle = '',
    required this.eyebrow,
    required this.route,
    required this.moduleId,
    required this.glowColor,
    this.lockedGlowColor = const Color(0xFFFF9500),
    required this.coverPath,
    this.isEnabled = true,
  });
}

class GestaoPage extends ConsumerStatefulWidget {
  const GestaoPage({super.key});

  @override
  ConsumerState<GestaoPage> createState() => _GestaoPageState();
}

class _GestaoPageState extends ConsumerState<GestaoPage> {
  bool _isLoading = true;
  bool _eventsEnabled = false;
  bool _sponsorsEnabled = false;
  bool _storeEnabled = false;

  @override
  void initState() {
    super.initState();
    _loadCTData();
  }

  Future<void> _loadCTData() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
    });
    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      if (token != null) {
        final client = authProvider.authService.client;
        final ctData = await client.query('cts:getMyCT', {'token': token});
        if (mounted && ctData != null) {
          setState(() {
            _eventsEnabled = ctData['eventsEnabled'] == true;
            _sponsorsEnabled = ctData['sponsorsEnabled'] == true;
            _storeEnabled = ctData['storeEnabled'] == true;
          });
        }
      }
    } catch (e) {
      debugPrint('Erro ao carregar dados do CT na Gestão: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _showEventsUpgradeDialog() async {
    final updated = await EventsSalesPage.show(context);
    if (updated == true) {
      _loadCTData();
    }
  }

  Future<void> _showSponsorsUpgradeDialog() async {
    final updated = await SponsorsSalesPage.show(context);
    if (updated == true) {
      _loadCTData();
    }
  }

  Future<void> _showStoreUpgradeDialog() async {
    final updated = await StoreSalesPage.show(context);
    if (updated == true) {
      _loadCTData();
    }
  }

  void _openModule(_GestaoModuleItem mod) {
    if (!mod.isEnabled) {
      if (mod.moduleId == 'events') {
        _showEventsUpgradeDialog();
      } else if (mod.moduleId == 'sponsors') {
        _showSponsorsUpgradeDialog();
      } else if (mod.moduleId == 'store') {
        _showStoreUpgradeDialog();
      }
      return;
    }
    context.push(mod.route);
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        backgroundColor: const Color(0xFF070709),
        body: Center(
          child: CircularProgressIndicator(
            valueColor: AlwaysStoppedAnimation<Color>(ClientConfig.primaryColor),
          ),
        ),
      );
    }

    final user = ref.watch(authNotifierProvider).currentUser;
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
    final double cardHeight = isWeb ? 210.0 : 150.0;

    final double gridWidth = screenWidth - (padding * 2);
    final double totalSpacing = (crossAxisCount - 1) * 16.0;
    final double cellWidth = (gridWidth - totalSpacing) / crossAxisCount;
    final double childAspectRatio = cellWidth / cardHeight;

    // Lista dos 6 módulos exclusivos de Gestão
    final List<_GestaoModuleItem> allModules = [
      _GestaoModuleItem(
        title: isInstructorUser(user) ? 'Alunos' : 'Membros da Equipe',
        subtitle: isInstructorUser(user)
            ? 'Alunos matriculados e ativos em treinamento na unidade'
            : 'Controle de alunos, instrutores e administradores',
        eyebrow: 'CONTROLE DA ACADEMIA',
        route: membersListRouteForUser(user),
        moduleId: 'members',
        glowColor: ClientConfig.primaryColor,
        coverPath: 'assets/capas/fitflow_members.png',
      ),
      _GestaoModuleItem(
        title: 'Turmas e Horários',
        subtitle: 'Grade de aulas, modalidades e controle de presença',
        eyebrow: 'GRADE E AULAS',
        route: '/admin/academia/turmas',
        moduleId: 'classes',
        glowColor: ClientConfig.primaryColor,
        coverPath: 'assets/capas/Turmas e Horários.png',
      ),
      _GestaoModuleItem(
        title: 'Eventos e Graduações',
        subtitle: 'Gerencie seminários, torneios, exames de faixas e inscrições',
        lockedSubtitle: 'Campeonatos, exames de faixa e venda de inscrições pelo app',
        eyebrow: 'ORGANIZAÇÃO & EVENTOS',
        route: '/admin/academia/eventos',
        moduleId: 'events',
        glowColor: ClientConfig.primaryColor,
        lockedGlowColor: ClientConfig.primaryColor,
        coverPath: 'assets/capas/eventos.png',
        isEnabled: _eventsEnabled,
      ),
      _GestaoModuleItem(
        title: 'Loja Online',
        subtitle: 'Produtos, pedidos e vendas da academia pelo app',
        lockedSubtitle: 'Venda kimonos, equipamentos e itens com PIX pelo app',
        eyebrow: 'VENDAS & PRODUTOS',
        route: '/admin/academia/loja',
        moduleId: 'store',
        glowColor: ClientConfig.primaryColor,
        lockedGlowColor: ClientConfig.primaryColor,
        coverPath: 'assets/capas/Loja.png',
        isEnabled: _storeEnabled,
      ),
      _GestaoModuleItem(
        title: 'Patrocinadores & Visibilidade',
        subtitle: 'Gerencie logos no site, telão de eventos e cards de luta',
        lockedSubtitle: 'Monetize com logos no site, telão e cards de luta',
        eyebrow: 'MARKETING & PARCERIAS',
        route: '/admin/academia/patrocinadores',
        moduleId: 'sponsors',
        glowColor: ClientConfig.primaryColor,
        lockedGlowColor: ClientConfig.primaryColor,
        coverPath: 'assets/patrocinios.png',
        isEnabled: _sponsorsEnabled,
      ),
      _GestaoModuleItem(
        title: 'Tutoriais e Treinamento',
        subtitle: 'Vídeos educativos e dicas de marketing para a academia',
        eyebrow: 'SUPORTE E APRENDIZADO',
        route: '/admin/academia/tutoriais',
        moduleId: 'tutorials',
        glowColor: ClientConfig.primaryColor,
        coverPath: 'assets/capas/tutoriais.png',
      ),
    ];

    final modules = allModules
        .where((m) => canAccessAdminModule(user, m.moduleId) && ref.watch(screenGateProvider)(m.route))
        .toList();

    return Scaffold(
      backgroundColor: const Color(0xFF070709),
      body: AnimatedBackground(
        child: RefreshIndicator(
          color: ClientConfig.primaryColor,
          backgroundColor: const Color(0xFF16161C),
          strokeWidth: 2.5,
          onRefresh: () async {
            await _loadCTData();
          },
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            slivers: [
              // Header de Gestão com botão de voltar
              SliverToBoxAdapter(
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(padding, 16.0, padding, 8.0),
                    child: Row(
                      children: [
                        TouchScaleEffect(
                          onTap: () {
                            if (context.canPop()) {
                              context.pop();
                            } else {
                              context.go('/admin/painel');
                            }
                          },
                          child: Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: const Color(0xFF16161C).withValues(alpha: 0.8),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.08),
                              ),
                            ),
                            child: const Icon(
                              Icons.arrow_back_ios_new_rounded,
                              color: Colors.white,
                              size: 18,
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'GESTÃO DA UNIDADE',
                                style: GoogleFonts.inter(
                                  color: ClientConfig.primaryColor,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1.5,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Gestão',
                                style: GoogleFonts.outfit(
                                  color: Colors.white,
                                  fontSize: 26,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: -0.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: ClientConfig.primaryColor.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: ClientConfig.primaryColor.withValues(alpha: 0.25),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                CupertinoIcons.square_grid_2x2,
                                color: ClientConfig.primaryColor,
                                size: 13,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                '${modules.length} MÓDULOS',
                                style: GoogleFonts.inter(
                                  color: ClientConfig.primaryColor,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.5,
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

              // Grid com os 6 cards de Gestão
              SliverPadding(
                padding: EdgeInsets.only(
                  left: padding,
                  right: padding,
                  top: 20.0,
                  bottom: 50.0,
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
                      final accentColor = mod.isEnabled ? mod.glowColor : mod.lockedGlowColor;
                      return TouchScaleEffect(
                        onTap: () => _openModule(mod),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(24),
                          child: BackdropFilter(
                            filter: ImageFilter.blur(sigmaX: 12.0, sigmaY: 12.0),
                            child: Container(
                              decoration: BoxDecoration(
                                color: const Color(0xFF16161C).withValues(alpha: 0.85),
                                borderRadius: BorderRadius.circular(24),
                                border: Border.all(
                                  color: mod.isEnabled
                                      ? Colors.white.withValues(alpha: 0.06)
                                      : accentColor.withValues(alpha: 0.35),
                                  width: mod.isEnabled ? 1.0 : 1.5,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: mod.isEnabled
                                        ? Colors.black.withValues(alpha: 0.2)
                                        : accentColor.withValues(alpha: 0.15),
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
                                                Colors.black.withValues(alpha: mod.isEnabled ? 0.55 : 0.75),
                                                Colors.transparent,
                                              ],
                                            ).createShader(rect);
                                          },
                                          blendMode: BlendMode.dstIn,
                                          child: ColorFiltered(
                                            colorFilter: mod.isEnabled
                                                ? const ColorFilter.mode(Colors.transparent, BlendMode.dst)
                                                : ColorFilter.mode(
                                                    Colors.black.withValues(alpha: 0.35),
                                                    BlendMode.darken,
                                                  ),
                                            child: Image.asset(
                                              mod.coverPath,
                                              fit: BoxFit.cover,
                                              errorBuilder: (context, error, stackTrace) {
                                                return const SizedBox.shrink();
                                              },
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  if (!mod.isEnabled)
                                    Positioned.fill(
                                      child: DecoratedBox(
                                        decoration: BoxDecoration(
                                          gradient: LinearGradient(
                                            begin: Alignment.topLeft,
                                            end: Alignment.bottomRight,
                                            colors: [
                                              accentColor.withValues(alpha: 0.06),
                                              Colors.transparent,
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  if (!mod.isEnabled)
                                    Positioned(
                                      top: 14,
                                      right: 14,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                        decoration: BoxDecoration(
                                          gradient: LinearGradient(
                                            colors: [
                                              accentColor.withValues(alpha: 0.9),
                                              mod.lockedGlowColor.withValues(alpha: 0.9),
                                            ],
                                          ),
                                          borderRadius: BorderRadius.circular(20),
                                          boxShadow: [
                                            BoxShadow(
                                              color: accentColor.withValues(alpha: 0.35),
                                              blurRadius: 12,
                                            ),
                                          ],
                                        ),
                                        child: Text(
                                          'PREMIUM ⚡',
                                          style: GoogleFonts.outfit(
                                            color: Colors.white,
                                            fontSize: 9,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: 0.8,
                                          ),
                                        ),
                                      ),
                                    ),
                                  Positioned.fill(
                                    child: Material(
                                      color: Colors.transparent,
                                      child: InkWell(
                                        onTap: () => _openModule(mod),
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
                                                        color: accentColor,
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
                                                      style: GoogleFonts.outfit(
                                                        color: Colors.white,
                                                        fontSize: isWeb ? 22 : 20,
                                                        fontWeight: FontWeight.bold,
                                                        letterSpacing: -0.2,
                                                      ),
                                                    ),
                                                    const SizedBox(height: 6),
                                                    Text(
                                                      mod.isEnabled ? mod.subtitle : mod.lockedSubtitle,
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
                                                  color: accentColor.withValues(alpha: 0.1),
                                                  border: Border.all(
                                                    color: accentColor.withValues(alpha: 0.2),
                                                    width: 1,
                                                  ),
                                                ),
                                                child: Icon(
                                                  mod.isEnabled
                                                      ? Icons.chevron_right_rounded
                                                      : Icons.lock_outline_rounded,
                                                  color: accentColor,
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
                        ),
                      );
                    },
                    childCount: modules.length,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
