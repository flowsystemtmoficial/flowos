import 'dart:ui';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/auth/auth_service.dart';
import 'widgets/barber_promo_carousel.dart';
import '../../../core/config/dynamic_config_service.dart';
import '../../../core/config/app_config.dart';
import '../../../core/auth/auth_provider.dart';
import '../../../core/network/convex_client.dart';
// Import do provider do financeiro para mudar a aba caso o usuário pesruise pelas métricas
import '../../finance/data/finance_service.dart';
import 'agenda_os_plans_provider.dart';
import '../../../core/widgets/flow_command_center_header.dart';
import '../../../core/auth/business_localization.dart';

class CommandCenterScreen extends ConsumerStatefulWidget {
  const CommandCenterScreen({super.key});

  @override
  ConsumerState<CommandCenterScreen> createState() => _CommandCenterScreenState();
}

class _CommandCenterScreenState extends ConsumerState<CommandCenterScreen> {
  final TextEditingController _searchController = TextEditingController();
  List<_SearchableScreen> _searchResults = [];
  bool _isLoading = false;
  bool _imagesLoaded = false;
  bool _isSearching = false;
  List<_SearchableScreen> _filteredScreens = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _preloadAssets();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
  }

  Future<void> _preloadAssets() async {
    try {
      // Pré-carrega todas as imagens pesadas antes de mostrar a tela
      await Future.wait([
        precacheImage(const AssetImage('assets/capas/barberflow/cover_gerenciar.jpg'), context),
        precacheImage(const AssetImage('assets/capas/barberflow/cover_portal.jpg'), context),
        precacheImage(const AssetImage('assets/capas/barberflow/cover_agendamentos.jpg'), context),
        precacheImage(const AssetImage('assets/capas/barberflow/cover_financeiro.jpg'), context),
        precacheImage(const AssetImage('assets/capas/barberflow/cover_configuracoes.jpg'), context),
        // Capas do Tattoo Studio
        precacheImage(const AssetImage('assets/capas/tattooflow/cover_gerenciar.jpg'), context),
        precacheImage(const AssetImage('assets/capas/tattooflow/cover_portal.jpg'), context),
        precacheImage(const AssetImage('assets/capas/tattooflow/cover_agendamentos.jpg'), context),
        precacheImage(const AssetImage('assets/capas/tattooflow/cover_financeiro.jpg'), context),
        precacheImage(const AssetImage('assets/capas/tattooflow/membros_barbeiros.jpg'), context),
        // Icons
        precacheImage(const AssetImage('assets/icons/agendar.png'), context),
        precacheImage(const AssetImage('assets/icons/corte-realizado.png'), context),
        precacheImage(const AssetImage('assets/icons/nova-despesa.png'), context),
        precacheImage(const AssetImage('assets/icons/novo-cliente.png'), context),
        precacheImage(const AssetImage('assets/icons/novo-barbeiro.png'), context),
        precacheImage(const AssetImage('assets/icons/novo-servico.png'), context),
        precacheImage(const NetworkImage('https://images.unsplash.com/photo-1535713875002-d1d0cf377fde?auto=format&fit=crop&w=150&q=80'), context),
        precacheImage(const NetworkImage('https://images.unsplash.com/photo-1570295999919-56ceb5ecca61?auto=format&fit=crop&w=100&q=80'), context),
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

  // Mapeamento de telas pesquisáveis do app BarberFlow
  List<_SearchableScreen> _getSearchableScreens(BusinessLocalization loc) {
    return [
      _SearchableScreen(
        title: loc.isTattoo ? 'Artistas (Equipe)' : 'Membros (Equipe)',
        description: loc.teamDescription,
        route: '/members/directory',
        icon: CupertinoIcons.group,
      ),
      _SearchableScreen(
        title: loc.isTattoo ? 'Tatuagens' : 'Serviços',
        description: loc.isTattoo ? 'Catálogo de designs e preços' : 'Catálogo de cortes, preços e tempos de atendimento',
        route: '/members/services',
        icon: CupertinoIcons.scissors,
      ),
      _SearchableScreen(
        title: 'Agendamentos',
        description: loc.isTattoo ? 'Calendário de sessões' : 'Calendário e horários de agendamento',
        route: '/appointments',
        icon: Icons.event_note_outlined,
      ),
      _SearchableScreen(
        title: 'Financeiro (Resumo)',
        description: 'Entradas, saídas e saldo do caixa B2B',
        route: '/finance/summary',
        icon: Icons.account_balance_wallet_outlined,
      ),
      _SearchableScreen(
        title: 'Financeiro (Métricas)',
        description: 'Evolução de faturamento, gráficos e ranking',
        route: '/finance/metrics',
        icon: Icons.bar_chart_rounded,
      ),
      _SearchableScreen(
        title: 'Configurações',
        description: 'Parâmetros do sistema e perfil',
        route: '/settings',
        icon: Icons.settings_outlined,
      ),

      _SearchableScreen(
        title: loc.isTattoo ? 'Nova Sessão' : 'Novo Agendamento',
        description: loc.isTattoo ? 'Cadastrar uma nova sessão rápida' : 'Cadastrar um novo agendamento rápido',
        route: '/dashboard/new',
        icon: CupertinoIcons.calendar_badge_plus,
      ),
      _SearchableScreen(
        title: loc.haircutCompleted,
        description: loc.haircutCompletedDescription,
        route: '/dashboard/new?retroactive=true',
        icon: CupertinoIcons.check_mark_circled,
      ),
      _SearchableScreen(
        title: 'Nova Despesa',
        description: 'Cadastrar uma saída de caixa',
        route: '/finance/expense/new',
        icon: CupertinoIcons.minus_circle,
      ),
      _SearchableScreen(
        title: 'Novo Cliente',
        description: loc.isTattoo ? 'Cadastrar um cliente no estúdio' : 'Cadastrar um cliente na barbearia',
        route: '/members/new?role=cliente',
        icon: CupertinoIcons.person_add,
      ),

      _SearchableScreen(
        title: loc.newServiceText,
        description: loc.isTattoo ? 'Cadastrar tatuagens e flashes na tabela' : 'Cadastrar cortes e serviços na tabela',
        route: '/members/services/new',
        icon: CupertinoIcons.scissors,
      ),
      _SearchableScreen(
        title: 'Notificações',
        description: 'Histórico de avisos e notificações',
        route: '/notifications',
        icon: CupertinoIcons.bell,
      ),
    ];
  }

  void _onSearchChanged(String query) {
    if (query.isEmpty) {
      setState(() {
        _searchResults = [];
      });
      return;
    }
    final activePlan = ref.read(agendaOsPlanProvider);
    final loc = ref.read(businessLocalizationProvider);
    final results = _getSearchableScreens(loc).where((screen) {
      final titleMatch = screen.title.toLowerCase().contains(query.toLowerCase());
      final descMatch = screen.description.toLowerCase().contains(query.toLowerCase());
      if (!(titleMatch || descMatch)) return false;

      if (activePlan == AgendaOsPlan.appointmentsOnly) {
        final List<dynamic> basicFeatures = ref.read(agendaOsFeaturesProvider)?['basicPlanFeatures'] as List<dynamic>? ?? [
          '/appointments',
          '/plans',
          '/members/directory',
          '/members/services'
        ];
        final isLocked = !basicFeatures.contains(screen.route) &&
            screen.route != '/dashboard/new' &&
            screen.route != '/dashboard/new?retroactive=true' &&
            screen.route != '/settings';
        if (isLocked) return false;
      }
      return true;
    }).toList();

    setState(() {
      _searchResults = results;
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(appConfigProvider);
    final userContextAsync = ref.watch(userContextProvider);

    final planExpired = ref.watch(agendaOsPlanExpiredProvider);
    if (planExpired) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          title: Text(
            'Agenda OS',
            style: GoogleFonts.outfit(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
          automaticallyImplyLeading: false,
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.redAccent.withValues(alpha: 0.1),
                    border: Border.all(
                      color: Colors.redAccent.withValues(alpha: 0.3),
                      width: 2,
                    ),
                  ),
                  child: const Icon(
                    Icons.warning_amber_rounded,
                    size: 64,
                    color: Colors.redAccent,
                  ),
                ),
                const SizedBox(height: 24),
                const Text(
                  'Sua Assinatura Expirou',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'O período de testes gratuito de 7 dias ou a validade do seu plano acabou.\n\nAssine agora o plano Básico ou Premium para continuar utilizando o AgendaOS!',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 14,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 32),
                GestureDetector(
                  onTap: () => context.push('/plans'),
                  child: Container(
                    height: 50,
                    width: 200,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF00F0FF), Color(0xFF7B2FFF)],
                      ),
                      borderRadius: BorderRadius.circular(25),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF00F0FF).withValues(alpha: 0.3),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: const Center(
                      child: Text(
                        "Ver Planos",
                        style: TextStyle(
                          color: Colors.black,
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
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
    }

    // Redireciona explicitamente para o Onboarding caso a conta tenha sido resetada
    if (config.flavor != Flavor.flowos &&
        userContextAsync.hasValue &&
        userContextAsync.value?['organization'] == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) {
          context.go('/onboarding');
        }
      });
    }

    // Monitora o provedor financeiro para garantir que o card esteja carregado
    final financeAsync = ref.watch(financeSummaryProvider);
    final isFinanceLoading = financeAsync.isLoading;
    final activePlan = ref.watch(agendaOsPlanProvider);
    final userContext = userContextAsync.value;
    final organization = userContext?['organization'] as Map<String, dynamic>?;
    final organizationIsFallback = organization?['isFallback'] as bool? ?? false;

    if (_isLoading || isFinanceLoading || !_imagesLoaded) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(
                width: 200, // Largura fixa para a barra
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: const LinearProgressIndicator(
                    minHeight: 6,
                    backgroundColor: Color(0xFF16161C), // Fundo escuro do tema
                    valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF00F0FF)), // Cyan Neon
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'INICIALIZANDO AGENDA OS...',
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

    // Obtendo dados de autenticação reais via Riverpod
    final currentUser = ref.watch(currentUserProvider);
    final emailName = currentUser?.email.split('@').first ?? 'Abir';
    final userName = emailName.isNotEmpty 
        ? emailName[0].toUpperCase() + emailName.substring(1) 
        : 'Abir';
    const userAvatar = 'https://images.unsplash.com/photo-1535713875002-d1d0cf377fde?auto=format&fit=crop&w=150&q=80';

    // Determina o espaçamento com base na largura da tela (Responsividade)
    double padding = 20.0;

    if (screenWidth >= 900) {
      padding = 40.0;
    } else if (screenWidth >= 600) {
      padding = 30.0;
    }

    final bool isWeb = screenWidth >= 900;
    final int crossAxisCount = isWeb ? 2 : 1;
    final double cardHeight = isWeb ? 220.0 : 160.0;

    // Calcula o aspect ratio dinamicamente para fixar a altura do card
    final double gridWidth = screenWidth - (padding * 2);
    final double totalSpacing = (crossAxisCount - 1) * 16.0;
    final double cellWidth = (gridWidth - totalSpacing) / crossAxisCount;
    final double childAspectRatio = cellWidth / cardHeight;

    final loc = ref.watch(businessLocalizationProvider);

    // Lista simplificada com atalhos individuais de Membros e Serviços
    final modules = [
      _ModuleItem(
        title: loc.isTattoo ? 'Artistas' : 'Membros',
        subtitle: loc.teamSubtitle,
        eyebrow: loc.isTattoo ? 'GESTÃO DE ARTISTAS' : 'GESTÃO DE EQUIPE',
        route: '/members/directory',
        isPush: true,
        glowColor: const Color(0xFFA855F7), // Roxo Neon
        coverPath: loc.isTattoo 
            ? 'assets/capas/tattooflow/cover_gerenciar.jpg' 
            : 'assets/capas/barberflow/cover_gerenciar.jpg',
      ),
      _ModuleItem(
        title: loc.isTattoo ? 'Designs' : 'Serviços',
        subtitle: loc.catalogSubtitle,
        eyebrow: loc.isTattoo ? 'CATÁLOGO DE FLASHES' : 'CATÁLOGO DE SERVIÇOS',
        route: '/members/services',
        isPush: true,
        glowColor: const Color(0xFFEC4899), // Rosa/Magenta Neon
        coverPath: loc.isTattoo 
            ? 'assets/capas/tattooflow/cover_portal.jpg' 
            : 'assets/capas/barberflow/cover_portal.jpg',
      ),
      _ModuleItem(
        title: 'Agendamentos',
        subtitle: loc.calendarSubtitle,
        eyebrow: loc.isTattoo ? 'SESSÕES E FLUXO' : 'AGENDA E FLUXO',
        route: '/appointments',
        isPush: true,
        glowColor: const Color(0xFF3B82F6), // Azul Elétrico
        coverPath: loc.isTattoo 
            ? 'assets/capas/tattooflow/cover_agendamentos.jpg' 
            : 'assets/capas/barberflow/cover_agendamentos.jpg',
      ),
      _ModuleItem(
        title: 'Financeiro',
        subtitle: 'Fluxo de caixa B2B',
        eyebrow: 'MÉTRICAS & CAIXA',
        route: '/finance',
        isPush: true,
        glowColor: const Color(0xFF10B981), // Verde Esmeralda
        coverPath: loc.isTattoo 
            ? 'assets/capas/tattooflow/cover_financeiro.jpg' 
            : 'assets/capas/barberflow/cover_financeiro.jpg',
      ),
      _ModuleItem(
        title: 'Site de Agendamento',
        subtitle: 'Portal de agendamento online',
        eyebrow: 'PORTAL CLIENTE',
        route: '/settings/booking-site',
        isPush: true,
        glowColor: const Color(0xFFF59E0B), // Laranja Neon
        coverPath: loc.isTattoo 
            ? 'assets/capas/tattooflow/cover_portal.jpg' 
            : 'assets/capas/barberflow/cover_portal.jpg',
      ),
      _ModuleItem(
        title: 'Planos de Assinatura',
        subtitle: 'Gerenciar plano e limites da sua conta',
        eyebrow: 'ASSINATURA',
        route: '/plans',
        isPush: true,
        glowColor: const Color(0xFF00F0FF), // Turquesa Elétrico
        coverPath: loc.isTattoo 
            ? 'assets/capas/tattooflow/cover_plans.jpg' 
            : 'assets/capas/barberflow/cover_plans.jpg',
      ),
    ];

    final quickActions = [
      _QuickActionItem(
        label: 'Agendar',
        iconAsset: 'assets/icons/agendar.png',
        route: '/dashboard/new',
      ),
      _QuickActionItem(
        label: loc.haircutCompleted,
        iconAsset: loc.isTattoo ? null : 'assets/icons/corte-realizado.png',
        iconData: loc.isTattoo ? Icons.brush_rounded : null,
        route: '/dashboard/new?retroactive=true',
      ),
      _QuickActionItem(
        label: 'Nova Despesa',
        iconAsset: 'assets/icons/nova-despesa.png',
        route: '/finance/expense/new',
      ),
      _QuickActionItem(
        label: 'Novo Cliente',
        iconAsset: 'assets/icons/novo-cliente.png',
        route: '/members/new?role=cliente',
      ),

      _QuickActionItem(
        label: loc.newServiceText,
        iconAsset: loc.isTattoo ? null : 'assets/icons/novo-servico.png',
        iconData: loc.isTattoo ? Icons.palette_outlined : null,
        route: '/members/services/new',
      ),
    ];

    final featuresMap = ref.watch(agendaOsFeaturesProvider);
    final List<dynamic> basicPlanFeatures = featuresMap?['basicPlanFeatures'] as List<dynamic>? ?? [
      '/appointments',
      '/plans',
      '/members/directory',
      '/members/services'
    ];

    final filteredModules = activePlan == AgendaOsPlan.appointmentsOnly
        ? modules.where((m) => basicPlanFeatures.contains(m.route)).toList()
        : modules;

    final filteredQuickActions = activePlan == AgendaOsPlan.appointmentsOnly
        ? quickActions.where((a) => a.route == '/dashboard/new' || a.route == '/dashboard/new?retroactive=true').toList()
        : quickActions;

    Widget buildQuickActionItem(_QuickActionItem action) {
      final featuresMap = ref.read(agendaOsFeaturesProvider);
      final List<dynamic> basicFeatures = featuresMap?['basicPlanFeatures'] as List<dynamic>? ?? [
        '/appointments',
        '/plans',
        '/members/directory',
        '/members/services'
      ];

      bool isActionLocked = false;
      if (activePlan == AgendaOsPlan.appointmentsOnly) {
        if (action.route == '/finance/expense/new') {
          isActionLocked = !basicFeatures.contains('/finance');
        } else if (action.route == '/members/new?role=cliente' || action.route == '/barbers/new') {
          isActionLocked = !basicFeatures.contains('/members/directory');
        } else if (action.route == '/members/services/new') {
          isActionLocked = !basicFeatures.contains('/members/services');
        }
      }

      return GestureDetector(
        onTap: () {
          if (isActionLocked) {
            _showUpgradeDialog(context);
          } else {
            context.push(action.route);
          }
        },
        child: Container(
          width: 152,
          height: 60,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                const Color(0xFF1A1A22).withValues(alpha: 0.8),
                const Color(0xFF101014).withValues(alpha: 0.95),
              ],
            ),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isActionLocked
                  ? Colors.redAccent.withValues(alpha: 0.12)
                  : const Color(0xFF00F0FF).withValues(alpha: 0.15),
              width: 1.0,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.25),
                blurRadius: 8,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 10.0, sigmaY: 10.0),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12.0),
                child: Row(
                  children: [
                    // Ícone com background sutil
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: isActionLocked
                            ? Colors.redAccent.withValues(alpha: 0.08)
                            : const Color(0xFF00F0FF).withValues(alpha: 0.08),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: isActionLocked
                              ? Colors.redAccent.withValues(alpha: 0.18)
                              : const Color(0xFF00F0FF).withValues(alpha: 0.18),
                          width: 1,
                        ),
                      ),
                      child: Center(
                        child: Opacity(
                          opacity: isActionLocked ? 0.4 : 1.0,
                          child: action.iconAsset != null
                              ? Image.asset(
                                  action.iconAsset!,
                                  width: 18,
                                  height: 18,
                                  fit: BoxFit.contain,
                                )
                              : Icon(
                                  action.iconData ?? Icons.help_outline,
                                  size: 18,
                                  color: const Color(0xFF00F0FF),
                                ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    // Rótulo da ação
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Expanded(
                                child: Text(
                                  action.label,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.inter(
                                    color: isActionLocked
                                        ? Colors.white.withValues(alpha: 0.4)
                                        : Colors.white.withValues(alpha: 0.85),
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.bold,
                                    height: 1.1,
                                  ),
                                ),
                              ),
                              if (isActionLocked) ...[
                                const SizedBox(width: 4),
                                Icon(
                                  CupertinoIcons.lock_fill,
                                  size: 11,
                                  color: Colors.redAccent.withValues(alpha: 0.7),
                                ),
                              ],
                            ],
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
    }

    return Scaffold(
      backgroundColor: Colors.transparent, // Fundo transparente para revelar o FlowBackground do BarberFlow
      body: Stack(
        children: [
          // 1. Efeito de grade digital
          Positioned.fill(
            child: CustomPaint(
              painter: _TechGridPainter(),
            ),
          ),
          // 2. Luzes turquesa de fundo para profundidade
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
          // 3. Conteúdo Principal Rolável
          CustomScrollView(
              physics: const BouncingScrollPhysics(),
              slivers: [
                SliverToBoxAdapter(
                  child: FlowCommandCenterHeader(
                    title: 'Agenda OS',
                    subtitleWidget: LayoutBuilder(
                      builder: (context, constraints) {
                        return GestureDetector(
                          onTap: () => context.push('/plans'),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: activePlan == AgendaOsPlan.appointmentsOnly 
                                  ? const Color(0xFFA855F7).withValues(alpha: 0.15) 
                                  : const Color(0xFF10B981).withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: activePlan == AgendaOsPlan.appointmentsOnly 
                                    ? const Color(0xFFA855F7).withValues(alpha: 0.3) 
                                    : const Color(0xFF10B981).withValues(alpha: 0.3),
                                width: 1.0,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  activePlan == AgendaOsPlan.appointmentsOnly 
                                      ? CupertinoIcons.lock 
                                      : CupertinoIcons.checkmark_shield,
                                  size: 11,
                                  color: activePlan == AgendaOsPlan.appointmentsOnly 
                                      ? const Color(0xFFA855F7) 
                                      : const Color(0xFF10B981),
                                ),
                                const SizedBox(width: 6),
                                ConstrainedBox(
                                  constraints: BoxConstraints(
                                    maxWidth: (constraints.maxWidth - 50).clamp(0.0, double.infinity),
                                  ),
                                  child: Text(
                                    activePlan == AgendaOsPlan.appointmentsOnly 
                                        ? 'Plano Básico' 
                                        : 'Plano Premium',
                                    style: GoogleFonts.inter(
                                      color: Colors.white,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                    maxLines: 1,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Icon(
                                  CupertinoIcons.chevron_right,
                                  size: 9,
                                  color: Colors.white.withValues(alpha: 0.7),
                                ),
                              ],
                            ),
                          ),
                        );
                      }
                    ),
                  ),
                ),
                if (organizationIsFallback)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: padding, vertical: 12),
                      child: _buildCreateWorkspaceBanner(context),
                    ),
                  ),

                if (activePlan != AgendaOsPlan.appointmentsOnly)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: padding, vertical: 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                        // Row 2: Campo de Busca pílula e Botão de Filtro à direita
                        Row(
                          children: [
                            Expanded(
                              child: Container(
                                height: 50,
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.08), // Fundo escuro translúcido
                                  borderRadius: BorderRadius.circular(25),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.08),
                                    width: 1.0,
                                  ),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.only(left: 16.0, right: 6.0),
                                  child: Row(
                                    children: [
                                      Icon(
                                        CupertinoIcons.search,
                                        color: Colors.white.withValues(alpha: 0.55),
                                        size: 18,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: TextField(
                                          controller: _searchController,
                                          onChanged: _onSearchChanged,
                                          textAlignVertical: TextAlignVertical.center,
                                          style: GoogleFonts.inter(
                                            color: Colors.white, // Texto digitado branco
                                            fontSize: 14,
                                          ),
                                          decoration: InputDecoration(
                                            hintText: 'Buscar serviços, profissionais...',
                                            hintStyle: GoogleFonts.inter(
                                              color: Colors.white.withValues(alpha: 0.35), // Hint claro
                                              fontSize: 14,
                                            ),
                                            border: InputBorder.none,
                                            enabledBorder: InputBorder.none,
                                            focusedBorder: InputBorder.none,
                                            errorBorder: InputBorder.none,
                                            disabledBorder: InputBorder.none,
                                            isDense: true,
                                            contentPadding: EdgeInsets.zero,
                                          ),
                                        ),
                                      ),
                                      if (_searchController.text.isNotEmpty)
                                        GestureDetector(
                                          onTap: () {
                                            _searchController.clear();
                                            _onSearchChanged('');
                                          },
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(horizontal: 8.0),
                                            child: Icon(
                                              CupertinoIcons.clear_circled_solid,
                                              color: Colors.white.withValues(alpha: 0.4),
                                              size: 16,
                                            ),
                                          ),
                                        ),
                                      // Botão Search interno translúcido escuro
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                                        decoration: BoxDecoration(
                                          color: Colors.white.withValues(alpha: 0.12),
                                          borderRadius: BorderRadius.circular(20),
                                        ),
                                        child: Text(
                                          'Buscar',
                                          style: GoogleFonts.inter(
                                            color: Colors.white, // Texto branco
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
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
                        // Overlay de resultados de pesquisa (exibido internamente no painel)
                        if (_searchResults.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Container(
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.15),
                                width: 1.0,
                              ),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(20),
                              child: BackdropFilter(
                                filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                                child: ListView.separated(
                                  shrinkWrap: true,
                                  physics: const NeverScrollableScrollPhysics(),
                                  padding: const EdgeInsets.all(8.0),
                                  itemCount: _searchResults.length,
                                  separatorBuilder: (context, index) => Divider(
                                    color: Colors.white.withValues(alpha: 0.08),
                                    height: 1,
                                    indent: 12,
                                    endIndent: 12,
                                  ),
                                  itemBuilder: (context, index) {
                                    final screen = _searchResults[index];
                                    return ListTile(
                                      leading: Container(
                                        padding: const EdgeInsets.all(8),
                                        decoration: BoxDecoration(
                                          color: Colors.white.withValues(alpha: 0.1),
                                          borderRadius: BorderRadius.circular(10),
                                        ),
                                        child: Icon(
                                          screen.icon,
                                          color: Colors.white,
                                          size: 18,
                                        ),
                                      ),
                                      title: Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              screen.title,
                                              style: GoogleFonts.inter(
                                                color: Colors.white,
                                                fontSize: 14,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                          if (activePlan == AgendaOsPlan.appointmentsOnly &&
                                              screen.route != '/appointments' &&
                                              screen.route != '/dashboard/new' &&
                                              screen.route != '/dashboard/new?retroactive=true' &&
                                              screen.route != '/plans')
                                            Icon(
                                              CupertinoIcons.lock_fill,
                                              size: 14,
                                              color: Colors.white.withValues(alpha: 0.4),
                                            ),
                                        ],
                                      ),
                                      subtitle: Text(
                                        screen.description,
                                        style: GoogleFonts.inter(
                                          color: Colors.white.withValues(alpha: 0.6),
                                          fontSize: 11,
                                        ),
                                      ),
                                      onTap: () {
                                        _searchController.clear();
                                        _onSearchChanged('');
                                        
                                        final isScreenLocked = activePlan == AgendaOsPlan.appointmentsOnly &&
                                            screen.route != '/appointments' &&
                                            screen.route != '/dashboard/new' &&
                                            screen.route != '/dashboard/new?retroactive=true' &&
                                            screen.route != '/plans';
                                        if (isScreenLocked) {
                                          _showUpgradeDialog(context);
                                        } else {
                                          if (screen.onTap != null) {
                                            screen.onTap!(ref);
                                          }
                                          context.push(screen.route);
                                        }
                                      },
                                    );
                                  },
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                if (activePlan != AgendaOsPlan.appointmentsOnly)
                  // Carrossel Promocional de Banners (Afastado do cabeçalho)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 24.0, bottom: 28.0),
                      child: const BarberPromoCarousel(),
                    ),
                  ),
                // Módulos Corporativos de Layout Grid (1 coluna no mobile, 2 colunas na web)
                SliverPadding(
                  padding: EdgeInsets.only(
                    left: padding,
                    right: padding,
                    top: 28.0,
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
                        final mod = filteredModules[index];
                         final isLocked = activePlan == AgendaOsPlan.appointmentsOnly &&
                             !basicPlanFeatures.contains(mod.route);

                        return ClipRRect(
                          borderRadius: BorderRadius.circular(24),
                          child: BackdropFilter(
                            filter: ImageFilter.blur(sigmaX: 12.0, sigmaY: 12.0),
                            child: Opacity(
                              opacity: isLocked ? 0.75 : 1.0,
                              child: Container(
                                decoration: BoxDecoration(
                                color: const Color(0xFF16161C).withValues(alpha: 0.85), // Fundo preto escuro igual ao Available Balance (com opacidade para blur)
                                borderRadius: BorderRadius.circular(24),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.06), // Borda cinza suave igual ao card de saldo
                                  width: 1.0,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.2), // Sombra escura igual ao card de saldo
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
                                                Colors.black.withValues(alpha: 0.55), // Imagem nítida mas não ofuscante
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
                                  // InkWell interativo
                                  Positioned.fill(
                                    child: Material(
                                      color: Colors.transparent,
                                      child: InkWell(
                                        onTap: () {
                                          if (isLocked) {
                                            _showUpgradeDialog(context);
                                          } else {
                                            if (mod.isPush) {
                                              context.push(mod.route);
                                            } else {
                                              context.go(mod.route);
                                            }
                                          }
                                        },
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
                                                      isLocked ? '${mod.eyebrow} 🔒' : mod.eyebrow,
                                                      style: GoogleFonts.inter(
                                                        color: isLocked ? Colors.white.withValues(alpha: 0.4) : mod.glowColor,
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
                                                        fontSize: isWeb ? 22 : 20, // ligeiramente maior na web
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
                                                  color: isLocked 
                                                      ? Colors.white.withValues(alpha: 0.05) 
                                                      : mod.glowColor.withValues(alpha: 0.1),
                                                  border: Border.all(
                                                    color: isLocked 
                                                        ? Colors.white.withValues(alpha: 0.15) 
                                                        : mod.glowColor.withValues(alpha: 0.15),
                                                    width: 1,
                                                  ),
                                                ),
                                                child: Icon(
                                                  isLocked ? CupertinoIcons.lock_fill : Icons.chevron_right_rounded,
                                                  color: isLocked ? Colors.white.withValues(alpha: 0.5) : mod.glowColor,
                                                  size: isLocked ? 16 : 20,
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
                      childCount: filteredModules.length,
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  void _showUpgradeDialog(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) {
        return ClipRRect(
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(28),
            topRight: Radius.circular(28),
          ),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 16.0, sigmaY: 16.0),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
              decoration: BoxDecoration(
                color: const Color(0xFF16161C).withValues(alpha: 0.95),
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(28),
                  topRight: Radius.circular(28),
                ),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.08),
                  width: 1.0,
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: const Color(0xFFA855F7).withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: const Color(0xFFA855F7).withValues(alpha: 0.3),
                        width: 1.5,
                      ),
                    ),
                    child: const Icon(
                      Icons.star_rounded,
                      color: Color(0xFFA855F7),
                      size: 32,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Funcionalidade Premium',
                    style: GoogleFonts.inter(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Você está no Plano Básico (Apenas Agendamentos). Faça upgrade para o Plano Premium para ter acesso completo a membros, serviços, financeiro e configurações.',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.inter(
                      color: Colors.white.withValues(alpha: 0.7),
                      fontSize: 14,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 28),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFA855F7),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(25),
                        ),
                        elevation: 0,
                      ),
                      onPressed: () {
                        Navigator.pop(context);
                        context.push('/plans');
                      },
                      child: Text(
                        'Ver Planos & Upgrade',
                        style: GoogleFonts.inter(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(
                      'Voltar',
                      style: GoogleFonts.inter(
                        color: Colors.white.withValues(alpha: 0.5),
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildCreateWorkspaceBanner(BuildContext context) {
    final loc = ref.read(businessLocalizationProvider);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF1E1B4B), // Roxo profundo
            Color(0xFF0F172A), // Slate escuro
          ],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFF00F0FF).withValues(alpha: 0.35),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF00F0FF).withValues(alpha: 0.1),
            blurRadius: 15,
            spreadRadius: 2,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFF00F0FF).withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  CupertinoIcons.building_2_fill,
                  color: Color(0xFF00F0FF),
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Empresa de Demonstração',
                  style: GoogleFonts.inter(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Você está conectado à ${loc.isTattoo ? "página compartilhada" : "barbearia compartilhada"} de testes. Crie seu próprio espaço de trabalho para gerenciar seus próprios ${loc.isTattoo ? "tatuadores" : "barbeiros"}, serviços e agendamentos de forma isolada.',
            style: GoogleFonts.inter(
              color: Colors.white.withValues(alpha: 0.75),
              fontSize: 12,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 18),
          ElevatedButton(
            onPressed: () => _showCreateWorkspaceDialog(context),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF00F0FF),
              foregroundColor: const Color(0xFF0B0C10),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              elevation: 0,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  loc.isTattoo ? 'Criar Meu Estúdio' : 'Criar Minha Barbearia',
                  style: GoogleFonts.inter(
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(CupertinoIcons.arrow_right, size: 14),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showCreateWorkspaceDialog(BuildContext context) {
    final loc = ref.read(businessLocalizationProvider);
    final textController = TextEditingController();
    final formKey = GlobalKey<FormState>();
    bool isDialogLoading = false;

    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return Dialog(
              backgroundColor: const Color(0xFF16161C),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: const BorderSide(color: Colors.white12),
              ),
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        loc.isTattoo ? 'Criar Novo Estúdio' : 'Criar Nova Barbearia',
                        style: GoogleFonts.inter(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Dê um nome para o seu espaço de trabalho. Ele será criado exclusivamente para você.',
                        style: GoogleFonts.inter(
                          color: Colors.white54,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 20),
                      TextFormField(
                        controller: textController,
                        style: const TextStyle(color: Colors.white, fontSize: 14),
                        decoration: InputDecoration(
                          hintText: loc.isTattoo ? 'Ex: Estúdio Ink Art' : 'Ex: Barbearia Imperial',
                          hintStyle: const TextStyle(color: Colors.white30),
                          filled: true,
                          fillColor: Colors.black26,
                          prefixIcon: const Icon(CupertinoIcons.building_2_fill, color: Color(0xFF00F0FF), size: 18),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.05)),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(color: Color(0xFF00F0FF)),
                          ),
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Por favor, insira o nome.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 24),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton(
                            onPressed: isDialogLoading ? null : () => Navigator.pop(context),
                            child: const Text(
                              'Cancelar',
                              style: TextStyle(color: Colors.white54),
                            ),
                          ),
                          const SizedBox(width: 12),
                          ElevatedButton(
                            onPressed: isDialogLoading
                                ? null
                                : () async {
                                    if (formKey.currentState!.validate()) {
                                      setDialogState(() => isDialogLoading = true);
                                      try {
                                        final convex = ref.read(convexClientProvider);
                                        await convex.mutation('api:createOrganization', <String, dynamic>{
                                          'name': textController.text.trim(),
                                          'businessType': loc.businessType,
                                        });
                                        if (context.mounted) {
                                          Navigator.pop(context);
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            SnackBar(
                                              content: Text(loc.isTattoo ? 'Estúdio criado com sucesso!' : 'Barbearia criada com sucesso!'),
                                              backgroundColor: Colors.green,
                                            ),
                                          );
                                        }
                                        ref.invalidate(userContextProvider);
                                      } catch (e) {
                                        if (context.mounted) {
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            SnackBar(
                                              content: Text('Erro ao criar ${loc.isTattoo ? "estúdio" : "barbearia"}: $e'),
                                              backgroundColor: Colors.redAccent,
                                            ),
                                          );
                                        }
                                      } finally {
                                        setDialogState(() => isDialogLoading = false);
                                      }
                                    }
                                  },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF00F0FF),
                              foregroundColor: const Color(0xFF0B0C10),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            child: isDialogLoading
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Color(0xFF0B0C10),
                                    ),
                                  )
                                : const Text('Criar', style: TextStyle(fontWeight: FontWeight.bold)),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

/// Representa uma tela pesquisável no autocompletar
class _SearchableScreen {
  final String title;
  final String description;
  final String route;
  final IconData icon;
  final void Function(WidgetRef ref)? onTap;

  _SearchableScreen({
    required this.title,
    required this.description,
    required this.route,
    required this.icon,
    this.onTap,
  });
}

class _QuickActionItem {
  final String label;
  final String? iconAsset;
  final IconData? iconData;
  final String route;

  _QuickActionItem({
    required this.label,
    this.iconAsset,
    this.iconData,
    required this.route,
  });
}

/// Mapeamento de propriedades de cada card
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

/// Desenha uma grade cibernética sutil de fundo para a estética Tech/Cyber
class _TechGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF007788).withValues(alpha: 0.04)
      ..strokeWidth = 1.0;

    const double step = 45.0;

    // Linhas verticais
    for (double x = 0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }

    // Linhas horizontais
    for (double y = 0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
