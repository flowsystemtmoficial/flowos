import 'dart:ui';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/auth/auth_service.dart';
import 'widgets/barber_promo_carousel.dart';
// Import do provider do financeiro para mudar a aba caso o usuário pesquise pelas métricas
import '../../finance/data/finance_service.dart';
import 'agenda_os_plans_provider.dart';

class CommandCenterScreen extends ConsumerStatefulWidget {
  const CommandCenterScreen({super.key});

  @override
  ConsumerState<CommandCenterScreen> createState() => _CommandCenterScreenState();
}

class _CommandCenterScreenState extends ConsumerState<CommandCenterScreen> {
  final TextEditingController _searchController = TextEditingController();
  List<_SearchableScreen> _searchResults = [];
  bool _isLoading = true;
  bool _imagesLoaded = false;

  @override
  void initState() {
    super.initState();
    // Atrasar a renderização dos blurs pesados para garantir uma transição de tela suave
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
      // Pré-carrega todas as imagens pesadas antes de mostrar a tela
      await Future.wait([
        precacheImage(const AssetImage('assets/capas/barberflow/cover_gerenciar.jpg'), context),
        precacheImage(const AssetImage('assets/capas/barberflow/cover_portal.jpg'), context),
        precacheImage(const AssetImage('assets/capas/barberflow/cover_agendamentos.jpg'), context),
        precacheImage(const AssetImage('assets/capas/barberflow/cover_financeiro.jpg'), context),
        precacheImage(const AssetImage('assets/capas/barberflow/cover_configuracoes.jpg'), context),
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
  late final List<_SearchableScreen> _searchableScreens = [
    _SearchableScreen(
      title: 'Membros (Equipe)',
      description: 'Gerenciamento de barbeiros e membros da equipe',
      route: '/members/directory',
      icon: CupertinoIcons.group,
    ),
    _SearchableScreen(
      title: 'Serviços',
      description: 'Catálogo de cortes, preços e tempos de atendimento',
      route: '/members/services',
      icon: CupertinoIcons.scissors,
    ),
    _SearchableScreen(
      title: 'Agendamentos',
      description: 'Calendário e horários de agendamento',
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
      title: 'Novo Agendamento',
      description: 'Cadastrar um novo agendamento rápido',
      route: '/dashboard/new',
      icon: CupertinoIcons.calendar_badge_plus,
    ),
    _SearchableScreen(
      title: 'Corte Realizado',
      description: 'Registrar um atendimento retroativo',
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
      description: 'Cadastrar um cliente na barbearia',
      route: '/members/new?role=cliente',
      icon: CupertinoIcons.person_add,
    ),
    _SearchableScreen(
      title: 'Novo Barbeiro',
      description: 'Cadastrar um novo membro na equipe',
      route: '/barbers/new',
      icon: CupertinoIcons.person_badge_plus,
    ),
    _SearchableScreen(
      title: 'Novo Serviço',
      description: 'Cadastrar cortes e serviços na tabela',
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

  void _onSearchChanged(String query) {
    if (query.isEmpty) {
      setState(() {
        _searchResults = [];
      });
      return;
    }
    final activePlan = ref.read(agendaOsPlanProvider);
    final results = _searchableScreens.where((screen) {
      final titleMatch = screen.title.toLowerCase().contains(query.toLowerCase());
      final descMatch = screen.description.toLowerCase().contains(query.toLowerCase());
      if (!(titleMatch || descMatch)) return false;

      // Se no Plano Básico, esconde as telas restritas do resultado da busca
      if (activePlan == AgendaOsPlan.appointmentsOnly) {
        final isLocked = screen.route != '/appointments' &&
            screen.route != '/dashboard/new' &&
            screen.route != '/dashboard/new?retroactive=true' &&
            screen.route != '/plans' &&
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
    // Monitora o provedor financeiro para garantir que o card esteja carregado
    final financeAsync = ref.watch(financeSummaryProvider);
    final isFinanceLoading = financeAsync.isLoading;
    final activePlan = ref.watch(agendaOsPlanProvider);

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
                'Inicializando Command Center...',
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

    // Lista simplificada com atalhos individuais de Membros e Serviços
    final modules = [
      _ModuleItem(
        title: 'Membros',
        subtitle: 'Equipe e profissionais',
        eyebrow: 'GESTÃO DE EQUIPE',
        route: '/members/directory',
        isPush: true,
        glowColor: const Color(0xFFA855F7), // Roxo Neon
        coverPath: 'assets/capas/barberflow/cover_gerenciar.jpg',
      ),
      _ModuleItem(
        title: 'Serviços',
        subtitle: 'Catálogo de cortes e preços',
        eyebrow: 'CATÁLOGO DE SERVIÇOS',
        route: '/members/services',
        isPush: true,
        glowColor: const Color(0xFFEC4899), // Rosa/Magenta Neon
        coverPath: 'assets/capas/barberflow/cover_portal.jpg',
      ),
      _ModuleItem(
        title: 'Agendamentos',
        subtitle: 'Calendário de horários',
        eyebrow: 'AGENDA E FLUXO',
        route: '/appointments',
        isPush: true,
        glowColor: const Color(0xFF3B82F6), // Azul Elétrico
        coverPath: 'assets/capas/barberflow/cover_agendamentos.jpg',
      ),
      _ModuleItem(
        title: 'Financeiro',
        subtitle: 'Fluxo de caixa B2B',
        eyebrow: 'MÉTRICAS & CAIXA',
        route: '/finance',
        isPush: true,
        glowColor: const Color(0xFF10B981), // Verde Esmeralda
        coverPath: 'assets/capas/barberflow/cover_financeiro.jpg',
      ),

      _ModuleItem(
        title: 'Planos de Assinatura',
        subtitle: 'Gerenciar plano e limites da sua conta',
        eyebrow: 'ASSINATURA',
        route: '/plans',
        isPush: true,
        glowColor: const Color(0xFF00F0FF), // Turquesa Elétrico
        coverPath: 'assets/capas/barberflow/cover_portal.jpg',
      ),
    ];

    final quickActions = [
      _QuickActionItem(
        label: 'Agendar',
        iconAsset: 'assets/icons/agendar.png',
        route: '/dashboard/new',
      ),
      _QuickActionItem(
        label: 'Corte Realizado',
        iconAsset: 'assets/icons/corte-realizado.png',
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
        label: 'Novo Barbeiro',
        iconAsset: 'assets/icons/novo-barbeiro.png',
        route: '/barbers/new',
      ),
      _QuickActionItem(
        label: 'Novo Serviço',
        iconAsset: 'assets/icons/novo-servico.png',
        route: '/members/services/new',
      ),
    ];

    final filteredModules = activePlan == AgendaOsPlan.appointmentsOnly
        ? modules.where((m) => m.route == '/appointments' || m.route == '/plans').toList()
        : modules;

    final filteredQuickActions = activePlan == AgendaOsPlan.appointmentsOnly
        ? quickActions.where((a) => a.route == '/dashboard/new' || a.route == '/dashboard/new?retroactive=true').toList()
        : quickActions;

    Widget buildQuickActionItem(_QuickActionItem action) {
      final isActionLocked = activePlan == AgendaOsPlan.appointmentsOnly &&
          action.route != '/dashboard/new' &&
          action.route != '/dashboard/new?retroactive=true';

      return GestureDetector(
        onTap: () {
          if (isActionLocked) {
            _showUpgradeDialog(context);
          } else {
            context.push(action.route);
          }
        },
        child: SizedBox(
          width: 75,
          child: Column(
            children: [
              // Botão Circular Premium com glow sutil
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.04),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isActionLocked 
                        ? Colors.redAccent.withValues(alpha: 0.1) 
                        : const Color(0xFF007788).withValues(alpha: 0.2),
                    width: 1.0,
                  ),
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Opacity(
                      opacity: isActionLocked ? 0.35 : 1.0,
                      child: Image.asset(
                        action.iconAsset,
                        width: 26,
                        height: 26,
                        fit: BoxFit.contain,
                      ),
                    ),
                    if (isActionLocked)
                      Positioned(
                        right: 4,
                        bottom: 4,
                        child: Container(
                          padding: const EdgeInsets.all(2),
                          decoration: const BoxDecoration(
                            color: Color(0xFF16161C),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            CupertinoIcons.lock_fill,
                            size: 10,
                            color: Colors.white70,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              // Rótulo da ação centralizado
              Text(
                action.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(
                  color: isActionLocked 
                      ? Colors.white.withValues(alpha: 0.4) 
                      : Colors.white.withValues(alpha: 0.8),
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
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
                // Painel Roxo Superior Envolvente (Estilo Cabeçalho do Print de Referência)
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
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Row 1: Avatar, Boas Vindas, Favorito e Sino de Notificação
                        Row(
                          children: [
                            // Avatar circular com borda translúcida
                            Container(
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(color: Colors.white.withValues(alpha: 0.2), width: 1.5),
                                image: DecorationImage(
                                  image: NetworkImage(userAvatar),
                                  fit: BoxFit.cover,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            // Textos de Saudação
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
                                  'Bom dia',
                                  style: GoogleFonts.inter(
                                    fontSize: 19,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                GestureDetector(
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
                                        Text(
                                          activePlan == AgendaOsPlan.appointmentsOnly 
                                              ? 'Plano Básico (Agendamentos)' 
                                              : 'Plano Premium (Acesso Total)',
                                          style: GoogleFonts.inter(
                                            color: Colors.white,
                                            fontSize: 10,
                                            fontWeight: FontWeight.w600,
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
                                ),
                              ],
                            ),
                            const Spacer(),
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
                                      // Notificações
                                      GestureDetector(
                                        onTap: () => context.push('/notifications'),
                                        child: Container(
                                          padding: const EdgeInsets.all(8),
                                          decoration: const BoxDecoration(shape: BoxShape.circle),
                                          child: Stack(
                                            clipBehavior: Clip.none,
                                            children: [
                                              const Icon(
                                                Icons.notifications_none_rounded,
                                                color: Colors.white,
                                                size: 20,
                                              ),
                                              Positioned(
                                                right: -2,
                                                top: -2,
                                                child: Container(
                                                  width: 6,
                                                  height: 6,
                                                  decoration: const BoxDecoration(
                                                    color: Colors.redAccent,
                                                    shape: BoxShape.circle,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 2),
                                      // Configurações
                                      GestureDetector(
                                        onTap: () => context.push('/settings'),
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
                                      // Logout
                                      GestureDetector(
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
                        
                        const SizedBox(height: 24),
                        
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
                // Carrossel Promocional de Banners (Afastado do cabeçalho)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 24.0, bottom: 28.0),
                    child: const BarberPromoCarousel(),
                  ),
                ),
                // Seção de Ações Rápidas (Estilo horizontal de ícones circulares, movido para o topo dos links)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.only(
                      left: padding,
                      right: padding,
                      top: 12.0,
                      bottom: 24.0,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'AÇÕES RÁPIDAS',
                          style: TextStyle(
                            color: Color(0xFF00F0FF),
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 2.0,
                          ),
                        ),
                        const SizedBox(height: 18),
                        isWeb
                            ? Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: filteredQuickActions.map((action) => buildQuickActionItem(action)).toList(),
                              )
                            : SizedBox(
                                height: 95,
                                child: ListView.builder(
                                  scrollDirection: Axis.horizontal,
                                  physics: const BouncingScrollPhysics(),
                                  itemCount: filteredQuickActions.length,
                                  itemBuilder: (context, index) {
                                    final action = filteredQuickActions[index];
                                    return Padding(
                                      padding: const EdgeInsets.only(right: 18.0),
                                      child: buildQuickActionItem(action),
                                    );
                                  },
                                ),
                              ),
                      ],
                    ),
                  ),
                ),
                // Módulos Corporativos de Layout Grid (1 coluna no mobile, 2 colunas na web)
                SliverPadding(
                  padding: EdgeInsets.only(
                    left: padding,
                    right: padding,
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
                            mod.route != '/appointments' &&
                            mod.route != '/plans';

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
  final String iconAsset;
  final String route;

  _QuickActionItem({
    required this.label,
    required this.iconAsset,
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
