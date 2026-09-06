import 'dart:ui';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/widgets/animated_background.dart';
import '../../../core/widgets/flow_command_center_header.dart';
import '../../../core/widgets/touch_scale_effect.dart';
import 'widgets/fitflow_command_center_carousel.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/auth/admin_access.dart';
import '../../core/config/client_config.dart';
import 'events_sales_page.dart';
import 'sponsors_sales_page.dart';
import 'store_sales_page.dart';
import 'fitflow_platform_plan_provider.dart';

class FitflowCommandCenterScreen extends ConsumerStatefulWidget {
  const FitflowCommandCenterScreen({super.key});

  @override
  ConsumerState<FitflowCommandCenterScreen> createState() => _FitflowCommandCenterScreenState();
}

class _FitflowCommandCenterScreenState extends ConsumerState<FitflowCommandCenterScreen> {
  bool _isLoading = true;
  bool _imagesLoaded = false;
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
      debugPrint('Erro ao carregar dados do CT no CommandCenter: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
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
        precacheImage(const AssetImage('assets/capas/fitflow_members.png'), context),
        precacheImage(const AssetImage('assets/capas/fitflow_students.png'), context),
        precacheImage(const AssetImage('assets/capas/fitflow_instructors.png'), context),
        precacheImage(const AssetImage('assets/capas/fitflow_admins.png'), context),
        precacheImage(const AssetImage('assets/capas/fitflow_dashboard.png'), context),
        precacheImage(const AssetImage('assets/capas/faturas.png'), context),
        precacheImage(const AssetImage('assets/capas/Turmas e Horários.png'), context),
        precacheImage(const AssetImage('assets/capas/tutoriais.png'), context),
        precacheImage(const AssetImage('assets/capas/fitflow_plans.png'), context),
        precacheImage(const AssetImage('assets/capas/fitflow_whatsapp.png'), context),
        precacheImage(const AssetImage('assets/capas/eventos.png'), context),
        precacheImage(const AssetImage('assets/patrocinios.png'), context),
        precacheImage(const AssetImage('assets/capas/Loja.png'), context),
      ]);
    } catch (e) {
      // Ignora falha de precache caso algum asset não carregue temporariamente
    }
    if (mounted) {
      setState(() {
        _imagesLoaded = true;
      });
    }
  }

  void _showAddMenu(BuildContext context) {
    final options = [
      _DialogOption(
        label: 'Novo Membro',
        subtitle: 'Cadastrar membro',
        icon: Icons.person_add_alt_1_outlined,
        color: ClientConfig.primaryColor,
        onTap: () {
          Navigator.pop(context);
          context.push('/admin/academia/membros/formulario', extra: null);
        },
      ),
      _DialogOption(
        label: 'Novo Admin',
        subtitle: 'Adicionar administrador',
        icon: Icons.admin_panel_settings_outlined,
        color: Colors.deepOrange,
        onTap: () {
          Navigator.pop(context);
          context.push('/admin/perfil/configuracoes/admins');
        },
      ),
      _DialogOption(
        label: 'Nova Turma',
        subtitle: 'Gerenciar horários',
        icon: Icons.fitness_center_outlined,
        color: Colors.orange,
        onTap: () {
          Navigator.pop(context);
          context.push('/admin/academia/turmas/formulario', extra: null);
        },
      ),
      _DialogOption(
        label: 'Nova Modalidade',
        subtitle: 'Criar estilo luta',
        icon: Icons.sports_martial_arts_outlined,
        color: Colors.amber,
        onTap: () {
          Navigator.pop(context);
          context.push('/admin/academia/turmas/modalidade/formulario');
        },
      ),
      _DialogOption(
        label: 'Novo Plano',
        subtitle: 'Configurar mensalidade',
        icon: Icons.card_membership_outlined,
        color: Colors.orangeAccent,
        onTap: () {
          Navigator.pop(context);
          context.push('/admin/academia/planos/formulario', extra: null);
        },
      ),
      _DialogOption(
        label: 'Novo Cupom',
        subtitle: 'Criar código desconto',
        icon: Icons.confirmation_number_outlined,
        color: Colors.amberAccent,
        onTap: () {
          Navigator.pop(context);
          context.push('/admin/academia/planos/cupons/formulario', extra: null);
        },
      ),
    ];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.7),
      builder: (context) {
        return DraggableScrollableSheet(
          initialChildSize: 0.72,
          minChildSize: 0.4,
          maxChildSize: 0.92,
          expand: false,
          builder: (context, scrollController) {
            return ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(32),
              ),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFF09090B).withValues(alpha: 0.95),
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(32),
                    ),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.08),
                      width: 1.0,
                    ),
                  ),
                  child: SingleChildScrollView(
                    controller: scrollController,
                    padding: EdgeInsets.fromLTRB(
                      24,
                      16,
                      24,
                      MediaQuery.of(context).viewInsets.bottom + 32,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Handle bar
                        Center(
                          child: Container(
                            width: 40,
                            height: 4,
                            margin: const EdgeInsets.only(bottom: 24),
                            decoration: BoxDecoration(
                              color: Colors.white24,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),

                        // Header
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Criação Rápida',
                              style: GoogleFonts.outfit(
                                color: Colors.white,
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            GestureDetector(
                              onTap: () => Navigator.pop(context),
                              child: Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.06),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.08),
                                  ),
                                ),
                                child: const Icon(
                                  Icons.close,
                                  color: Colors.white54,
                                  size: 18,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Adicione rapidamente itens ao sistema.',
                          style: GoogleFonts.inter(
                            color: Colors.white38,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 24),

                        // Grid de opções
                        GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            crossAxisSpacing: 12,
                            mainAxisSpacing: 12,
                            mainAxisExtent: 72,
                          ),
                          itemCount: options.length,
                          itemBuilder: (context, index) {
                            final opt = options[index];
                            return TouchScaleEffect(
                              onTap: opt.onTap,
                              child: Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.03),
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: opt.color.withValues(alpha: 0.18),
                                    width: 1,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        color: opt.color.withValues(alpha: 0.1),
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(opt.icon, color: opt.color, size: 18),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            opt.label,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: GoogleFonts.inter(
                                              color: Colors.white,
                                              fontSize: 12,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                          Text(
                                            opt.subtitle,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: GoogleFonts.inter(
                                              color: Colors.white38,
                                              fontSize: 10,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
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

  void _openModule(_ModuleItem mod) {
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
    if (_isLoading || !_imagesLoaded) {
      return Scaffold(
        backgroundColor: const Color(0xFF000000),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(
                width: 180,
                child: ClipRRect(
                  borderRadius: const BorderRadius.all(Radius.circular(10)),
                  child: LinearProgressIndicator(
                    minHeight: 5,
                    backgroundColor: const Color(0xFF16161C),
                    valueColor: AlwaysStoppedAnimation<Color>(ClientConfig.primaryColor),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'INICIALIZANDO CENTRAL DE COMANDO...',
                style: TextStyle(
                  color: Colors.white60,
                  fontSize: 11,
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),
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
    final double cardHeight = isWeb ? 210.0 : 150.0;

    final double gridWidth = screenWidth - (padding * 2);
    final double totalSpacing = (crossAxisCount - 1) * 16.0;
    final double cellWidth = (gridWidth - totalSpacing) / crossAxisCount;
    final double childAspectRatio = cellWidth / cardHeight;

    final user = ref.watch(authNotifierProvider).currentUser;
    final platformPlan = user?['platformPlan'] ?? 'basico';
    final isPro = platformPlan == 'pro';
    final planAsync = ref.watch(fitflowPlatformPlanProvider);
    final planInfo = planAsync.maybeWhen(
      data: (plan) => plan,
      orElse: () => FitflowPlatformPlanInfo(
        planId: platformPlan.toString(),
        label: isPro ? 'Plano Pro' : 'Plano Starter',
        isPremium: isPro,
      ),
    );

    // Lista de Módulos Principais do Fitflow
    final allModules = [
      _ModuleItem(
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
      _ModuleItem(
        title: 'Turmas e Horários',
        subtitle: 'Grade de aulas, modalidades e controle de presença',
        eyebrow: 'GRADE E AULAS',
        route: '/admin/academia/turmas',
        moduleId: 'classes',
        glowColor: ClientConfig.primaryColor,
        coverPath: 'assets/capas/Turmas e Horários.png',
      ),
      _ModuleItem(
        title: 'Financeiro',
        subtitle: 'Faturas, pagamentos e caixa da unidade',
        eyebrow: 'MÉTRICAS & CAIXA',
        route: '/admin/financeiro',
        moduleId: 'finance',
        glowColor: ClientConfig.primaryColor,
        coverPath: 'assets/capas/fitflow_admins.png',
      ),
      if (canAccessAdminModule(user, 'events'))
        _ModuleItem(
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
      if (canAccessAdminModule(user, 'store'))
        _ModuleItem(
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
      if (isInstructorUser(user))
        _ModuleItem(
          title: 'Minhas Faturas',
          subtitle: 'Mensalidades e cobranças do instrutor',
          eyebrow: 'FINANCEIRO PESSOAL',
          route: '/admin/perfil/faturas',
          moduleId: 'profile',
          glowColor: ClientConfig.primaryColor,
          coverPath: 'assets/capas/faturas.png',
        ),
      if (canAccessAdminModule(user, 'sponsors'))
        _ModuleItem(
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
      if (isPro) ...[
        _ModuleItem(
          title: 'Automação WhatsApp',
          subtitle: 'Configurar disparos automáticos e lembretes por WhatsApp',
          eyebrow: 'COMUNICAÇÃO & RETENÇÃO',
          route: '/admin/academia/automacao-whatsapp',
          moduleId: 'whatsapp',
          glowColor: ClientConfig.primaryColor,
          coverPath: 'assets/capas/fitflow_whatsapp.png',
        ),
        _ModuleItem(
          title: 'Tutoriais e Treinamento',
          subtitle: 'Vídeos educativos e dicas de marketing para a academia',
          eyebrow: 'SUPORTE E APRENDIZADO',
          route: '/admin/academia/tutoriais',
          moduleId: 'tutorials',
          glowColor: ClientConfig.primaryColor,
          coverPath: 'assets/capas/tutoriais.png',
        ),
        _ModuleItem(
          title: 'Visão Geral & BI',
          subtitle: 'Indicadores de faturamento, novos alunos e gráficos estratégicos',
          eyebrow: 'CENTRAL DE INTELIGÊNCIA',
          route: '/admin/painel/metricas',
          moduleId: 'metrics',
          glowColor: ClientConfig.primaryColor,
          coverPath: 'assets/capas/fitflow_dashboard.png',
        ),
      ],
    ];

    final modules = allModules
        .where((m) => canAccessAdminModule(user, m.moduleId))
        .toList();
    final showMetricsCarousel = canAccessAdminModule(user, 'finance') ||
        canAccessAdminModule(user, 'metrics');

    // Quick Actions (Ações Rápidas)
    /*
    final quickActions = [
      _QuickActionItem(
        label: 'Novo Membro',
        iconData: CupertinoIcons.person_add,
        route: '/admin/academia/membros/formulario',
      ),
      _QuickActionItem(
        label: 'Nova Turma',
        iconData: Icons.fitness_center_outlined,
        route: '/admin/academia/turmas/formulario',
      ),
      _QuickActionItem(
        label: 'Novo Evento',
        iconData: Icons.event_note_outlined,
        route: '/admin/academia/eventos/formulario',
      ),
      _QuickActionItem(
        label: 'Novo Produto',
        iconData: CupertinoIcons.bag,
        route: '/admin/academia/loja/formulario',
      ),
    ];
    */

    return Scaffold(
      backgroundColor: const Color(0xFF070709),
      body: AnimatedBackground(
        child: RefreshIndicator(
          color: ClientConfig.primaryColor, // Laranja Neon
          backgroundColor: const Color(0xFF16161C),
          strokeWidth: 2.5,
          onRefresh: () async {
            try {
              final refreshes = <Future<void>>[
                ref.refresh(fitflowPlatformPlanProvider.future),
                _loadCTData(),
              ];
              if (showMetricsCarousel) {
                refreshes.addAll([
                  ref.refresh(fitflowCommandCenterStatsProvider.future),
                  ref.refresh(fitflowFinancialReportProvider.future),
                ]);
              }
              await Future.wait(refreshes);
            } catch (_) {}
          },
          child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              slivers: [
                // Header
                SliverToBoxAdapter(
                  child: FlowCommandCenterHeader(
                    title: ClientConfig.appName,
                    glowColor: ClientConfig.primaryColor,
                    onPlusTap: isInstructorUser(user) ||
                            !canWriteAdminModule(user, 'members')
                        ? null
                        : () => _showAddMenu(context),
                    subtitleWidget: isInstructorUser(user)
                        ? null
                        : LayoutBuilder(
                      builder: (context, constraints) {
                        final accent = planInfo.isPremium
                            ? const Color(0xFF10B981)
                            : ClientConfig.primaryColor;
                        return GestureDetector(
                          onTap: () => context.push('/admin/perfil/assinatura'),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: accent.withValues(alpha: 0.35)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  planInfo.isPremium
                                      ? CupertinoIcons.checkmark_shield
                                      : CupertinoIcons.lock,
                                  size: 11,
                                  color: accent,
                                ),
                                const SizedBox(width: 6),
                                ConstrainedBox(
                                  constraints: BoxConstraints(
                                    maxWidth: (constraints.maxWidth - 24).clamp(0.0, double.infinity),
                                  ),
                                  child: Text(
                                    planInfo.label,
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

              // Seção de Telemetria/Métricas Principais (Carrossel Estratégico)
              if (showMetricsCarousel)
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.only(top: 16.0),
                    child: FitflowCommandCenterCarousel(),
                  ),
                ),


              // Grid de Módulos (Central de Comando)
              SliverPadding(
                padding: EdgeInsets.only(
                  left: padding,
                  right: padding,
                  top: 28.0,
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

class _ModuleItem {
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

  const _ModuleItem({
    required this.title,
    required this.subtitle,
    this.lockedSubtitle = '',
    required this.eyebrow,
    required this.route,
    required this.moduleId,
    required this.glowColor,
    this.lockedGlowColor = const Color(0xFF9333EA),
    required this.coverPath,
    this.isEnabled = true,
  });
}

/*
class _QuickActionItem {
  final String label;
  final IconData iconData;
  final String route;

  const _QuickActionItem({
    required this.label,
    required this.iconData,
    required this.route,
  });
}
*/

class _DialogOption {
  final String label;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  const _DialogOption({
    required this.label,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.onTap,
  });
}
