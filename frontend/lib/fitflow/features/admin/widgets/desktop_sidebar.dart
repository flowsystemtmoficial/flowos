import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/widgets/touch_scale_effect.dart';
import '../../../core/auth/auth_provider.dart';
import '../../../core/auth/admin_access.dart';
import '../../../core/config/client_config.dart';
import '../events_sales_page.dart';
import '../sponsors_sales_page.dart';
import '../store_sales_page.dart';
import '../fitflow_platform_plan_provider.dart';
import 'package:flow_os/core/screens/screen_access.dart';

class DesktopSidebar extends ConsumerStatefulWidget {
  final String currentPath;
  final Map<String, dynamic>? user;
  final FitflowPlatformPlanInfo planInfo;
  final bool eventsEnabled;
  final bool storeEnabled;
  final bool sponsorsEnabled;
  final VoidCallback? onOpenAddMenu;

  const DesktopSidebar({
    super.key,
    required this.currentPath,
    required this.user,
    required this.planInfo,
    this.eventsEnabled = false,
    this.storeEnabled = false,
    this.sponsorsEnabled = false,
    this.onOpenAddMenu,
  });

  @override
  ConsumerState<DesktopSidebar> createState() => _DesktopSidebarState();
}

class _DesktopSidebarState extends ConsumerState<DesktopSidebar> {
  bool _gestaoExpanded = false;
  bool _operacaoExpanded = false;

  bool _isRouteActive(String route, {bool exact = false}) {
    if (exact) {
      return widget.currentPath == route;
    }
    return widget.currentPath.startsWith(route);
  }

