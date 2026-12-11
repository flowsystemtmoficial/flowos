import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/config/app_config.dart';
import '../../../core/config/dynamic_config_service.dart'
    show appEcosystemLogoUrlProvider, appLogoUrlProvider, ecosystemLogosProvider;
import '../../../core/utils/url_helper.dart' show normalizeUrl;
import '../data/alinhamento_repository.dart';
import 'alinhamento_theme.dart';
import 'business_financeiro_screen.dart' show kBizFinanceiroSubItems;
import 'triforce_search_dialog.dart';
import 'zona_acao_screen.dart' show abrirCheckinMatinalGlobal;

/// Drawer Global de Navegação do Triforce (Idêntico à navbar desktop)
class AlnAppDrawer extends ConsumerStatefulWidget {
  const AlnAppDrawer({super.key});

  @override
  ConsumerState<AlnAppDrawer> createState() => _AlnAppDrawerState();
}

class _AlnAppDrawerState extends ConsumerState<AlnAppDrawer> {
  bool _alinhamentoExpanded = false;
  bool _alinhamentoBancoDadosExpanded = false;
  bool _acaoExpanded = false;
  bool _financeiroExpanded = false;
  bool _operacaoExpanded = false;
  bool _empresaExpanded = false;
  bool _plataformasExpanded = false;
  bool _fitflowExpanded = false;
  bool _sentinelaExpanded = false;
  bool _agendaExpanded = false;
  bool _grillflowExpanded = false;
  bool _autoflowExpanded = false;
  bool _triforceExpanded = false;
  bool _corretorExpanded = false;
  bool _bioflowExpanded = false;
  bool _infraIaExpanded = false;
  bool _imobgrowthExpanded = false;
  bool _imobInfraExpanded = false;
  bool _businessExpanded = false;
  bool _bizFinanceiroExpanded = false;
  bool _marketingExpanded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    try {
      final currentUri = GoRouterState.of(context).uri;
      final path = currentUri.path;
      if (path == '/alinhamento/zona' ||
          path.startsWith('/alinhamento/governantes') ||
          path.startsWith('/alinhamento/valores') ||
          path.startsWith('/alinhamento/bussola') ||
          path.startsWith('/alinhamento/pilares') ||
          path.startsWith('/alinhamento/metas-planner') ||
          path.startsWith('/alinhamento/odisseia') ||
          path.startsWith('/alinhamento/ids') ||
          path.startsWith('/alinhamento/visoes') ||
          path.startsWith('/alinhamento/pessoas') ||
          path.startsWith('/alinhamento/capsulas')) {
        if (!_alinhamentoExpanded) {
          _alinhamentoExpanded = true;
        }
        if ((path.startsWith('/alinhamento/ids') ||
                path.startsWith('/alinhamento/visoes') ||
                path.startsWith('/alinhamento/pessoas') ||
                path.startsWith('/alinhamento/capsulas')) &&
            !_alinhamentoBancoDadosExpanded) {
          _alinhamentoBancoDadosExpanded = true;
        }
      }
      if (path == '/alinhamento/acao' ||
          path.startsWith('/alinhamento/dia') ||
          path.startsWith('/alinhamento/tarefas') ||
          path.startsWith('/alinhamento/habitos')) {
        if (!_acaoExpanded) {
          _acaoExpanded = true;
        }
      }
      if (path == '/alinhamento/planner-financeiro' || path == '/alinhamento/patrimonio') {
        if (!_financeiroExpanded) {
          _financeiroExpanded = true;
        }
      }
      if (path == '/alinhamento/business/precificacao' || path == '/alinhamento/business/relatorios') {
        _businessExpanded = true;
      }
      if (path == '/alinhamento/business') {
        final aba = int.tryParse(currentUri.queryParameters['aba'] ?? '9') ?? 9;
        if (aba == 13 || aba == 2) {
          if (!_bizFinanceiroExpanded) {
            _bizFinanceiroExpanded = true;
          }
        } else if (aba == 16) {
          if (!_marketingExpanded) {
            _marketingExpanded = true;
          }
        } else {
          if (!_businessExpanded) {
            _businessExpanded = true;
          }
        }
      } else if (path == '/alinhamento/business/imagens-marketing' ||
          path == '/alinhamento/business/links') {
        if (!_marketingExpanded) {
          _marketingExpanded = true;
        }
      } else if (path.contains('/alinhamento/operacao/vps') ||
          path.contains('/alinhamento/operacao/monitor-vps')) {
        if (!_operacaoExpanded) {
          _operacaoExpanded = true;
        }
      } else if (path.startsWith('/alinhamento/operacao/infra-ia')) {
        _operacaoExpanded = true;
        _infraIaExpanded = true;
        if (path.contains('/imobgrowth')) _imobgrowthExpanded = true;
        if (path.contains('/imobgrowth/infraestrutura')) _imobInfraExpanded = true;
      } else if (path.contains('/alinhamento/operacao/plataformas') ||
          path.contains('/alinhamento/operacao/fitflow') ||
          path.contains('/alinhamento/operacao/sentinela') ||
          path.contains('/alinhamento/operacao/agenda')) {
        if (!_plataformasExpanded) {
          _plataformasExpanded = true;
        }
        if (path.contains('/fitflow') && !_fitflowExpanded) {
          _fitflowExpanded = true;
        }
        if (path.contains('/sentinela') && !_sentinelaExpanded) {
          _sentinelaExpanded = true;
        }
        if (path.contains('/agenda') && !_agendaExpanded) {
          _agendaExpanded = true;
        }
        if (path.contains('/grillflow') && !_grillflowExpanded) {
          _grillflowExpanded = true;
        }
        if (path.contains('/autoflow') && !_autoflowExpanded) {
          _autoflowExpanded = true;
        }
        if (path.contains('/triforce') && !_triforceExpanded) {
          _triforceExpanded = true;
        }
        if (path.contains('/corretorlink') && !_corretorExpanded) {
          _corretorExpanded = true;
        }
        if (path.contains('/bioflow') && !_bioflowExpanded) {
          _bioflowExpanded = true;
        }
        if (!_operacaoExpanded) {
          _operacaoExpanded = true;
        }
      } else if (path.contains('/alinhamento/operacao')) {
        if (!_operacaoExpanded) {
          _operacaoExpanded = true;
        }
      }
    } catch (_) {}
  }

  static const _marketingSubItems = [
    (label: 'Conteúdos', icon: Icons.post_add_rounded, aba: 16),
  ];

  static const _businessSubItems = [
    (label: 'Dashboard', icon: Icons.dashboard_rounded, aba: 9),
    (label: 'Mercados', icon: Icons.public, aba: 8),
    (label: 'Infraestruturas', icon: Icons.hub_rounded, aba: 0),
    (label: 'Ofertas', icon: Icons.diamond_rounded, aba: 5),
    (label: 'Playbook', icon: Icons.menu_book_rounded, aba: 14),
    (label: 'Marca', icon: Icons.palette_outlined, aba: 11),
    (label: 'Sistemas Integrados', icon: Icons.account_tree_rounded, aba: 6),
    (label: 'Banco de Módulos', icon: Icons.extension_rounded, aba: 1),
    (label: 'Agentes de IA', icon: Icons.psychology_rounded, aba: 3),
    (label: 'Mapas Estratégicos', icon: Icons.map_rounded, aba: 4),
  ];

  @override
  Widget build(BuildContext context) {
    final comeceAquiConcluido =
        ref.watch(comeceConcluidoProvider).asData?.value ?? false;
    final checkinMatinalFeito = ref.watch(checkinMatinalFeitoProvider);
    final perfil = ref.watch(perfilProvider).asData?.value;
    final email = perfil?['email'] as String? ?? '';
    final nome =
        perfil?['nome'] as String? ??
        (email.isNotEmpty ? email.split('@').first : 'Guerreiro');
    final foto = perfil?['fotoUrl'] as String?;
    final currentUri = GoRouterState.of(context).uri;
    final currentPath = currentUri.path;
    final activeAba = currentPath == '/alinhamento/business'
        ? int.tryParse(currentUri.queryParameters['aba'] ?? '9') ?? 9
        : -1;
    final activeSub = currentPath == '/alinhamento/business'
        ? int.tryParse(currentUri.queryParameters['sub'] ?? '0') ?? 0
        : -1;
    AppConfig? appConfig;
    try {
      appConfig = ref.watch(appConfigProvider);
    } catch (_) {}
    final brandColor = appConfig?.primaryColor ?? kAlnPrimary;
    final customLogoUrl =
        ref.watch(appEcosystemLogoUrlProvider) ?? ref.watch(appLogoUrlProvider);
    final isOperacaoActive = currentPath == '/alinhamento/operacao' ||
        currentPath.startsWith('/alinhamento/operacao/atendimento') ||
        currentPath.startsWith('/alinhamento/operacao/leads') ||
        currentPath.startsWith('/alinhamento/operacao/conexao') ||
        currentPath.startsWith('/alinhamento/operacao/extracao-maps') ||
        currentPath.startsWith('/alinhamento/operacao/vps') ||
        currentPath.startsWith('/alinhamento/operacao/monitor-vps');

    return Drawer(
      backgroundColor: const Color(0xFF0F1118),
      child: SafeArea(
        child: Column(
          children: [
            // Drawer Header com Identidade Triforce
            Container(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 14),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    brandColor.withValues(alpha: 0.18),
                    brandColor.withValues(alpha: 0.10),
                    const Color(0xFF0F1118),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                border: const Border(
                  bottom: BorderSide(color: Colors.white12),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          brandColor,
                          Color.lerp(brandColor, const Color(0xFF6366F1), 0.35) ?? brandColor,
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    padding: const EdgeInsets.all(8),
                    child: (customLogoUrl != null && customLogoUrl.isNotEmpty)
                        ? ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.network(
                              normalizeUrl(customLogoUrl),
                              fit: BoxFit.contain,
                              errorBuilder: (_, _, _) => Image.asset(
                                'assets/icons/trident.png',
                                fit: BoxFit.contain,
                              ),
                            ),
                          )
                        : foto != null && foto.isNotEmpty
                            ? ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: Image.network(foto, fit: BoxFit.cover),
                              )
                            : Image.asset(
                                'assets/icons/trident.png',
                                fit: BoxFit.contain,
                              ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          nome,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          email.isNotEmpty ? email : 'TRIFORCE OS',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11,
                            color: Colors.white54,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Barra de Busca Rápida (Idêntica à Desktop)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
              child: InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () {
                  Navigator.pop(context);
                  showTriforceSearchDialog(context);
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.04),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.white12),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.search_rounded, size: 16, color: kAlnTextSec),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'Buscar tela...',
                          style: TextStyle(fontSize: 12, color: kAlnTextSec),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.06),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: const Text(
                          'Ctrl K',
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                            color: kAlnTextSec,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Lista Completa de Navegação da Navbar Desktop
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(vertical: 6),
                children: [
                  // ── CENTRAL ──
                  _buildSectionHeader('CENTRAL'),
                  _drawerItem(
                    icon: Icons.home_rounded,
                    label: 'Início',
                    rota: '/alinhamento/inicio',
                    isSelected: currentPath == '/alinhamento/inicio',
                    cor: const Color(0xFF00E5FF),
                  ),
                  _drawerItem(
                    icon: Icons.auto_awesome,
                    label: 'Jarvis',
                    rota: '/alinhamento/mentor',
                    isSelected: currentPath == '/alinhamento/mentor',
                    cor: Colors.amberAccent,
                  ),
                  if (!comeceAquiConcluido)
                    _drawerItem(
                      icon: Icons.flag_rounded,
                      label: 'Comece Aqui',
                      rota: '/alinhamento/comece?ver=1',
                      isSelected: currentPath == '/alinhamento/comece',
                      cor: Colors.blueAccent,
                      badge: 'ONBOARDING',
                    ),
                  _drawerItem(
                    icon: Icons.bookmarks_rounded,
                    label: 'Memória',
                    rota: '/alinhamento/memoria',
                    isSelected: currentPath == '/alinhamento/memoria',
                    cor: const Color(0xFF8B5CF6),
                  ),
                  if (!checkinMatinalFeito)
                    ListTile(
                      dense: true,
                      visualDensity: const VisualDensity(vertical: -2),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14),
                      leading: const Icon(Icons.wb_sunny_rounded, color: Colors.amberAccent, size: 18),
                      title: Text(
                        'Check-in Matinal',
                        style: alnText(13, color: Colors.white, weight: FontWeight.w700),
                      ),
                      trailing: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.amberAccent.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          'HOJE',
                          style: alnText(9, color: Colors.amberAccent, weight: FontWeight.w900),
                        ),
                      ),
                      onTap: () {
                        Navigator.pop(context);
                        abrirCheckinMatinalGlobal(context, ref);
                      },
                    ),

                  const SizedBox(height: 8),
                  // ── PILARES ──
                  _buildSectionHeader('PILARES'),
                  _drawerAccordionHeader(
                    icon: Icons.explore_rounded,
                    label: 'Alinhamento',
                    badge: null,
                    isExpanded: _alinhamentoExpanded,
                    isActive: currentPath == '/alinhamento/zona' ||
                        currentPath.startsWith('/alinhamento/governantes') ||
                        currentPath.startsWith('/alinhamento/valores') ||
                        currentPath.startsWith('/alinhamento/bussola') ||
                        currentPath.startsWith('/alinhamento/pilares') ||
                        currentPath.startsWith('/alinhamento/metas-planner') ||
                        currentPath.startsWith('/alinhamento/ids') ||
                        currentPath.startsWith('/alinhamento/visoes') ||
                        currentPath.startsWith('/alinhamento/pessoas'),
                    cor: const Color(0xFF00E5FF),
                    onToggle: () => setState(() => _alinhamentoExpanded = !_alinhamentoExpanded),
                    onPrimaryTap: () {
                      Navigator.pop(context);
                      context.go('/alinhamento/zona');
                    },
                  ),
                  if (_alinhamentoExpanded) ...[
                    Padding(
                      padding: const EdgeInsets.only(left: 20, top: 2, bottom: 4),
                      child: Container(
                        decoration: BoxDecoration(
                          border: Border(
                            left: BorderSide(
                              color: const Color(0xFF00E5FF).withValues(alpha: 0.35),
                              width: 1.5,
                            ),
                          ),
                        ),
                        child: Column(
                          children: [
                            _subItem(
                              label: 'Visão Geral',
                              icon: Icons.explore_rounded,
                              isSelected: currentPath == '/alinhamento/zona',
                              rota: '/alinhamento/zona',
                            ),
                            _subItem(
                              label: 'Valores & ID',
                              icon: Icons.person_rounded,
                              isSelected: currentPath.startsWith('/alinhamento/governantes') ||
                                  currentPath.startsWith('/alinhamento/valores'),
                              rota: '/alinhamento/governantes',
                            ),
                            _subItem(
                              label: 'Bússola de Decisão',
                              icon: Icons.compass_calibration_rounded,
                              isSelected: currentPath.startsWith('/alinhamento/bussola'),
                              rota: '/alinhamento/bussola',
                            ),
                            _subItem(
                              label: 'Pilares',
                              icon: Icons.account_balance_rounded,
                              isSelected: currentPath.startsWith('/alinhamento/pilares'),
                              rota: '/alinhamento/pilares',
                            ),
                            _subItem(
                              label: 'Planner de Metas',
                              icon: Icons.track_changes_rounded,
                              isSelected: currentPath.startsWith('/alinhamento/metas-planner'),
                              rota: '/alinhamento/metas-planner',
                            ),
                            _subAccordionHeader(
                              label: 'Banco de Dados',
                              icon: Icons.storage_rounded,
                              isExpanded: _alinhamentoBancoDadosExpanded,
                              cor: const Color(0xFF00E5FF),
                              onToggle: () => setState(
                                () => _alinhamentoBancoDadosExpanded = !_alinhamentoBancoDadosExpanded,
                              ),
                            ),
                            if (_alinhamentoBancoDadosExpanded) ...[
                              Padding(
                                padding: const EdgeInsets.only(left: 14),
                                child: Column(
                                  children: [
                                    _subItem(
                                      label: 'ID Pessoal',
                                      icon: Icons.fingerprint_rounded,
                                      isSelected: currentPath.startsWith('/alinhamento/ids'),
                                      rota: '/alinhamento/ids',
                                    ),
                                    _subItem(
                                      label: 'Vision Board',
                                      icon: Icons.auto_awesome_rounded,
                                      isSelected: currentPath.startsWith('/alinhamento/visoes'),
                                      rota: '/alinhamento/visoes',
                                    ),
                                    _subItem(
                                      label: 'True Fans',
                                      icon: Icons.people_alt_rounded,
                                      isSelected: currentPath.startsWith('/alinhamento/pessoas'),
                                      rota: '/alinhamento/pessoas',
                                    ),
                                    _subItem(
                                      label: 'Cápsula do tempo',
                                      icon: Icons.hourglass_bottom_rounded,
                                      isSelected: currentPath.startsWith('/alinhamento/capsulas'),
                                      rota: '/alinhamento/capsulas',
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            _subItem(
                              label: 'Odisseia',
                              icon: Icons.auto_stories_rounded,
                              isSelected: currentPath.startsWith('/alinhamento/odisseia'),
                              rota: '/alinhamento/odisseia',
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  _drawerAccordionHeader(
                    icon: Icons.sports_martial_arts_rounded,
                    label: 'Ação',
                    badge: null,
                    isExpanded: _acaoExpanded,
                    isActive: currentPath == '/alinhamento/acao' ||
                        currentPath.startsWith('/alinhamento/dia') ||
                        currentPath.startsWith('/alinhamento/tarefas') ||
                        currentPath.startsWith('/alinhamento/habitos'),
                    cor: Colors.orangeAccent,
                    onToggle: () => setState(() => _acaoExpanded = !_acaoExpanded),
                    onPrimaryTap: () {
                      Navigator.pop(context);
                      context.go('/alinhamento/acao');
                    },
                  ),
                  if (_acaoExpanded) ...[
                    Padding(
                      padding: const EdgeInsets.only(left: 20, top: 2, bottom: 4),
                      child: Container(
                        decoration: BoxDecoration(
                          border: Border(
                            left: BorderSide(
                              color: Colors.orangeAccent.withValues(alpha: 0.35),
                              width: 1.5,
                            ),
                          ),
                        ),
                        child: Column(
                          children: [
                            _subItem(
                              label: 'Visão Geral',
                              icon: Icons.sports_martial_arts_rounded,
                              isSelected: currentPath == '/alinhamento/acao',
                              rota: '/alinhamento/acao',
                            ),
                            _subItem(
                              label: 'Dia',
                              icon: Icons.wb_sunny_rounded,
                              isSelected: currentPath.startsWith('/alinhamento/dia'),
                              rota: '/alinhamento/dia',
                            ),
                            _subItem(
                              label: 'Tarefas',
                              icon: Icons.check_circle_outline_rounded,
                              isSelected: currentPath.startsWith('/alinhamento/tarefas'),
                              rota: '/alinhamento/tarefas',
                            ),
                            _subItem(
                              label: 'Hábitos',
                              icon: Icons.repeat_rounded,
                              isSelected: currentPath.startsWith('/alinhamento/habitos'),
                              rota: '/alinhamento/habitos',
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  _drawerItem(
                    icon: Icons.bolt_rounded,
                    label: 'Planner',
                    rota: '/alinhamento/planner',
                    isSelected: currentPath == '/alinhamento/planner',
                    cor: Colors.yellowAccent,
                  ),
                  _drawerAccordionHeader(
                    icon: Icons.account_balance_wallet_rounded,
                    label: 'Financeiro',
                    badge: null,
                    isExpanded: _financeiroExpanded,
                    isActive: currentPath == '/alinhamento/planner-financeiro' || currentPath == '/alinhamento/patrimonio',
                    cor: const Color(0xFF10B981),
                    onToggle: () => setState(() => _financeiroExpanded = !_financeiroExpanded),
                    onPrimaryTap: () {
                      Navigator.pop(context);
                      context.go('/alinhamento/planner-financeiro');
                    },
                  ),
                  if (_financeiroExpanded) ...[
                    Padding(
                      padding: const EdgeInsets.only(left: 20, top: 2, bottom: 4),
                      child: Container(
                        decoration: BoxDecoration(
                          border: Border(
                            left: BorderSide(
                              color: const Color(0xFF10B981).withValues(alpha: 0.35),
                              width: 1.5,
                            ),
                          ),
                        ),
                        child: Column(
                          children: [
                            _subItem(
                              label: 'Planner Financeiro',
                              icon: Icons.account_balance_wallet_rounded,
                              isSelected: currentPath == '/alinhamento/planner-financeiro',
                              rota: '/alinhamento/planner-financeiro',
                            ),
                            _subItem(
                              label: 'Patrimônio',
                              icon: Icons.account_balance_rounded,
                              isSelected: currentPath == '/alinhamento/patrimonio',
                              rota: '/alinhamento/patrimonio',
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  _drawerItem(
                    icon: Icons.autorenew_rounded,
                    label: 'Revisão',
                    rota: '/alinhamento/revisao',
                    isSelected: currentPath == '/alinhamento/revisao',
                    cor: Colors.cyanAccent,
                  ),
                  _drawerItem(
                    icon: Icons.self_improvement_rounded,
                    label: 'Bem-estar',
                    rota: '/alinhamento/bem-estar',
                    isSelected: currentPath == '/alinhamento/bem-estar',
                    cor: Colors.tealAccent,
                  ),
                  _drawerItem(
                    icon: Icons.psychology_outlined,
                    label: 'Segundo Cérebro',
                    rota: '/alinhamento/cerebro',
                    isSelected: currentPath == '/alinhamento/cerebro',
                    cor: const Color(0xFF8B5CF6),
                  ),

                  const SizedBox(height: 8),
                  // ── OPERAÇÃO (Acordeão) ──
                  _buildSectionHeader('OPERAÇÃO'),
                  _drawerAccordionHeader(
                    icon: Icons.forum_rounded,
                    label: 'Operação',
                    badge: 'CHAT & CRM',
                    isExpanded: _operacaoExpanded,
                    isActive: isOperacaoActive,
                    cor: const Color(0xFF22C55E),
                    onToggle: () => setState(() => _operacaoExpanded = !_operacaoExpanded),
                    onPrimaryTap: () => setState(() => _operacaoExpanded = !_operacaoExpanded),
                  ),
                  if (_operacaoExpanded) ...[
                    Padding(
                      padding: const EdgeInsets.only(left: 20, top: 2, bottom: 4),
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
                            _subItem(
                              label: 'Central de Atendimento',
                              icon: Icons.forum_rounded,
                              isSelected: currentPath == '/alinhamento/operacao/atendimento' || currentPath == '/alinhamento/operacao',
                              rota: '/alinhamento/operacao/atendimento',
                            ),
                            _subItem(
                              label: 'Leads & Diagnósticos',
                              icon: Icons.person_pin_circle_rounded,
                              isSelected: currentPath == '/alinhamento/operacao/leads',
                              rota: '/alinhamento/operacao/leads',
                            ),
                            _subItem(
                              label: 'Canais & Conexões',
                              icon: Icons.link_rounded,
                              isSelected: currentPath == '/alinhamento/operacao/conexao',
                              rota: '/alinhamento/operacao/conexao',
                            ),
                            _subItem(
                              label: 'Extração Maps',
                              icon: Icons.travel_explore_rounded,
                              isSelected: currentPath == '/alinhamento/operacao/extracao-maps',
                              rota: '/alinhamento/operacao/extracao-maps',
                            ),
                            _subItem(
                              label: 'Domínios',
                              icon: Icons.language_rounded,
                              isSelected: currentPath == '/alinhamento/operacao/dominios',
                              rota: '/alinhamento/operacao/dominios',
                            ),
                            _subItem(
                              label: 'Monitor VPS',
                              icon: Icons.dns_rounded,
                              isSelected: currentPath == '/alinhamento/operacao/vps' ||
                                  currentPath == '/alinhamento/operacao/monitor-vps',
                              rota: '/alinhamento/operacao/vps',
                            ),
                            _subItem(
                              label: 'Consumo de API',
                              icon: Icons.query_stats_rounded,
                              isSelected: currentPath == '/alinhamento/operacao/consumo-api',
                              rota: '/alinhamento/operacao/consumo-api',
                            ),
                            _subItem(
                              label: 'Chips',
                              icon: Icons.sim_card_rounded,
                              isSelected: currentPath == '/alinhamento/operacao/chips',
                              rota: '/alinhamento/operacao/chips',
                            ),
                            // Sub-acordeão Empresa
                            _subAccordionHeader(
                              label: 'Empresa',
                              icon: Icons.business_rounded,
                              isExpanded: _empresaExpanded,
                              cor: const Color(0xFF00E5FF),
                              onToggle: () => setState(() => _empresaExpanded = !_empresaExpanded),
                            ),
                            if (_empresaExpanded) ...[
                              Padding(
                                padding: const EdgeInsets.only(left: 14),
                                child: Column(
                                  children: [
                                    _subItem(
                                      label: 'Cultura & Propósito',
                                      icon: Icons.favorite_rounded,
                                      isSelected: currentPath == '/alinhamento/operacao/empresa/cultura',
                                      rota: '/alinhamento/operacao/empresa/cultura',
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            // Sub-acordeão Infraestruturas de IA
                            _subAccordionHeader(
                              label: 'Infraestruturas de IA',
                              icon: Icons.auto_awesome_rounded,
                              isExpanded: _infraIaExpanded,
                              cor: const Color(0xFF00E5FF),
                              onToggle: () => setState(() => _infraIaExpanded = !_infraIaExpanded),
                            ),
                            if (_infraIaExpanded) ...[
                              Padding(
                                padding: const EdgeInsets.only(left: 14),
                                child: Column(
                                  children: [
                                    _subAccordionHeader(
                                      label: 'ImobGrowth',
                                      icon: Icons.real_estate_agent_rounded,
                                      isExpanded: _imobgrowthExpanded,
                                      cor: const Color(0xFF00E5FF),
                                      onToggle: () => setState(() => _imobgrowthExpanded = !_imobgrowthExpanded),
                                    ),
                                    if (_imobgrowthExpanded)
                                      Padding(
                                        padding: const EdgeInsets.only(left: 14),
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.stretch,
                                          children: [
                                            _subItem(
                                              label: 'Mercado',
                                              icon: Icons.public_rounded,
                                              isSelected: currentPath ==
                                                  '/alinhamento/operacao/infra-ia/imobgrowth/mercado',
                                              rota: '/alinhamento/operacao/infra-ia/imobgrowth/mercado',
                                            ),
                                            _subItem(
                                              label: 'Nichos',
                                              icon: Icons.hub_rounded,
                                              isSelected: currentPath
                                                  .startsWith('/alinhamento/operacao/infra-ia/imobgrowth/nichos'),
                                              rota: '/alinhamento/operacao/infra-ia/imobgrowth/nichos',
                                            ),
                                            _subItem(
                                              label: 'Dores',
                                              icon: Icons.healing_rounded,
                                              isSelected: currentPath ==
                                                  '/alinhamento/operacao/infra-ia/imobgrowth/dores',
                                              rota: '/alinhamento/operacao/infra-ia/imobgrowth/dores',
                                            ),
                                            _subItem(
                                              label: 'Persona',
                                              icon: Icons.person_search_rounded,
                                              isSelected: currentPath ==
                                                  '/alinhamento/operacao/infra-ia/imobgrowth/personas',
                                              rota: '/alinhamento/operacao/infra-ia/imobgrowth/personas',
                                            ),
                                            _subItem(
                                              label: 'Marca',
                                              icon: Icons.palette_outlined,
                                              isSelected: currentPath == '/alinhamento/operacao/infra-ia/imobgrowth/marca',
                                              rota: '/alinhamento/operacao/infra-ia/imobgrowth/marca',
                                            ),
                                            _subItem(
                                              label: 'Mecanismo / Oferta',
                                              icon: Icons.diamond_rounded,
                                              isSelected: currentPath == '/alinhamento/operacao/infra-ia/imobgrowth/oferta',
                                              rota: '/alinhamento/operacao/infra-ia/imobgrowth/oferta',
                                            ),
                                            _subAccordionHeader(
                                              label: 'Infraestrutura',
                                              icon: Icons.layers_rounded,
                                              isExpanded: _imobInfraExpanded,
                                              cor: const Color(0xFF0EA5E9),
                                              onToggle: () => setState(() => _imobInfraExpanded = !_imobInfraExpanded),
                                            ),
                                            if (_imobInfraExpanded)
                                              Padding(
                                                padding: const EdgeInsets.only(left: 14),
                                                child: Column(
                                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                                  children: [
                                                  _subItem(
                                                    label: 'Dados',
                                                    icon: Icons.storage_rounded,
                                                    isSelected: currentPath == '/alinhamento/operacao/infra-ia/imobgrowth/infraestrutura/dados',
                                                    rota: '/alinhamento/operacao/infra-ia/imobgrowth/infraestrutura/dados',
                                                  ),
                                                  _subItem(
                                                    label: 'Inteligência',
                                                    icon: Icons.psychology_rounded,
                                                    isSelected: currentPath == '/alinhamento/operacao/infra-ia/imobgrowth/infraestrutura/inteligencia',
                                                    rota: '/alinhamento/operacao/infra-ia/imobgrowth/infraestrutura/inteligencia',
                                                  ),
                                                  _subItem(
                                                    label: 'Orquestração',
                                                    icon: Icons.account_tree_rounded,
                                                    isSelected: currentPath == '/alinhamento/operacao/infra-ia/imobgrowth/infraestrutura/orquestracao',
                                                    rota: '/alinhamento/operacao/infra-ia/imobgrowth/infraestrutura/orquestracao',
                                                  ),
                                                  _subItem(
                                                    label: 'Interface',
                                                    icon: Icons.forum_rounded,
                                                    isSelected: currentPath == '/alinhamento/operacao/infra-ia/imobgrowth/infraestrutura/interface',
                                                    rota: '/alinhamento/operacao/infra-ia/imobgrowth/infraestrutura/interface',
                                                  ),
                                                  _subItem(
                                                    label: 'Governança',
                                                    icon: Icons.verified_user_rounded,
                                                    isSelected: currentPath == '/alinhamento/operacao/infra-ia/imobgrowth/infraestrutura/governanca',
                                                    rota: '/alinhamento/operacao/infra-ia/imobgrowth/infraestrutura/governanca',
                                                  ),
                                                  ],
                                                ),
                                              ),
                                            _subItem(
                                              label: 'Precificação',
                                              icon: Icons.price_change_outlined,
                                              isSelected: currentPath ==
                                                  '/alinhamento/operacao/infra-ia/imobgrowth/precificacao',
                                              rota: '/alinhamento/operacao/infra-ia/imobgrowth/precificacao',
                                            ),
                                            _subItem(
                                              label: 'Relatórios',
                                              icon: Icons.assignment_outlined,
                                              isSelected: currentPath ==
                                                  '/alinhamento/operacao/infra-ia/imobgrowth/relatorios',
                                              rota: '/alinhamento/operacao/infra-ia/imobgrowth/relatorios',
                                            ),
                                            _subItem(
                                              label: 'Clientes',
                                              icon: Icons.people_outline_rounded,
                                              isSelected: currentPath
                                                  .startsWith('/alinhamento/operacao/infra-ia/imobgrowth/clientes'),
                                              rota: '/alinhamento/operacao/infra-ia/imobgrowth/clientes',
                                            ),
                                          ],
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                            // Sub-acordeão Plataformas
                            _subAccordionHeader(
                              label: 'Plataformas (SaaS)',
                              icon: Icons.layers_rounded,
                              isExpanded: _plataformasExpanded,
                              cor: const Color(0xFF00E5FF),
                              onToggle: () => setState(() => _plataformasExpanded = !_plataformasExpanded),
                            ),
                            if (_plataformasExpanded) ...[
                              Padding(
                                padding: const EdgeInsets.only(left: 14),
                                child: Column(
                                  children: [
                                    _subAccordionHeader(
                                      label: 'FitFlow',
                                      icon: Icons.fitness_center_rounded,
                                      ecosystem: 'fit_flow',
                                      fallbackAsset: 'assets/images/logo-atualizada.png',
                                      isExpanded: _fitflowExpanded,
                                      cor: const Color(0xFF00E5FF),
                                      onToggle: () => setState(
                                        () => _fitflowExpanded = !_fitflowExpanded,
                                      ),
                                    ),
                                    if (_fitflowExpanded) ...[
                                      Padding(
                                        padding: const EdgeInsets.only(left: 14),
                                        child: Column(
                                          children: [
                                            _subItem(
                                              label: 'Usuários',
                                              icon: Icons.people_outline_rounded,
                                              isSelected: currentPath.contains('/fitflow/usuarios'),
                                              rota: '/alinhamento/operacao/plataformas/fitflow/usuarios',
                                            ),
                                            _subItem(
                                              label: 'Planos',
                                              icon: Icons.workspace_premium_rounded,
                                              isSelected: currentPath.contains('/fitflow/planos') ||
                                                  currentPath.contains('/fitflow/financas'),
                                              rota: '/alinhamento/operacao/plataformas/fitflow/planos',
                                            ),
                                            _subItem(
                                              label: 'Marca',
                                              icon: Icons.brush_rounded,
                                              isSelected: currentPath.contains('/fitflow/whitelabel'),
                                              rota: '/alinhamento/operacao/plataformas/fitflow/whitelabel',
                                            ),
                                            _subItem(
                                              label: 'Versões & Distribuição',
                                              icon: Icons.system_update_rounded,
                                              isSelected: currentPath.contains('/fitflow/versoes'),
                                              rota: '/alinhamento/operacao/plataformas/fitflow/versoes',
                                            ),
                                            _subItem(
                                              label: 'Relatórios',
                                              icon: Icons.assessment_rounded,
                                              isSelected: currentPath.contains('/fitflow/relatorios'),
                                              rota: '/alinhamento/operacao/plataformas/fitflow/relatorios',
                                            ),
                                            _subItem(
                                              label: 'Financeiro',
                                              icon: Icons.account_balance_wallet_rounded,
                                              isSelected: currentPath.contains('/fitflow/custos'),
                                              rota: '/alinhamento/operacao/plataformas/fitflow/custos',
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                    _subAccordionHeader(
                                      label: 'Sentinela GPS',
                                      icon: Icons.gps_fixed_rounded,
                                      ecosystem: 'guardian_tracker',
                                      fallbackAsset: 'assets/logos/sentinelagps/sentinelagps.png',
                                      isExpanded: _sentinelaExpanded,
                                      cor: const Color(0xFF00E5FF),
                                      onToggle: () => setState(
                                        () => _sentinelaExpanded = !_sentinelaExpanded,
                                      ),
                                    ),
                                    if (_sentinelaExpanded) ...[
                                      Padding(
                                        padding: const EdgeInsets.only(left: 14),
                                        child: Column(
                                          children: [
                                            _subItem(
                                              label: 'Usuários',
                                              icon: Icons.people_outline_rounded,
                                              isSelected: currentPath.contains('/sentinela/usuarios'),
                                              rota: '/alinhamento/operacao/plataformas/sentinela/usuarios',
                                            ),
                                            _subItem(
                                              label: 'Rastreadores',
                                              icon: Icons.sensors_rounded,
                                              isSelected: currentPath.contains('/sentinela/rastreadores'),
                                              rota: '/alinhamento/operacao/plataformas/sentinela/rastreadores',
                                            ),
                                            _subItem(
                                              label: 'Veículos',
                                              icon: Icons.directions_car_rounded,
                                              isSelected: currentPath.contains('/sentinela/veiculos'),
                                              rota: '/alinhamento/operacao/plataformas/sentinela/veiculos',
                                            ),
                                            _subItem(
                                              label: 'Mapa em Tempo Real',
                                              icon: Icons.map_rounded,
                                              isSelected: currentPath.contains('/sentinela/mapa'),
                                              rota: '/alinhamento/operacao/plataformas/sentinela/mapa',
                                            ),
                                            _subItem(
                                              label: 'Histórico',
                                              icon: Icons.history_rounded,
                                              isSelected: currentPath.contains('/sentinela/historico'),
                                              rota: '/alinhamento/operacao/plataformas/sentinela/historico',
                                            ),
                                            _subItem(
                                              label: 'Comandos',
                                              icon: Icons.terminal_rounded,
                                              isSelected: currentPath.contains('/sentinela/comandos'),
                                              rota: '/alinhamento/operacao/plataformas/sentinela/comandos',
                                            ),
                                            _subItem(
                                              label: 'Planos',
                                              icon: Icons.workspace_premium_rounded,
                                              isSelected: currentPath.contains('/sentinela/planos') ||
                                                  currentPath.contains('/sentinela/financas'),
                                              rota: '/alinhamento/operacao/plataformas/sentinela/planos',
                                            ),
                                            _subItem(
                                              label: 'Marca',
                                              icon: Icons.brush_rounded,
                                              isSelected: currentPath.contains('/sentinela/marca'),
                                              rota: '/alinhamento/operacao/plataformas/sentinela/marca',
                                            ),
                                            _subItem(
                                              label: 'Versões & Distribuição',
                                              icon: Icons.system_update_rounded,
                                              isSelected: currentPath.contains('/sentinela/versoes'),
                                              rota: '/alinhamento/operacao/plataformas/sentinela/versoes',
                                            ),
                                            _subItem(
                                              label: 'Relatórios',
                                              icon: Icons.assessment_rounded,
                                              isSelected: currentPath.contains('/sentinela/relatorios'),
                                              rota: '/alinhamento/operacao/plataformas/sentinela/relatorios',
                                            ),
                                            _subItem(
                                              label: 'Financeiro',
                                              icon: Icons.account_balance_wallet_rounded,
                                              isSelected: currentPath.contains('/sentinela/custos'),
                                              rota: '/alinhamento/operacao/plataformas/sentinela/custos',
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                    _subAccordionHeader(
                                      label: 'Agenda OS',
                                      icon: Icons.calendar_month_rounded,
                                      ecosystem: 'barber_flow',
                                      fallbackAsset: 'assets/logos/agendaos/logo-agendaos.png',
                                      isExpanded: _agendaExpanded,
                                      cor: const Color(0xFF8B5CF6),
                                      onToggle: () => setState(
                                        () => _agendaExpanded = !_agendaExpanded,
                                      ),
                                    ),
                                    if (_agendaExpanded) ...[
                                      Padding(
                                        padding: const EdgeInsets.only(left: 14),
                                        child: Column(
                                          children: [
                                            _subItem(
                                              label: 'Usuários',
                                              icon: Icons.people_outline_rounded,
                                              isSelected: currentPath.contains('/agenda/usuarios'),
                                              rota: '/alinhamento/operacao/plataformas/agenda/usuarios',
                                            ),
                                            _subItem(
                                              label: 'Biblioteca de Imagens',
                                              icon: Icons.image_search_rounded,
                                              isSelected: currentPath.contains('/agenda/biblioteca-imagens'),
                                              rota: '/alinhamento/operacao/plataformas/agenda/biblioteca-imagens',
                                            ),
                                            _subItem(
                                              label: 'Preço, Margem e Finanças',
                                              icon: Icons.attach_money_rounded,
                                              isSelected: currentPath.contains('/agenda/financas'),
                                              rota: '/alinhamento/operacao/plataformas/agenda/financas',
                                            ),
                                            _subItem(
                                              label: 'Simulador de Contrato',
                                              icon: Icons.calculate_rounded,
                                              isSelected: currentPath.contains('/agenda/simulador-contrato'),
                                              rota: '/alinhamento/operacao/plataformas/agenda/simulador-contrato',
                                            ),
                                            _subItem(
                                              label: 'Tarefas',
                                              icon: Icons.task_alt_rounded,
                                              isSelected: currentPath.contains('/agenda/tarefas'),
                                              rota: '/alinhamento/operacao/plataformas/agenda/tarefas',
                                            ),
                                            _subItem(
                                              label: 'Ambiente de Teste',
                                              icon: Icons.science_rounded,
                                              isSelected: currentPath.contains('/agenda/ambiente-teste'),
                                              rota: '/alinhamento/operacao/plataformas/agenda/ambiente-teste',
                                            ),
                                            _subItem(
                                              label: 'Branding White Label',
                                              icon: Icons.palette_rounded,
                                              isSelected: currentPath.contains('/agenda/whitelabel'),
                                              rota: '/alinhamento/operacao/plataformas/agenda/whitelabel',
                                            ),
                                            _subItem(
                                              label: 'Personalizar Marca',
                                              icon: Icons.brush_rounded,
                                              isSelected: currentPath.contains('/agenda/personalizar-marca'),
                                              rota: '/alinhamento/operacao/plataformas/agenda/personalizar-marca',
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                    _subAccordionHeader(
                                      label: 'GrillFlow',
                                      icon: Icons.restaurant_rounded,
                                      ecosystem: 'grill_flow',
                                      isExpanded: _grillflowExpanded,
                                      cor: const Color(0xFFFF6B00),
                                      onToggle: () => setState(
                                        () => _grillflowExpanded = !_grillflowExpanded,
                                      ),
                                    ),
                                    if (_grillflowExpanded) ...[
                                      Padding(
                                        padding: const EdgeInsets.only(left: 14),
                                        child: Column(
                                          children: [
                                            _subItem(
                                              label: 'Usuários',
                                              icon: Icons.people_outline_rounded,
                                              isSelected: currentPath.contains('/grillflow/usuarios'),
                                              rota: '/alinhamento/operacao/plataformas/grillflow/usuarios',
                                            ),
                                            _subItem(
                                              label: 'Preço, Margem e Finanças',
                                              icon: Icons.attach_money_rounded,
                                              isSelected: currentPath.contains('/grillflow/financas'),
                                              rota: '/alinhamento/operacao/plataformas/grillflow/financas',
                                            ),
                                            _subItem(
                                              label: 'Simulador de Contrato',
                                              icon: Icons.calculate_rounded,
                                              isSelected: currentPath.contains('/grillflow/simulador-contrato'),
                                              rota: '/alinhamento/operacao/plataformas/grillflow/simulador-contrato',
                                            ),
                                            _subItem(
                                              label: 'Ambiente de Teste',
                                              icon: Icons.science_rounded,
                                              isSelected: currentPath.contains('/grillflow/ambiente-teste'),
                                              rota: '/alinhamento/operacao/plataformas/grillflow/ambiente-teste',
                                            ),
                                            _subItem(
                                              label: 'Branding White Label',
                                              icon: Icons.palette_rounded,
                                              isSelected: currentPath.contains('/grillflow/whitelabel'),
                                              rota: '/alinhamento/operacao/plataformas/grillflow/whitelabel',
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                    _subAccordionHeader(
                                      label: 'AutoFlow',
                                      icon: Icons.directions_car_filled_rounded,
                                      ecosystem: 'auto_flow',
                                      isExpanded: _autoflowExpanded,
                                      cor: const Color(0xFF10B981),
                                      onToggle: () => setState(
                                        () => _autoflowExpanded = !_autoflowExpanded,
                                      ),
                                    ),
                                    if (_autoflowExpanded) ...[
                                      Padding(
                                        padding: const EdgeInsets.only(left: 14),
                                        child: Column(
                                          children: [
                                            _subItem(
                                              label: 'Usuários',
                                              icon: Icons.people_outline_rounded,
                                              isSelected: currentPath.contains('/autoflow/usuarios'),
                                              rota: '/alinhamento/operacao/plataformas/autoflow/usuarios',
                                            ),
                                            _subItem(
                                              label: 'Planos',
                                              icon: Icons.workspace_premium_outlined,
                                              isSelected: currentPath.contains('/autoflow/planos'),
                                              rota: '/alinhamento/operacao/plataformas/autoflow/planos',
                                            ),
                                            _subItem(
                                              label: 'Marca',
                                              icon: Icons.palette_outlined,
                                              isSelected: currentPath.contains('/autoflow/marca'),
                                              rota: '/alinhamento/operacao/plataformas/autoflow/marca',
                                            ),
                                            _subItem(
                                              label: 'Versões & Distribuição',
                                              icon: Icons.system_update_rounded,
                                              isSelected: currentPath.contains('/autoflow/versoes'),
                                              rota: '/alinhamento/operacao/plataformas/autoflow/versoes',
                                            ),
                                            _subItem(
                                              label: 'Relatórios',
                                              icon: Icons.analytics_outlined,
                                              isSelected: currentPath.contains('/autoflow/relatorios'),
                                              rota: '/alinhamento/operacao/plataformas/autoflow/relatorios',
                                            ),
                                            _subItem(
                                              label: 'Financeiro',
                                              icon: Icons.account_balance_wallet_outlined,
                                              isSelected: currentPath.contains('/autoflow/financeiro'),
                                              rota: '/alinhamento/operacao/plataformas/autoflow/financeiro',
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                    _subAccordionHeader(
                                      label: 'Triforce',
                                      icon: Icons.auto_awesome_rounded,
                                      ecosystem: 'alinhamento',
                                      fallbackAsset: 'assets/icons/trident.png',
                                      isExpanded: _triforceExpanded,
                                      cor: const Color(0xFFA855F7),
                                      onToggle: () => setState(
                                        () => _triforceExpanded = !_triforceExpanded,
                                      ),
                                    ),
                                    if (_triforceExpanded) ...[
                                      Padding(
                                        padding: const EdgeInsets.only(left: 14),
                                        child: Column(
                                          children: [
                                            _subItem(
                                              label: 'Usuários',
                                              icon: Icons.people_outline_rounded,
                                              isSelected: currentPath.contains('/triforce/usuarios'),
                                              rota: '/alinhamento/operacao/plataformas/triforce/usuarios',
                                            ),
                                            _subItem(
                                              label: 'Planos',
                                              icon: Icons.workspace_premium_rounded,
                                              isSelected: currentPath.contains('/triforce/planos'),
                                              rota: '/alinhamento/operacao/plataformas/triforce/planos',
                                            ),
                                            _subItem(
                                              label: 'Logs de Erros',
                                              icon: Icons.bug_report_outlined,
                                              isSelected: currentPath.contains('/triforce/logs-erros'),
                                              rota: '/alinhamento/operacao/plataformas/triforce/logs-erros',
                                            ),
                                            _subItem(
                                              label: 'Instalações do App',
                                              icon: Icons.install_mobile_outlined,
                                              isSelected: currentPath.contains('/triforce/instalacoes'),
                                              rota: '/alinhamento/operacao/plataformas/triforce/instalacoes',
                                            ),
                                            _subItem(
                                              label: 'Marca',
                                              icon: Icons.brush_rounded,
                                              isSelected: currentPath.contains('/triforce/marca'),
                                              rota: '/alinhamento/operacao/plataformas/triforce/marca',
                                            ),
                                            _subItem(
                                              label: 'Versões & Distribuição',
                                              icon: Icons.system_update_rounded,
                                              isSelected: currentPath.contains('/triforce/versoes'),
                                              rota: '/alinhamento/operacao/plataformas/triforce/versoes',
                                            ),
                                            _subItem(
                                              label: 'Relatórios',
                                              icon: Icons.analytics_outlined,
                                              isSelected: currentPath.contains('/triforce/relatorios'),
                                              rota: '/alinhamento/operacao/plataformas/triforce/relatorios',
                                            ),
                                            _subItem(
                                              label: 'Financeiro',
                                              icon: Icons.account_balance_wallet_outlined,
                                              isSelected: currentPath.contains('/triforce/financeiro'),
                                              rota: '/alinhamento/operacao/plataformas/triforce/financeiro',
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                    _subAccordionHeader(
                                      label: 'CorretorLink',
                                      icon: Icons.real_estate_agent_rounded,
                                      ecosystem: 'corretor_link',
                                      isExpanded: _corretorExpanded,
                                      cor: const Color(0xFF10B981),
                                      onToggle: () => setState(
                                        () => _corretorExpanded = !_corretorExpanded,
                                      ),
                                    ),
                                    if (_corretorExpanded) ...[
                                      Padding(
                                        padding: const EdgeInsets.only(left: 14),
                                        child: Column(
                                          children: [
                                            _subItem(
                                              label: 'Imóveis, Leads & Visitas',
                                              icon: Icons.real_estate_agent_rounded,
                                              isSelected: currentPath.contains('/corretorlink/operacao'),
                                              rota: '/alinhamento/operacao/plataformas/corretorlink/operacao',
                                            ),
                                            _subItem(
                                              label: 'Usuários',
                                              icon: Icons.people_outline_rounded,
                                              isSelected: currentPath.contains('/corretorlink/usuarios'),
                                              rota: '/alinhamento/operacao/plataformas/corretorlink/usuarios',
                                            ),
                                            _subItem(
                                              label: 'Planos',
                                              icon: Icons.workspace_premium_rounded,
                                              isSelected: currentPath.contains('/corretorlink/planos'),
                                              rota: '/alinhamento/operacao/plataformas/corretorlink/planos',
                                            ),
                                            _subItem(
                                              label: 'Marca',
                                              icon: Icons.palette_outlined,
                                              isSelected: currentPath.contains('/corretorlink/marca'),
                                              rota: '/alinhamento/operacao/plataformas/corretorlink/marca',
                                            ),
                                            _subItem(
                                              label: 'Versões & Distribuição',
                                              icon: Icons.system_update_rounded,
                                              isSelected: currentPath.contains('/corretorlink/versoes'),
                                              rota: '/alinhamento/operacao/plataformas/corretorlink/versoes',
                                            ),
                                            _subItem(
                                              label: 'Relatórios',
                                              icon: Icons.analytics_outlined,
                                              isSelected: currentPath.contains('/corretorlink/relatorios'),
                                              rota: '/alinhamento/operacao/plataformas/corretorlink/relatorios',
                                            ),
                                            _subItem(
                                              label: 'Financeiro',
                                              icon: Icons.account_balance_wallet_outlined,
                                              isSelected: currentPath.contains('/corretorlink/financeiro'),
                                              rota: '/alinhamento/operacao/plataformas/corretorlink/financeiro',
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                    _subAccordionHeader(
                                      label: 'BioFlow',
                                      icon: Icons.nfc_rounded,
                                      ecosystem: 'bioflow',
                                      isExpanded: _bioflowExpanded,
                                      cor: const Color(0xFF8B5CF6),
                                      onToggle: () => setState(
                                        () => _bioflowExpanded = !_bioflowExpanded,
                                      ),
                                    ),
                                    if (_bioflowExpanded) ...[
                                      Padding(
                                        padding: const EdgeInsets.only(left: 12.0),
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.stretch,
                                          children: [
                                            _subItem(
                                              label: 'BioSites',
                                              icon: Icons.web_rounded,
                                              isSelected: currentPath.contains('/bioflow/biosites'),
                                              rota: '/alinhamento/operacao/plataformas/bioflow/biosites',
                                            ),
                                            _subItem(
                                              label: 'Plaquinhas NFC',
                                              icon: Icons.nfc_rounded,
                                              isSelected: currentPath.contains('/bioflow/plaquinhas'),
                                              rota: '/alinhamento/operacao/plataformas/bioflow/plaquinhas',
                                            ),
                                            _subItem(
                                              label: 'Análises',
                                              icon: Icons.insights_rounded,
                                              isSelected: currentPath.contains('/bioflow/analises'),
                                              rota: '/alinhamento/operacao/plataformas/bioflow/analises',
                                            ),
                                            _subItem(
                                              label: 'Usuários',
                                              icon: Icons.people_outline_rounded,
                                              isSelected: currentPath.contains('/bioflow/usuarios'),
                                              rota: '/alinhamento/operacao/plataformas/bioflow/usuarios',
                                            ),
                                            _subItem(
                                              label: 'Planos',
                                              icon: Icons.workspace_premium_rounded,
                                              isSelected: currentPath.contains('/bioflow/planos'),
                                              rota: '/alinhamento/operacao/plataformas/bioflow/planos',
                                            ),
                                            _subItem(
                                              label: 'Marca',
                                              icon: Icons.palette_outlined,
                                              isSelected: currentPath.contains('/bioflow/marca'),
                                              rota: '/alinhamento/operacao/plataformas/bioflow/marca',
                                            ),
                                            _subItem(
                                              label: 'Versões & Distribuição',
                                              icon: Icons.system_update_rounded,
                                              isSelected: currentPath.contains('/bioflow/versoes'),
                                              rota: '/alinhamento/operacao/plataformas/bioflow/versoes',
                                            ),
                                            _subItem(
                                              label: 'Relatórios',
                                              icon: Icons.analytics_outlined,
                                              isSelected: currentPath.contains('/bioflow/relatorios'),
                                              rota: '/alinhamento/operacao/plataformas/bioflow/relatorios',
                                            ),
                                            _subItem(
                                              label: 'Financeiro',
                                              icon: Icons.account_balance_wallet_outlined,
                                              isSelected: currentPath.contains('/bioflow/financeiro'),
                                              rota: '/alinhamento/operacao/plataformas/bioflow/financeiro',
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                    _subItem(
                                      label: 'Logs de Erros',
                                      icon: Icons.bug_report_outlined,
                                      isSelected: currentPath.contains('/plataformas/logs-erros'),
                                      rota: '/alinhamento/operacao/plataformas/logs-erros',
                                    ),
                                    _subItem(
                                      label: 'Instalações do App',
                                      icon: Icons.install_mobile_outlined,
                                      isSelected: currentPath.contains('/plataformas/instalacoes'),
                                      rota: '/alinhamento/operacao/plataformas/instalacoes',
                                    ),
                                    _subItem(
                                      label: 'Ambiente de Teste',
                                      icon: Icons.science_rounded,
                                      isSelected: currentPath.contains('/plataformas/ambiente-teste'),
                                      rota: '/alinhamento/operacao/plataformas/ambiente-teste',
                                    ),
                                    _subItem(
                                      label: 'Gerenciamento de Sites',
                                      icon: Icons.language_rounded,
                                      isSelected: currentPath.contains('/plataformas/sites'),
                                      rota: '/alinhamento/operacao/plataformas/sites',
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],

                  const SizedBox(height: 8),
                  // ── NEGÓCIO (Acordeão) ──
                  _buildSectionHeader('NEGÓCIO'),
                  // 1) Gestão do Negócio / INFRA IA com 12 Áreas
                  _drawerAccordionHeader(
                    icon: Icons.smart_toy_rounded,
                    label: 'INFRA IA (Gestão)',
                    badge: '${_businessSubItems.length} ÁREAS',
                    isExpanded: _businessExpanded,
                    isActive: currentPath == '/alinhamento/business/precificacao' ||
                        currentPath == '/alinhamento/business/relatorios' ||
                        currentPath == '/alinhamento/business' &&
                        activeAba != 13 &&
                        activeAba != 2 &&
                        activeAba != 15 &&
                        activeAba != 16,
                    cor: const Color(0xFFA78BFA),
                    onToggle: () => setState(() => _businessExpanded = !_businessExpanded),
                    onPrimaryTap: () {
                      Navigator.pop(context);
                      context.go('/alinhamento/business?aba=9');
                    },
                  ),
                  if (_businessExpanded) ...[
                    Padding(
                      padding: const EdgeInsets.only(left: 20, top: 2, bottom: 4),
                      child: Container(
                        decoration: BoxDecoration(
                          border: Border(
                            left: BorderSide(
                              color: brandColor.withValues(alpha: 0.35),
                              width: 1.5,
                            ),
                          ),
                        ),
                        child: Column(
                          children: [
                            for (final sub in _businessSubItems)
                              _subItem(
                                label: sub.label,
                                icon: sub.icon,
                                isSelected: sub.aba == 18
                                    ? currentPath == '/alinhamento/business/precificacao'
                                    : sub.aba == 19
                                        ? currentPath == '/alinhamento/business/relatorios'
                                        : currentPath == '/alinhamento/business' && activeAba == sub.aba,
                                rota: sub.aba == 18
                                    ? '/alinhamento/business/precificacao'
                                    : sub.aba == 19
                                        ? '/alinhamento/business/relatorios'
                                        : '/alinhamento/business?aba=${sub.aba}',
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],

                  // 2) Marketing com 3 Telas (Conteúdos, Imagens de Marketing e Links)
                  _drawerAccordionHeader(
                    icon: Icons.campaign_rounded,
                    label: 'Marketing',
                    badge: '3 TELAS',
                    isExpanded: _marketingExpanded,
                    isActive: (currentPath == '/alinhamento/business' && activeAba == 16) ||
                        currentPath == '/alinhamento/business/imagens-marketing' ||
                        currentPath == '/alinhamento/business/links',
                    cor: const Color(0xFFEC4899),
                    onToggle: () => setState(() => _marketingExpanded = !_marketingExpanded),
                    onPrimaryTap: () {
                      Navigator.pop(context);
                      context.go('/alinhamento/business?aba=16');
                    },
                  ),
                  if (_marketingExpanded) ...[
                    Padding(
                      padding: const EdgeInsets.only(left: 20, top: 2, bottom: 4),
                      child: Container(
                        decoration: BoxDecoration(
                          border: Border(
                            left: BorderSide(
                              color: const Color(0xFFEC4899).withValues(alpha: 0.35),
                              width: 1.5,
                            ),
                          ),
                        ),
                        child: Column(
                          children: [
                            for (final sub in _marketingSubItems)
                              _subItem(
                                label: sub.label,
                                icon: sub.icon,
                                isSelected: currentPath == '/alinhamento/business' && activeAba == sub.aba,
                                rota: '/alinhamento/business?aba=${sub.aba}',
                              ),
                            _subItem(
                              label: 'Imagens de Marketing',
                              icon: Icons.photo_library_rounded,
                              isSelected: currentPath == '/alinhamento/business/imagens-marketing',
                              rota: '/alinhamento/business/imagens-marketing',
                            ),
                            _subItem(
                              label: 'Links',
                              icon: Icons.link_rounded,
                              isSelected: currentPath == '/alinhamento/business/links',
                              rota: '/alinhamento/business/links',
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],

                  // 3) Financeiro Operação com 5 Telas
                  _drawerAccordionHeader(
                    icon: Icons.account_balance_wallet_rounded,
                    label: 'Financeiro Operação',
                    badge: '5 TELAS',
                    isExpanded: _bizFinanceiroExpanded,
                    isActive: currentPath == '/alinhamento/business' && (activeAba == 13 || activeAba == 2),
                    cor: const Color(0xFF10B981),
                    onToggle: () => setState(() => _bizFinanceiroExpanded = !_bizFinanceiroExpanded),
                    onPrimaryTap: () {
                      Navigator.pop(context);
                      context.go('/alinhamento/business?aba=13&sub=0');
                    },
                  ),
                  if (_bizFinanceiroExpanded) ...[
                    Padding(
                      padding: const EdgeInsets.only(left: 20, top: 2, bottom: 4),
                      child: Container(
                        decoration: BoxDecoration(
                          border: Border(
                            left: BorderSide(
                              color: const Color(0xFF10B981).withValues(alpha: 0.35),
                              width: 1.5,
                            ),
                          ),
                        ),
                        child: Column(
                          children: [
                            for (final sub in kBizFinanceiroSubItems)
                              _subItem(
                                label: sub.label,
                                icon: sub.icon,
                                isSelected: currentPath == '/alinhamento/business' &&
                                    activeAba == 13 &&
                                    activeSub == sub.sub,
                                rota: '/alinhamento/business?aba=13&sub=${sub.sub}',
                              ),
                            _subItem(
                              label: 'Financeiro FGA',
                              icon: Icons.account_balance_wallet_outlined,
                              isSelected: currentPath.contains('/sentinela/financeiro'),
                              rota: '/alinhamento/operacao/plataformas/sentinela/financeiro',
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],

                  // 3) Consultoria
                  _drawerItem(
                    icon: Icons.person_search_rounded,
                    label: 'Consultoria',
                    rota: '/alinhamento/consultoria',
                    isSelected: currentPath == '/alinhamento/consultoria',
                    cor: Colors.amberAccent,
                  ),

                  // 4) Configurações
                  _drawerItem(
                    icon: Icons.settings_outlined,
                    label: 'Configurações',
                    rota: '/alinhamento/config',
                    isSelected: currentPath == '/alinhamento/config',
                    cor: Colors.white70,
                  ),
                  const SizedBox(height: 16),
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
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w800,
          color: Colors.white38,
          letterSpacing: 1.1,
        ),
      ),
    );
  }

  Widget _drawerItem({
    required IconData icon,
    required String label,
    required String rota,
    required bool isSelected,
    required Color cor,
    String? badge,
  }) {
    return ListTile(
      dense: true,
      visualDensity: const VisualDensity(vertical: -2),
      leading: Icon(icon, color: isSelected ? cor : Colors.white60, size: 20),
      title: Text(
        label,
        style: TextStyle(
          fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
          color: isSelected ? cor : Colors.white,
          fontSize: 13,
        ),
      ),
      trailing: badge != null
          ? Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: cor.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: cor.withValues(alpha: 0.4)),
              ),
              child: Text(
                badge,
                style: TextStyle(
                  color: cor,
                  fontSize: 9,
                  fontWeight: FontWeight.bold,
                ),
              ),
            )
          : null,
      selected: isSelected,
      selectedTileColor: cor.withValues(alpha: 0.08),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      onTap: () {
        Navigator.pop(context);
        context.go(rota);
      },
    );
  }

  Widget _drawerAccordionHeader({
    required IconData icon,
    required String label,
    required String? badge,
    required bool isExpanded,
    required bool isActive,
    required Color cor,
    required VoidCallback onToggle,
    required VoidCallback onPrimaryTap,
  }) {
    return ListTile(
      dense: true,
      visualDensity: const VisualDensity(vertical: -2),
      leading: Icon(icon, color: isActive ? cor : Colors.white60, size: 20),
      title: Text(
        label,
        style: TextStyle(
          fontWeight: isActive ? FontWeight.bold : FontWeight.w500,
          color: isActive ? cor : Colors.white,
          fontSize: 13,
        ),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (badge != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: cor.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: cor.withValues(alpha: 0.4)),
              ),
              child: Text(
                badge,
                style: TextStyle(
                  color: cor,
                  fontSize: 9,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          const SizedBox(width: 4),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onToggle,
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: Icon(
                isExpanded
                    ? Icons.keyboard_arrow_down_rounded
                    : Icons.keyboard_arrow_right_rounded,
                size: 18,
                color: isActive ? cor : Colors.white38,
              ),
            ),
          ),
        ],
      ),
      selected: isActive,
      selectedTileColor: cor.withValues(alpha: 0.08),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      onTap: () {
        onToggle();
        onPrimaryTap();
      },
    );
  }

  Widget _subAccordionHeader({
    required String label,
    required IconData icon,
    required bool isExpanded,
    required Color cor,
    required VoidCallback onToggle,
    String? ecosystem,
    String? fallbackAsset,
  }) {
    final logos = ecosystem != null
        ? (ref.watch(ecosystemLogosProvider).asData?.value ?? const {})
        : const <String, String>{};
    final logoUrl = ecosystem != null ? logos[ecosystem] : null;
    final fallbackLeading = fallbackAsset != null
        ? ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: Image.asset(fallbackAsset, width: 17, height: 17, fit: BoxFit.contain),
          )
        : Icon(icon, color: cor, size: 17);
    final leading = (logoUrl != null && logoUrl.isNotEmpty)
        ? ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: Image.network(
              normalizeUrl(logoUrl),
              width: 17,
              height: 17,
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) => fallbackLeading,
            ),
          )
        : fallbackLeading;
    return ListTile(
      dense: true,
      visualDensity: const VisualDensity(vertical: -3),
      leading: leading,
      title: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: cor,
        ),
      ),
      trailing: Icon(
        isExpanded
            ? Icons.keyboard_arrow_down_rounded
            : Icons.keyboard_arrow_right_rounded,
        size: 16,
        color: cor,
      ),
      onTap: onToggle,
    );
  }

  Widget _subItem({
    required String label,
    required IconData icon,
    required bool isSelected,
    required String rota,
  }) {
    return ListTile(
      dense: true,
      visualDensity: const VisualDensity(vertical: -3),
      leading: Icon(
        icon,
        size: 16,
        color: isSelected ? const Color(0xFF00E5FF) : Colors.white54,
      ),
      title: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          color: isSelected ? const Color(0xFF00E5FF) : Colors.white70,
        ),
      ),
      selected: isSelected,
      selectedTileColor: const Color(0xFF00E5FF).withValues(alpha: 0.08),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      onTap: () {
        Navigator.pop(context);
        context.go(rota);
      },
    );
  }
}
