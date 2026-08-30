import 'dart:ui';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/config/app_config.dart';
import '../../../core/config/dynamic_config_service.dart';
import '../../../core/theme/flow_background.dart';
import '../../../core/widgets/flow_command_center_header.dart';
import '../../../grillflow/core/config/client_config.dart' as grill_config;
import 'grillflow_plans_provider.dart';
import 'grill_theme.dart';
import 'widgets/add_transaction_modal.dart';
import 'widgets/grill_promo_carousel.dart';

class _OpenBalcaoIntent extends Intent {
  const _OpenBalcaoIntent();
}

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

class _SearchableScreen {
  final String title;
  final String description;
  final String route;
  final IconData icon;

  const _SearchableScreen({
    required this.title,
    required this.description,
    required this.route,
    required this.icon,
  });
}

class GrillCommandCenterScreen extends ConsumerStatefulWidget {
  const GrillCommandCenterScreen({super.key});

  @override
  ConsumerState<GrillCommandCenterScreen> createState() => _GrillCommandCenterScreenState();
}

class _GrillCommandCenterScreenState extends ConsumerState<GrillCommandCenterScreen> {
  final _searchController = TextEditingController();
  List<_SearchableScreen> _filteredScreens = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _precacheCovers();
      _filteredScreens = _getSearchableScreens();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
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

  List<_SearchableScreen> _getSearchableScreens() {
    return const [
      _SearchableScreen(
        title: 'Mesas (PDV)',
        description: 'Mapa de mesas e comandas do salão',
        route: '/grillflow/mesas',
        icon: Icons.table_restaurant_outlined,
      ),
      _SearchableScreen(
        title: 'Comandas',
        description: 'Lista de comandas abertas',
        route: '/grillflow/comandas',
        icon: Icons.receipt_long_outlined,
      ),
      _SearchableScreen(
        title: 'Balcão',
        description: 'Venda rápida no balcão (F2)',
        route: '/grillflow/balcao',
        icon: Icons.storefront_outlined,
      ),
      _SearchableScreen(
        title: 'Delivery',
        description: 'Pedidos delivery internos',
        route: '/grillflow/delivery',
        icon: Icons.delivery_dining_outlined,
      ),
      _SearchableScreen(
        title: 'Cardápio',
        description: 'Itens e categorias do menu',
        route: '/grillflow/cardapio',
        icon: Icons.restaurant_menu_outlined,
      ),
      _SearchableScreen(
        title: 'Equipe',
        description: 'Garçons, caixa e cozinha',
        route: '/grillflow/equipe',
        icon: Icons.groups_outlined,
      ),
      _SearchableScreen(
        title: 'Caixa',
        description: 'Abertura e fechamento de caixa',
        route: '/grillflow/caixa',
        icon: Icons.point_of_sale_outlined,
      ),
      _SearchableScreen(
        title: 'Financeiro',
        description: 'Receitas, despesas e saldo',
        route: '/grillflow/financeiro',
        icon: Icons.account_balance_wallet_outlined,
      ),
      _SearchableScreen(
        title: 'Relatórios',
        description: 'KPIs e visão estratégica',
        route: '/grillflow/relatorios',
        icon: Icons.bar_chart_rounded,
      ),
      _SearchableScreen(
        title: 'Configurações',
        description: 'Perfil e parâmetros do restaurante',
        route: '/grillflow/configuracoes',
        icon: Icons.settings_outlined,
      ),
      _SearchableScreen(
        title: 'Novo Item',
        description: 'Cadastrar produto no cardápio',
        route: '/grillflow/novo-item',
        icon: Icons.add_circle_outline,
      ),
      _SearchableScreen(
        title: 'Novo Funcionário',
        description: 'Adicionar membro da equipe',
        route: '/grillflow/equipe/novo',
        icon: Icons.person_add_outlined,
      ),
      _SearchableScreen(
        title: 'Planos',
        description: 'Assinatura Basic ou Premium',
        route: '/grillflow/plans',
        icon: Icons.card_membership_outlined,
      ),
      _SearchableScreen(
        title: 'Notificações',
        description: 'Alertas do sistema',
        route: '/notifications',
        icon: Icons.notifications_outlined,
      ),
    ];
  }

  void _onSearchChanged(String query) {
    final all = _getSearchableScreens();
    if (query.trim().isEmpty) {
      setState(() => _filteredScreens = all);
      return;
    }
    final q = query.toLowerCase();
    setState(() {
      _filteredScreens = all
          .where((s) =>
              s.title.toLowerCase().contains(q) ||
              s.description.toLowerCase().contains(q))
          .toList();
    });
  }