  void _navigateTo(BuildContext context, String route, {String? moduleId}) {
    if (moduleId == 'events' && !widget.eventsEnabled) {
      EventsSalesPage.show(context);
      return;
    }
    if (moduleId == 'store' && !widget.storeEnabled) {
      StoreSalesPage.show(context);
      return;
    }
    if (moduleId == 'sponsors' && !widget.sponsorsEnabled) {
      SponsorsSalesPage.show(context);
      return;
    }
    context.go(route);
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.user;
    final isInstructor = isInstructorUser(user);
    final allowed = ref.watch(screenGateProvider);
    final isPro = widget.planInfo.isPremium;

    final userName = user?['name']?.toString() ?? 'Administrador';
    final userRole = isInstructor ? 'Instrutor' : (user?['role']?.toString().toUpperCase() ?? 'ADMIN');
    final initials = userName.trim().isNotEmpty
        ? userName.trim().split(' ').map((e) => e.isNotEmpty ? e[0] : '').take(2).join().toUpperCase()
        : 'FF';

    final isGestaoActive = _isRouteActive('/admin/painel/gestao') ||
        _isRouteActive('/admin/gestao') ||
        _isRouteActive('/admin/academia/membros') ||
        _isRouteActive('/admin/academia/turmas') ||
        _isRouteActive('/admin/academia/eventos') ||
        _isRouteActive('/admin/academia/loja') ||
        _isRouteActive('/admin/academia/patrocinadores') ||
        _isRouteActive('/admin/academia/tutoriais');

    return Container(
      width: 260,
      decoration: BoxDecoration(
        color: const Color(0xFF0A0B0E),
        border: Border(
          right: BorderSide(
            color: Colors.white.withValues(alpha: 0.06),
            width: 1.0,
          ),
        ),
      ),
      child: SafeArea(
        child: Column(
          children: [
            // Top Header com Logo e Marca
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 20, 18, 14),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: ClientConfig.primaryColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: ClientConfig.primaryColor.withValues(alpha: 0.25),
                        width: 1,
                      ),
                    ),
                    padding: const EdgeInsets.all(6),
                    child: Image.asset(
                      'assets/images/logo-atualizada.png',
                      fit: BoxFit.contain,
                      errorBuilder: (context, error, stackTrace) => Icon(
                        Icons.fitness_center_rounded,
                        color: ClientConfig.primaryColor,
                        size: 20,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          ClientConfig.appName.toUpperCase(),
                          style: GoogleFonts.outfit(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.5,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 1),
                        Text(
                          'CENTRAL DE COMANDO',
                          style: GoogleFonts.inter(
                            color: ClientConfig.primaryColor,
                            fontSize: 8.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.0,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Badge do Plano
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: (isPro ? const Color(0xFF10B981) : ClientConfig.primaryColor)
                      .withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: (isPro ? const Color(0xFF10B981) : ClientConfig.primaryColor)
                        .withValues(alpha: 0.25),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      isPro ? CupertinoIcons.checkmark_seal_fill : CupertinoIcons.shield,
                      color: isPro ? const Color(0xFF10B981) : ClientConfig.primaryColor,
                      size: 13,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        widget.planInfo.label.toUpperCase(),
                        style: GoogleFonts.inter(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.5,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 10),

            // Botão Ação Rápida "+ Criar" (se permitido)
            if (!isInstructor && canWriteAdminModule(user, 'members') && widget.onOpenAddMenu != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
                child: TouchScaleEffect(
                  onTap: widget.onOpenAddMenu,
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          ClientConfig.primaryColor.withValues(alpha: 0.95),
                          ClientConfig.primaryColor.withValues(alpha: 0.75),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(10),
                      boxShadow: [
                        BoxShadow(
                          color: ClientConfig.primaryColor.withValues(alpha: 0.25),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.add_rounded, color: Colors.white, size: 16),
                        const SizedBox(width: 6),
                        Text(
                          'Novo Registro',
                          style: GoogleFonts.inter(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

            const SizedBox(height: 6),

            // Lista Rolável de Links da Sidebar
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                physics: const BouncingScrollPhysics(),
                children: [
                  // --- SEÇÃO CENTRAL ---
                  _buildSectionHeader('CENTRAL'),
                  if (allowed('/admin/painel')) _buildNavItem(
                    label: 'Início / Painel',
                    icon: CupertinoIcons.square_grid_2x2,
                    isActive: _isRouteActive('/admin/painel', exact: true),
                    onTap: () => _navigateTo(context, '/admin/painel'),
                  ),
                  if (allowed('/admin/painel/evolucao')) _buildNavItem(
                    label: 'Minha Evolução',
                    icon: CupertinoIcons.graph_circle_fill,
                    isActive: _isRouteActive('/admin/painel/evolucao'),
                    badgeText: 'CRESCIMENTO',
                    onTap: () => _navigateTo(context, '/admin/painel/evolucao'),
                  ),
                  if (allowed('/admin/painel/mentor')) _buildNavItem(
                    label: 'Mentor IA',
                    icon: CupertinoIcons.sparkles,
                    isActive: _isRouteActive('/admin/painel/mentor'),
                    badgeText: 'EXPERT',
                    onTap: () => _navigateTo(context, '/admin/painel/mentor'),
                  ),
                  if (allowed('/admin/painel/memoria')) _buildNavItem(
                    label: 'Memória da IA',
                    icon: Icons.memory_rounded,
                    isActive: _isRouteActive('/admin/painel/memoria'),
                    badgeText: 'IA',
                    onTap: () => _navigateTo(context, '/admin/painel/memoria'),
                  ),

                  const SizedBox(height: 12),

                  // --- SEÇÃO GESTÃO (COM SUBITENS) ---
                  _buildSectionHeader('GESTÃO'),
                  if (allowed('/admin/painel/gestao')) _buildNavItem(
                    label: 'Gestão',
                    icon: CupertinoIcons.briefcase,
                    isActive: _isRouteActive('/admin/painel/gestao') || _isRouteActive('/admin/gestao'),
                    badgeText: '6 MÓDULOS',
                    trailing: TouchScaleEffect(
                      onTap: () {
                        setState(() {
                          _gestaoExpanded = !_gestaoExpanded;
                        });
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                        child: Icon(
                          _gestaoExpanded
                              ? CupertinoIcons.chevron_down
                              : CupertinoIcons.chevron_right,
                          size: 14,
                          color: isGestaoActive
                              ? ClientConfig.primaryColor
                              : Colors.white.withValues(alpha: 0.4),
                        ),
                      ),
                    ),
                    onTap: () {
                      setState(() {
                        _gestaoExpanded = !_gestaoExpanded;
                      });
                      if (_gestaoExpanded && !_isRouteActive('/admin/painel/gestao') && !_isRouteActive('/admin/gestao')) {
                        _navigateTo(context, '/admin/painel/gestao');
                      }
                    },
                  ),

                  // Submódulos de Gestão (visíveis se expandido)
                  if (_gestaoExpanded) ...[
                    Padding(
                      padding: const EdgeInsets.only(left: 14.0, top: 4.0, bottom: 4.0),
                      child: Container(
                        decoration: BoxDecoration(
                          border: Border(
                            left: BorderSide(
                              color: ClientConfig.primaryColor.withValues(alpha: 0.25),
                              width: 1.5,
                            ),
                          ),
                        ),
                        child: Column(
                          children: [
                            if (canAccessAdminModule(user, 'members'))
                              if (allowed('/admin/academia/membros')) _buildSubNavItem(
                                label: isInstructor ? 'Alunos' : 'Membros da Equipe',
                                icon: CupertinoIcons.person_2,
                                isActive: _isRouteActive('/admin/academia/membros'),
                                onTap: () => _navigateTo(context, membersListRouteForUser(user)),
                              ),
                            if (canAccessAdminModule(user, 'classes'))
                              if (allowed('/admin/academia/turmas')) _buildSubNavItem(
                                label: 'Turmas e Horários',
                                icon: CupertinoIcons.clock,
                                isActive: _isRouteActive('/admin/academia/turmas'),
                                onTap: () => _navigateTo(context, '/admin/academia/turmas'),
                              ),
                            if (canAccessAdminModule(user, 'events'))
                              if (allowed('/admin/academia/eventos')) _buildSubNavItem(
                                label: 'Eventos & Graduações',
                                icon: CupertinoIcons.calendar,
                                isActive: _isRouteActive('/admin/academia/eventos'),
                                isLocked: !widget.eventsEnabled,
                                moduleId: 'events',
                                onTap: () => _navigateTo(context, '/admin/academia/eventos', moduleId: 'events'),
                              ),
                            if (canAccessAdminModule(user, 'store'))
                              if (allowed('/admin/academia/loja')) _buildSubNavItem(
                                label: 'Loja Online',
                                icon: CupertinoIcons.bag,
                                isActive: _isRouteActive('/admin/academia/loja'),
                                isLocked: !widget.storeEnabled,
                                moduleId: 'store',
                                onTap: () => _navigateTo(context, '/admin/academia/loja', moduleId: 'store'),
                              ),
                            if (canAccessAdminModule(user, 'sponsors'))
                              if (allowed('/admin/academia/patrocinadores')) _buildSubNavItem(
                                label: 'Patrocinadores',
                                icon: CupertinoIcons.star,
                                isActive: _isRouteActive('/admin/academia/patrocinadores'),
                                isLocked: !widget.sponsorsEnabled,
                                moduleId: 'sponsors',
                                onTap: () => _navigateTo(context, '/admin/academia/patrocinadores', moduleId: 'sponsors'),
                              ),
                            if (canAccessAdminModule(user, 'tutorials'))
                              if (allowed('/admin/academia/tutoriais')) _buildSubNavItem(
                                label: 'Tutoriais & Aulas',
                                icon: CupertinoIcons.play_circle,
                                isActive: _isRouteActive('/admin/academia/tutoriais'),
                                onTap: () => _navigateTo(context, '/admin/academia/tutoriais'),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],

                  const SizedBox(height: 12),

                  // --- SEÇÃO OPERAÇÃO (COM ATENDIMENTO WHATSAPP) ---
                  _buildSectionHeader('OPERAÇÃO'),
                  if (allowed('/admin/painel/operacao')) _buildNavItem(
                    label: 'Operação',
                    icon: CupertinoIcons.chat_bubble_2_fill,
                    isActive: _isRouteActive('/admin/painel/operacao', exact: true) || _isRouteActive('/admin/operacao', exact: true),
                    badgeText: 'WHATSAPP',
                    trailing: TouchScaleEffect(
                      onTap: () {
                        setState(() {
                          _operacaoExpanded = !_operacaoExpanded;
                        });
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                        child: Icon(
                          _operacaoExpanded
                              ? CupertinoIcons.chevron_down
                              : CupertinoIcons.chevron_right,
                          size: 14,
                          color: (_isRouteActive('/admin/painel/operacao') || _isRouteActive('/admin/operacao'))
                              ? ClientConfig.primaryColor
                              : Colors.white.withValues(alpha: 0.4),
                        ),
                      ),
                    ),
                    onTap: () {
                      setState(() {
                        _operacaoExpanded = !_operacaoExpanded;
                      });
                      if (_operacaoExpanded && !_isRouteActive('/admin/painel/operacao') && !_isRouteActive('/admin/operacao')) {
                        _navigateTo(context, '/admin/painel/operacao');
                      }
                    },
                  ),

                  if (_operacaoExpanded) ...[
                    Padding(
                      padding: const EdgeInsets.only(left: 14.0, top: 4.0, bottom: 4.0),
                      child: Container(
                        decoration: BoxDecoration(
                          border: Border(
                            left: BorderSide(
                              color: const Color(0xFF22C55E).withValues(alpha: 0.35),
                              width: 1.5,
                            ),
                          ),
                        ),
                        child: Column(
                          children: [
                            if (allowed('/admin/painel/operacao/atendimento')) _buildSubNavItem(
                              label: 'Atendimento (WhatsApp)',
                              icon: Icons.chat_bubble_rounded,
                              isActive: _isRouteActive('/admin/painel/operacao/atendimento') || _isRouteActive('/admin/operacao/atendimento'),
                              onTap: () => _navigateTo(context, '/admin/painel/operacao/atendimento'),
                            ),
                            if (allowed('/admin/painel/operacao/pipeline')) _buildSubNavItem(
                              label: 'Pipeline (Funil de Vendas)',
                              icon: CupertinoIcons.rectangle_split_3x1,
                              isActive: _isRouteActive('/admin/painel/operacao/pipeline') || _isRouteActive('/admin/operacao/pipeline'),
                              onTap: () => _navigateTo(context, '/admin/painel/operacao/pipeline'),
                            ),
                            if (allowed('/admin/painel/operacao/contatos')) _buildSubNavItem(
                              label: 'Contatos & Audiência',
                              icon: Icons.contacts_rounded,
                              isActive: _isRouteActive('/admin/painel/operacao/contatos') || _isRouteActive('/admin/operacao/contatos'),
                              onTap: () => _navigateTo(context, '/admin/painel/operacao/contatos'),
                            ),
                            if (allowed('/admin/painel/operacao/agenda')) _buildSubNavItem(
                              label: 'Agenda Operacional',
                              icon: CupertinoIcons.calendar,
                              isActive: _isRouteActive('/admin/painel/operacao/agenda') || _isRouteActive('/admin/operacao/agenda'),
                              onTap: () => _navigateTo(context, '/admin/painel/operacao/agenda'),
                            ),
                            if (allowed('/admin/painel/operacao/configuracoes')) _buildSubNavItem(
                              label: 'Configurações da Operação',
                              icon: CupertinoIcons.gear_alt,
                              isActive: _isRouteActive('/admin/painel/operacao/configuracoes') || _isRouteActive('/admin/operacao/configuracoes'),
                              onTap: () => _navigateTo(context, '/admin/painel/operacao/configuracoes'),
                            ),
                            if (canAccessAdminModule(user, 'whatsapp'))
                              if (allowed('/admin/academia/automacao-whatsapp')) _buildSubNavItem(
                                label: 'Automação WhatsApp',
                                icon: CupertinoIcons.sparkles,
                                isActive: _isRouteActive('/admin/academia/automacao-whatsapp'),
                                onTap: () => _navigateTo(context, '/admin/academia/automacao-whatsapp'),
                              ),
                            if (canAccessAdminModule(user, 'integrations'))
                              if (allowed('/admin/configuracoes/integracoes/vzaps')) _buildSubNavItem(
                                label: 'Conexão (QR Code)',
                                icon: CupertinoIcons.qrcode,
                                isActive: _isRouteActive('/admin/configuracoes/integracoes/vzaps'),
                                onTap: () => _navigateTo(context, '/admin/configuracoes/integracoes/vzaps'),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],

                  const SizedBox(height: 12),

                  // --- SEÇÃO FINANCEIRO ---
                  _buildSectionHeader('FINANCEIRO'),
                  if (canAccessAdminModule(user, 'finance'))
                    if (allowed('/admin/financeiro')) _buildNavItem(
                      label: 'Financeiro',
                      icon: CupertinoIcons.money_dollar_circle,
                      isActive: _isRouteActive('/admin/financeiro'),
                      onTap: () => _navigateTo(context, '/admin/financeiro'),
                    ),
                  if (isInstructor)
                    if (allowed('/admin/perfil/faturas')) _buildNavItem(
                      label: 'Minhas Faturas',
                      icon: CupertinoIcons.doc_text,
                      isActive: _isRouteActive('/admin/perfil/faturas'),
                      onTap: () => _navigateTo(context, '/admin/perfil/faturas'),
                    ),

                  const SizedBox(height: 12),

                  // --- SEÇÃO INTELIGÊNCIA & RETENÇÃO ---
                  if (isPro) ...[
                    _buildSectionHeader('INTELIGÊNCIA'),
                    if (canAccessAdminModule(user, 'whatsapp'))
                      if (allowed('/admin/academia/automacao-whatsapp')) _buildNavItem(
                        label: 'Automação WhatsApp',
                        icon: CupertinoIcons.chat_bubble_2,
                        isActive: _isRouteActive('/admin/academia/automacao-whatsapp'),
                        onTap: () => _navigateTo(context, '/admin/academia/automacao-whatsapp'),
                      ),
                    if (canAccessAdminModule(user, 'metrics'))
                      if (allowed('/admin/painel/metricas')) _buildNavItem(
                        label: 'Visão Geral & BI',
                        icon: CupertinoIcons.chart_bar_alt_fill,
                        isActive: _isRouteActive('/admin/painel/metricas'),
                        onTap: () => _navigateTo(context, '/admin/painel/metricas'),
                      ),
                    const SizedBox(height: 12),
                  ],

                  // --- SEÇÃO UTILIDADES ---
                  _buildSectionHeader('UTILIDADES'),
                  if (allowed('/admin/painel/notificacoes')) _buildNavItem(
                    label: 'Notificações',
                    icon: CupertinoIcons.bell,
                    isActive: _isRouteActive('/admin/painel/notificacoes'),
                    onTap: () => _navigateTo(context, '/admin/painel/notificacoes'),
                  ),
                  if (allowed('/admin/painel/compartilhar')) _buildNavItem(
                    label: 'Compartilhar Portal',
                    icon: CupertinoIcons.share,
                    isActive: _isRouteActive('/admin/painel/compartilhar'),
                    onTap: () => _navigateTo(context, '/admin/painel/compartilhar'),
                  ),

                  const SizedBox(height: 12),

                  // --- SEÇÃO CONTA ---
                  _buildSectionHeader('CONTA'),
                  if (allowed('/admin/perfil')) _buildNavItem(
                    label: 'Meu Perfil & Ajustes',
                    icon: CupertinoIcons.person_crop_circle,
                    isActive: _isRouteActive('/admin/perfil') && !_isRouteActive('/admin/perfil/faturas'),
                    onTap: () => _navigateTo(context, '/admin/perfil'),
                  ),
                ],
              ),
            ),

            // Rodapé da Sidebar com Card de Usuário
            Container(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              decoration: BoxDecoration(
                color: const Color(0xFF0F1115),
                border: Border(
                  top: BorderSide(
                    color: Colors.white.withValues(alpha: 0.06),
                    width: 1.0,
                  ),
                ),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 17,
                    backgroundColor: ClientConfig.primaryColor.withValues(alpha: 0.2),
                    child: Text(
                      initials,
                      style: GoogleFonts.inter(
                        color: ClientConfig.primaryColor,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          userName,
                          style: GoogleFonts.inter(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          userRole,
                          style: GoogleFonts.inter(
                            color: Colors.white38,
                            fontSize: 10,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.logout_rounded, size: 18),
                    color: Colors.white38,
                    tooltip: 'Sair',
                    onPressed: () async {
                      final confirm = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          backgroundColor: const Color(0xFF16161C),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                          title: const Text('Confirmar Saída', style: TextStyle(color: Colors.white)),
                          content: const Text(
                            'Deseja realmente desconectar da sua conta?',
                            style: TextStyle(color: Colors.white70),
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(ctx, false),
                              child: const Text('Cancelar', style: TextStyle(color: Colors.white38)),
                            ),
                            TextButton(
                              onPressed: () => Navigator.pop(ctx, true),
                              child: Text('Sair', style: TextStyle(color: ClientConfig.primaryColor)),
                            ),
                          ],
                        ),
                      );
                      if (confirm == true) {
                        ref.read(authNotifierProvider.notifier).logout();
                      }
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 4),
      child: Text(
        title,
        style: GoogleFonts.inter(
          color: Colors.white.withValues(alpha: 0.3),
          fontSize: 9.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.4,
        ),
      ),
    );
  }

  Widget _buildNavItem({
    required String label,
    required IconData icon,
    required bool isActive,
    required VoidCallback onTap,
    String? badgeText,
    Widget? trailing,
  }) {
    final accent = ClientConfig.primaryColor;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1.5),
      child: TouchScaleEffect(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          decoration: BoxDecoration(
            color: isActive ? accent.withValues(alpha: 0.14) : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isActive ? accent.withValues(alpha: 0.3) : Colors.transparent,
              width: 1,
            ),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                size: 17,
                color: isActive ? accent : Colors.white.withValues(alpha: 0.5),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  style: GoogleFonts.inter(
                    color: isActive ? Colors.white : Colors.white.withValues(alpha: 0.75),
                    fontSize: 12.5,
                    fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (badgeText != null) ...[
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    badgeText,
                    style: GoogleFonts.inter(
                      color: accent,
                      fontSize: 8.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
              ],
              ?trailing,
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSubNavItem({
    required String label,
    required IconData icon,
    required bool isActive,
    required VoidCallback onTap,
    bool isLocked = false,
    String? moduleId,
  }) {
    final accent = ClientConfig.primaryColor;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1.5),
      child: TouchScaleEffect(
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.only(left: 6),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: isActive ? accent.withValues(alpha: 0.12) : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              Icon(
                isLocked ? CupertinoIcons.lock : icon,
                size: 14,
                color: isLocked
                    ? Colors.amberAccent
                    : (isActive ? accent : Colors.white.withValues(alpha: 0.4)),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  style: GoogleFonts.inter(
                    color: isActive ? Colors.white : Colors.white.withValues(alpha: 0.65),
                    fontSize: 11.5,
                    fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (isLocked)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                  decoration: BoxDecoration(
                    color: Colors.amber.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    'PRO',
                    style: GoogleFonts.inter(
                      color: Colors.amberAccent,
                      fontSize: 8,
                      fontWeight: FontWeight.w800,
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
