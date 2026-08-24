import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/widgets/animated_background.dart';
import '../../../core/widgets/flow_command_center_header.dart';
import '../../../core/widgets/touch_scale_effect.dart';
import 'widgets/fitflow_command_center_carousel.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/config/client_config.dart';

class FitflowCommandCenterScreen extends ConsumerStatefulWidget {
  const FitflowCommandCenterScreen({super.key});

  @override
  ConsumerState<FitflowCommandCenterScreen> createState() => _FitflowCommandCenterScreenState();
}

class _FitflowCommandCenterScreenState extends ConsumerState<FitflowCommandCenterScreen> {
  bool _isLoading = true;
  bool _imagesLoaded = false;

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 300), () {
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
        precacheImage(const AssetImage('assets/capas/fitflow_members.png'), context),
        precacheImage(const AssetImage('assets/capas/fitflow_students.png'), context),
        precacheImage(const AssetImage('assets/capas/fitflow_instructors.png'), context),
        precacheImage(const AssetImage('assets/capas/fitflow_admins.png'), context),
        precacheImage(const AssetImage('assets/capas/fitflow_dashboard.png'), context),
        precacheImage(const AssetImage('assets/capas/Turmas e Horários.png'), context),
        precacheImage(const AssetImage('assets/capas/tutoriais.png'), context),
        precacheImage(const AssetImage('assets/capas/fitflow_plans.png'), context),
        precacheImage(const AssetImage('assets/capas/fitflow_whatsapp.png'), context),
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
        label: 'Novo Aluno',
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

    // Lista de Módulos Principais do Fitflow
    final modules = [
      _ModuleItem(
        title: 'Membros da Equipe',
        subtitle: 'Controle de alunos, instrutores e administradores',
        eyebrow: 'CONTROLE DA ACADEMIA',
        route: '/admin/academia/membros',
        glowColor: ClientConfig.primaryColor,
        coverPath: 'assets/capas/fitflow_members.png',
      ),
      _ModuleItem(
        title: 'Turmas e Horários',
        subtitle: 'Grade de aulas, modalidades e controle de presença',
        eyebrow: 'GRADE E AULAS',
        route: '/admin/academia/turmas',
        glowColor: ClientConfig.primaryColor,
        coverPath: 'assets/capas/Turmas e Horários.png',
      ),
      _ModuleItem(
        title: 'Financeiro',
        subtitle: 'Planos, cupons, faturas, pagamentos e caixa da unidade',
        eyebrow: 'MÉTRICAS & CAIXA',
        route: '/admin/financeiro',
        glowColor: ClientConfig.primaryColor,
        coverPath: 'assets/capas/fitflow_admins.png',
      ),
      if (isPro) ...[
        _ModuleItem(
          title: 'Automação WhatsApp',
          subtitle: 'Configurar disparos automáticos e lembretes por WhatsApp',
          eyebrow: 'COMUNICAÇÃO & RETENÇÃO',
          route: '/admin/academia/automacao-whatsapp',
          glowColor: ClientConfig.primaryColor,
          coverPath: 'assets/capas/fitflow_whatsapp.png',
        ),
        _ModuleItem(
          title: 'Tutoriais e Treinamento',
          subtitle: 'Vídeos educativos e dicas de marketing para a academia',
          eyebrow: 'SUPORTE E APRENDIZADO',
          route: '/admin/academia/tutoriais',
          glowColor: ClientConfig.primaryColor,
          coverPath: 'assets/capas/tutoriais.png',
        ),
        _ModuleItem(
          title: 'Visão Geral & BI',
          subtitle: 'Indicadores de faturamento, novos alunos e gráficos estratégicos',
          eyebrow: 'CENTRAL DE INTELIGÊNCIA',
          route: '/admin/painel/metricas',
          glowColor: ClientConfig.primaryColor,
          coverPath: 'assets/capas/fitflow_dashboard.png',
        ),
      ],
      _ModuleItem(
        title: 'Planos',
        subtitle: isPro 
            ? 'Plano PRO Ativo - Ver detalhes da assinatura'
            : 'Plano BÁSICO Ativo - Clique para fazer upgrade para o PRO',
        eyebrow: 'PLANOS E ASSINATURA',
        route: '/admin/perfil/assinatura',
        glowColor: ClientConfig.primaryColor,
        coverPath: 'assets/capas/fitflow_plans.png',
      ),
    ];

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
      backgroundColor: const Color(0xFF000000),
      body: AnimatedBackground(
        child: Stack(
          children: [
            // Grade digital sutil
            Positioned.fill(
              child: CustomPaint(
                painter: _TechGridPainter(),
              ),
            ),
          // Luzes de profundidade
          Positioned(
            top: -100,
            left: screenWidth * 0.1,
            child: ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 90, sigmaY: 90),
              child: Container(
                width: 300,
                height: 300,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: ClientConfig.primaryColor.withValues(alpha: 0.10), // Luz Laranja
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
                  color: ClientConfig.primaryColor.withValues(alpha: 0.08), // Luz Laranja
                ),
              ),
            ),
          ),
          // Scroll principal com gesto para baixo para atualizar
          RefreshIndicator(
            color: ClientConfig.primaryColor, // Laranja Neon
            backgroundColor: const Color(0xFF16161C),
            strokeWidth: 2.5,
            onRefresh: () async {
              try {
                await Future.wait([
                  ref.refresh(fitflowCommandCenterStatsProvider.future),
                  ref.refresh(fitflowFinancialReportProvider.future),
                ]);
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
                  onPlusTap: () => _showAddMenu(context),
                ),
              ),

              // Seção de Telemetria/Métricas Principais (Carrossel Estratégico)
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
                      return TouchScaleEffect(
                        onTap: () => context.push(mod.route),
                        child: ClipRRect(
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
                                  // Imagem de capa à direita com fade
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
                                            errorBuilder: (context, error, stackTrace) {
                                              return const SizedBox.shrink();
                                            },
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  // InkWell interativo
                                  Positioned.fill(
                                    child: Material(
                                      color: Colors.transparent,
                                      child: InkWell(
                                        onTap: () => context.push(mod.route),
                                        borderRadius: BorderRadius.circular(24),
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
                                                      style: GoogleFonts.outfit(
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
                                              // Chevron à direita iluminado na cor do glow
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
        ],
      ),
    ),
  );
}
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

class _TechGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = ClientConfig.primaryColor.withValues(alpha: 0.035)
      ..strokeWidth = 0.8;

    const double step = 42.0;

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