  void _showQuickActions(BuildContext context) {
    final primary = ref.read(appConfigProvider).primaryColor;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: Container(
            color: const Color(0xFF16161C).withValues(alpha: 0.95),
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Ações Rápidas',
                  style: GoogleFonts.inter(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 16),
                _quickActionTile(ctx, 'Novo Item no Cardápio', Icons.restaurant_menu, primary,
                    () => ctx.push('/grillflow/novo-item')),
                _quickActionTile(ctx, 'Novo Funcionário', Icons.person_add, primary,
                    () => ctx.push('/grillflow/equipe/novo')),
                _quickActionTile(ctx, 'Abrir Mesa (PDV)', Icons.table_restaurant, primary,
                    () => ctx.go('/grillflow/mesas')),
                _quickActionTile(ctx, 'Nova Receita', Icons.trending_up, const Color(0xFF10B981),
                    () => showAddTransactionModal(ctx, ref, true)),
                _quickActionTile(ctx, 'Nova Despesa', Icons.trending_down, Colors.redAccent,
                    () => showAddTransactionModal(ctx, ref, false)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _quickActionTile(
    BuildContext ctx,
    String label,
    IconData icon,
    Color color,
    VoidCallback onTap,
  ) {
    return ListTile(
      leading: Icon(icon, color: color),
      title: Text(label, style: const TextStyle(color: Colors.white)),
      onTap: () {
        Navigator.pop(ctx);
        onTap();
      },
    );
  }

  void _showUpgradeDialog(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(24),
        decoration: const BoxDecoration(
          color: Color(0xFF16161C),
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.lock_outline, color: Colors.orangeAccent, size: 40),
            const SizedBox(height: 16),
            const Text(
              'Recurso Premium',
              style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'Faça upgrade para o Plano Premium e desbloqueie todos os módulos do GrillFlow.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white60, height: 1.4),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(ctx);
                context.go('/grillflow/plans');
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFFF4500),
                minimumSize: const Size(double.infinity, 48),
              ),
              child: const Text('Ver Planos', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(appConfigProvider);
    final primary = config.primaryColor;
    final activePlan = ref.watch(grillOsPlanProvider);
    final planExpired = ref.watch(grillOsPlanExpiredProvider);
    final featuresMap = ref.watch(grillOsFeaturesProvider);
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
                  onPressed: () => context.go('/grillflow/plans'),
                  style: ElevatedButton.styleFrom(backgroundColor: primary),
                  child: Text('Renovar Plano', style: TextStyle(color: primary.computeLuminance() > 0.5 ? Colors.black : Colors.white)),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final basicPlanFeatures = (featuresMap?['basicPlanFeatures'] as List<dynamic>?)?.cast<String>() ??
        kGrillBasicPlanRoutes;

    final orgSecondary = grill_config.ClientConfig.isCustomClient
        ? grill_config.ClientConfig.secondaryColor
        : const Color(0xFFFFB300);

    final modules = [
      _ModuleItem(
        title: 'Mesas',
        subtitle: 'PDV e mapa do salão',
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
        title: 'Comandas',
        subtitle: 'Pedidos em andamento',
        eyebrow: 'FLUXO',
        route: '/grillflow/comandas',
        glowColor: const Color(0xFFFF6B35),
        coverPath: 'assets/capas/grillflow/comandas.jpg',
      ),
      _ModuleItem(
        title: 'Balcão',
        subtitle: 'Venda rápida (F2)',
        eyebrow: 'PDV',
        route: '/grillflow/balcao',
        glowColor: const Color(0xFFE91E63),
        coverPath: 'assets/capas/grillflow/mesas.png',
      ),
      _ModuleItem(
        title: 'Delivery',
        subtitle: 'Pedidos para entrega',
        eyebrow: 'DELIVERY',
        route: '/grillflow/delivery',
        glowColor: const Color(0xFF00BCD4),
        coverPath: 'assets/capas/grillflow/comandas.jpg',
      ),
      _ModuleItem(
        title: 'Cardápio',
        subtitle: 'Itens e categorias',
        eyebrow: 'MENU',
        route: '/grillflow/cardapio',
        glowColor: const Color(0xFFFFB300),
        coverPath: 'assets/capas/grillflow/cardapio.png',
      ),
      _ModuleItem(
        title: 'Caixa',
        subtitle: 'Abertura e fechamento',
        eyebrow: 'CAIXA',
        route: '/grillflow/caixa',
        glowColor: const Color(0xFF3B82F6),
        coverPath: 'assets/capas/grillflow/caixa_equipe.jpg',
      ),
      _ModuleItem(
        title: 'Financeiro',
        subtitle: 'Receitas e despesas',
        eyebrow: 'MÉTRICAS',
        route: '/grillflow/financeiro',
        glowColor: const Color(0xFF8B5CF6),
        coverPath: 'assets/capas/grillflow/cardapio.png',
      ),
      _ModuleItem(
        title: 'Relatórios',
        subtitle: 'Visão estratégica do dia',
        eyebrow: 'ANALYTICS',
        route: '/grillflow/relatorios',
        glowColor: const Color(0xFF00E5FF),
        coverPath: 'assets/capas/grillflow/mesas.png',
      ),
      _ModuleItem(
        title: 'Planos',
        subtitle: 'Assinatura e limites',
        eyebrow: 'ASSINATURA',
        route: '/grillflow/plans',
        glowColor: const Color(0xFFF59E0B),
        coverPath: 'assets/capas/grillflow/comandas.jpg',
      ),
    ];

    final filteredModules = activePlan == GrillOsPlan.pdvOnly
        ? modules.where((m) => basicPlanFeatures.contains(m.route)).toList()
        : modules;

    final isPremium = activePlan == GrillOsPlan.allAccess;
    final searchResults = _searchController.text.isEmpty ? <_SearchableScreen>[] : _filteredScreens;

    return Shortcuts(
      shortcuts: {
        LogicalKeySet(LogicalKeyboardKey.f2): const _OpenBalcaoIntent(),
      },
      child: Actions(
        actions: {
          _OpenBalcaoIntent: CallbackAction<_OpenBalcaoIntent>(
            onInvoke: (_) {
              context.go('/grillflow/balcao');
              return null;
            },
          ),
        },
        child: Focus(
          autofocus: true,
          child: Scaffold(
      backgroundColor: kGrillPageBackground,
      body: FlowBackground(
      child: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: FlowCommandCenterHeader(
              title: _appTitle(config),
              glowColor: primary,
              onPlusTap: () => _showQuickActions(context),
              subtitleWidget: LayoutBuilder(
                builder: (context, constraints) {
                  return GestureDetector(
                    onTap: () => context.go('/grillflow/plans'),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: (activePlan == GrillOsPlan.pdvOnly ? primary : const Color(0xFF10B981))
                            .withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: (activePlan == GrillOsPlan.pdvOnly ? primary : const Color(0xFF10B981))
                              .withValues(alpha: 0.35),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            activePlan == GrillOsPlan.pdvOnly
                                ? CupertinoIcons.lock
                                : CupertinoIcons.checkmark_shield,
                            size: 11,
                            color: activePlan == GrillOsPlan.pdvOnly ? primary : const Color(0xFF10B981),
                          ),
                          const SizedBox(width: 6),
                          ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: (constraints.maxWidth - 24).clamp(0.0, double.infinity),
                            ),
                            child: Text(
                              activePlan == GrillOsPlan.pdvOnly ? 'Plano Básico' : 'Plano Premium',
                              style: GoogleFonts.inter(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                              ),
                              overflow: TextOverflow.ellipsis,
                              maxLines: 1,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.only(top: 8, bottom: 8),
                child: GrillPromoCarousel(),
              ),
            ),
          if (isPremium) ...[
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(padding, 16, padding, 8),
                child: Container(
                  height: 48,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                  ),
                  child: TextField(
                    controller: _searchController,
                    onChanged: _onSearchChanged,
                    style: GoogleFonts.inter(color: Colors.white, fontSize: 14),
                    decoration: InputDecoration(
                      hintText: 'Buscar mesas, cardápio, equipe...',
                      hintStyle: GoogleFonts.inter(color: Colors.white38, fontSize: 14),
                      prefixIcon: Icon(Icons.search, color: Colors.white.withValues(alpha: 0.5), size: 20),
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
              ),
            ),
            if (searchResults.isNotEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: padding),
                  child: Column(
                    children: searchResults
                        .map(
                          (s) => ListTile(
                            leading: Icon(s.icon, color: primary),
                            title: Text(s.title, style: const TextStyle(color: Colors.white)),
                            subtitle: Text(s.description, style: const TextStyle(color: Colors.white54, fontSize: 12)),
                            onTap: () => context.go(s.route),
                          ),
                        )
                        .toList(),
                  ),
                ),
              ),
          ],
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
                  final isLocked = activePlan == GrillOsPlan.pdvOnly &&
                      !basicPlanFeatures.contains(mod.route);

                  return ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                      child: Opacity(
                        opacity: isLocked ? 0.75 : 1,
                        child: Material(
                          color: const Color(0xFF16161C).withValues(alpha: 0.85),
                          child: InkWell(
                            onTap: () {
                              if (isLocked) {
                                _showUpgradeDialog(context);
                              } else {
                                context.go(mod.route);
                              }
                            },
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                Positioned.fill(
                                  child: Align(
                                    alignment: Alignment.centerRight,
                                    child: FractionallySizedBox(
                                      widthFactor: mod.route == '/grillflow/equipe' ? 0.72 : 0.65,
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
                                        isLocked: isLocked,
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
          ),
        ),
      ),
    );
  }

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

    if (mod.route == '/grillflow/equipe') {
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
