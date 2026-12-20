import 'package:flow_os/core/widgets/brand_logo_image.dart';
import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/config/app_config.dart';
import '../../../core/config/dynamic_config_service.dart'
    show appEcosystemLogoUrlProvider, appLogoUrlProvider, ecosystemLogosProvider, ecosystemNamesProvider;
import '../../../core/utils/url_helper.dart' show normalizeUrl;
import '../data/atendimento_unread.dart';
import '../data/error_logs_unread.dart';
import '../data/alinhamento_repository.dart'
    show
        alinhamentoRepositoryProvider,
        checkinMatinalFeitoProvider,
        comeceConcluidoProvider,
        lembretesProvider,
        zonaAlinhamentoProvider;
import 'alinhamento_theme.dart';
import 'infra_workspace_config.dart';
import 'assistente_bot.dart' show AssistenteFab;
import 'piramide_screen.dart' show corScore;
import 'triforce_header.dart';
import 'triforce_cerebro_nav.dart';
import 'triforce_search_dialog.dart';
import 'business_financeiro_screen.dart' show kBizFinanceiroSubItems;
import 'zona_acao_screen.dart' show abrirCheckinMatinalGlobal;
import 'checkin_matinal_screen.dart' show CheckinGate;

/// Lê `appConfigProvider` de forma segura (retorna `null` em testes sem override).
AppConfig? _maybeAppConfig(WidgetRef ref) {
  try {
    return ref.watch(appConfigProvider);
  } catch (_) {
    return null;
  }
}

/// Retorna a URI atual de forma segura mesmo fora do subtree de `RouteBase.builder` (ex.: `MaterialPageRoute`).
Uri alnCurrentUri(BuildContext context) {
  try {
    return GoRouterState.of(context).uri;
  } catch (_) {
    return GoRouter.maybeOf(context)?.routerDelegate.currentConfiguration.uri ?? Uri();
  }
}

/// [asset]: imagem colorida (assets/icons/…) no lugar do ícone, quando houver.
typedef AlnDestino = ({IconData icon, IconData selectedIcon, String label, String rota, int navIndex, String? asset});

/// Barra lateral do PC recolhida (só ícones). Fica salva no navegador/dispositivo.
class _NavRecolhida extends Notifier<bool> {
  static const _chave = 'aln_nav_recolhida';

  @override
  bool build() {
    SharedPreferences.getInstance()
        .then((p) {
          final v = p.getBool(_chave);
          if (v != null && v != state) state = v;
        })
        .catchError((_) {});
    return false;
  }

  void alternar() {
    state = !state;
    SharedPreferences.getInstance().then((p) => p.setBool(_chave, state)).catchError((_) => false);
  }
}

final alnNavRecolhidaProvider = NotifierProvider<_NavRecolhida, bool>(_NavRecolhida.new);

/// Barra lateral do PC completamente fechada/oculta. Fica salva no navegador/dispositivo.
class _NavFechada extends Notifier<bool> {
  static const _chave = 'aln_nav_fechada';

  @override
  bool build() {
    SharedPreferences.getInstance()
        .then((p) {
          final v = p.getBool(_chave);
          if (v != null && v != state) state = v;
        })
        .catchError((_) {});
    return false;
  }

  void _salvar(bool v) {
    state = v;
    SharedPreferences.getInstance().then((p) => p.setBool(_chave, v)).catchError((_) => false);
  }

  void fechar() => _salvar(true);
  void abrir() => _salvar(false);
}

final alnNavFechadaProvider = NotifierProvider<_NavFechada, bool>(_NavFechada.new);

Widget navSaudeBarra(int saude) {
  final cor = corScore(saude);
  return Tooltip(
    message: '$saude%',
    child: SizedBox(
      width: 28,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: LinearProgressIndicator(
          value: (saude / 100).clamp(0.0, 1.0),
          minHeight: 4,
          backgroundColor: kAlnBorder,
          valueColor: AlwaysStoppedAnimation<Color>(cor),
        ),
      ),
    ),
  );
}

/// Ícone de um destino: a imagem (quando há) ou o ícone do Material.
Widget alnIconeDestino(AlnDestino d, {required bool ativo, required Color cor, double size = 20}) {
  if (d.asset != null) {
    return Opacity(
      opacity: ativo ? 1 : 0.8,
      child: Image.asset(d.asset!, width: size + 2, height: size + 2, fit: BoxFit.contain),
    );
  }
  return Icon(ativo ? d.selectedIcon : d.icon, color: cor, size: size);
}

/// Navegação principal do Triforce: (Comece aqui) · Alinhamento · Ação · Planner · Financeiro · Revisão ·
/// Bem-estar · 2º Cérebro (· Configurações no PC).
/// [index] mantém a numeração antiga das telas: 5 = Bem-estar; 6 = Planner; 7 = Ação; 8 = 2º Cérebro; 9 = Revisão;
/// 10 = Comece aqui; 11 = Planner Financeiro; 12 = Configurações; qualquer outro valor destaca a Zona.
class AlnBottomNav extends ConsumerWidget {
  final int index;
  const AlnBottomNav({super.key, required this.index});

  static const zona = 0;
  static const bemEstar = 5;
  static const planner = 6;
  static const acao = 7;
  static const cerebro = 8;
  static const revisao = 9;
  static const comece = 10;
  static const financeiro = 11;
  static const config = 12;
  static const business = 13;
  static const mentor = 14;
  static const inicio = 15;
  static const memoria = 16;
  static const operacao = 17;
  static const consultoria = 18;
  static const bizFinanceiro = 19;
  static const playbook = 20;
  static const marketing = 21;
  static const vps = 22;
  static const plataformas = 23;
  static const produtos = 24;
  static const iptv = 25;
  static const infraIa = 26;

  /// "Comece aqui" fica fixo no topo da navegação até o onboarding ser concluído.
  static List<AlnDestino> destinos({required bool comeceAqui, required bool desktop}) => [
    (
      icon: Icons.home_outlined,
      selectedIcon: Icons.home_rounded,
      label: 'Início',
      rota: '/alinhamento/inicio',
      navIndex: inicio,
      asset: null,
    ),
    (
      icon: Icons.auto_awesome_outlined,
      selectedIcon: Icons.auto_awesome,
      label: 'Jarvis',
      rota: '/alinhamento/mentor',
      navIndex: mentor,
      asset: null,
    ),
    if (comeceAqui)
      (
        icon: Icons.flag_outlined,
        selectedIcon: Icons.flag_rounded,
        label: 'Comece aqui',
        rota: '/alinhamento/comece?ver=1',
        navIndex: comece,
        asset: 'assets/icons/comeceaqui.png',
      ),
    if (desktop)
      (
        icon: Icons.bookmarks_outlined,
        selectedIcon: Icons.bookmarks,
        label: 'Memória',
        rota: '/alinhamento/memoria',
        navIndex: memoria,
        asset: null,
      ),
    (
      icon: Icons.explore_outlined,
      selectedIcon: Icons.explore_rounded,
      label: 'Alinhamento',
      rota: '/alinhamento/zona',
      navIndex: zona,
      asset: 'assets/icons/alinhamento.png',
    ),
    (
      icon: Icons.sports_martial_arts_outlined,
      selectedIcon: Icons.sports_martial_arts_rounded,
      label: 'Ação',
      rota: '/alinhamento/acao',
      navIndex: acao,
      asset: 'assets/icons/swords.png',
    ),
    (
      icon: Icons.bolt_outlined,
      selectedIcon: Icons.bolt_rounded,
      label: 'Planner',
      rota: '/alinhamento/planner',
      navIndex: planner,
      asset: 'assets/icons/diary.png',
    ),
    (
      icon: Icons.account_balance_wallet_outlined,
      selectedIcon: Icons.account_balance_wallet_rounded,
      label: 'Financeiro',
      rota: '/alinhamento/planner-financeiro',
      navIndex: financeiro,
      asset: 'assets/icons/money-bag.png',
    ),
    (
      icon: Icons.autorenew_outlined,
      selectedIcon: Icons.autorenew_rounded,
      label: 'Revisão',
      rota: '/alinhamento/revisao',
      navIndex: revisao,
      asset: 'assets/icons/hourglass.png',
    ),
    (
      icon: Icons.self_improvement_outlined,
      selectedIcon: Icons.self_improvement_rounded,
      label: 'Bem-estar',
      rota: '/alinhamento/bem-estar',
      navIndex: bemEstar,
      asset: 'assets/icons/physical-wellbeing.png',
    ),
    (
      icon: Icons.psychology_outlined,
      selectedIcon: Icons.psychology_rounded,
      label: 'Segundo Cérebro',
      rota: '/alinhamento/cerebro',
      navIndex: cerebro,
      asset: 'assets/icons/segundocerebor.png',
    ),
    (
      icon: Icons.forum_outlined,
      selectedIcon: Icons.forum_rounded,
      label: 'Operação',
      rota: '/alinhamento/operacao/atendimento',
      navIndex: operacao,
      asset: null,
    ),
    if (desktop)
      (
        icon: Icons.smart_toy_outlined,
        selectedIcon: Icons.smart_toy_rounded,
        label: 'INFRA IA',
        rota: '/alinhamento/business',
        navIndex: business,
        asset: 'assets/icons/ai.png',
      ),
    if (desktop)
      (
        icon: Icons.campaign_outlined,
        selectedIcon: Icons.campaign_rounded,
        label: 'Marketing',
        rota: '/alinhamento/business?aba=16',
        navIndex: marketing,
        asset: null,
      ),
    if (desktop)
      (
        icon: Icons.account_balance_wallet_outlined,
        selectedIcon: Icons.account_balance_wallet_rounded,
        label: 'Financeiro Operação',
        rota: '/alinhamento/business?aba=13&sub=0',
        navIndex: bizFinanceiro,
        asset: 'assets/icons/money-bag.png',
      ),
    if (desktop)
      (
        icon: Icons.person_search_outlined,
        selectedIcon: Icons.person_search_rounded,
        label: 'Consultoria',
        rota: '/alinhamento/consultoria',
        navIndex: consultoria,
        asset: 'assets/icons/consultant.png',
      ),
    if (desktop)
      (
        icon: Icons.inventory_2_outlined,
        selectedIcon: Icons.inventory_2_rounded,
        label: 'Produtos',
        rota: '/alinhamento/business/produtos',
        navIndex: produtos,
        asset: null,
      ),
    if (desktop)
      (
        icon: Icons.settings_outlined,
        selectedIcon: Icons.settings_rounded,
        label: 'Configurações',
        rota: '/alinhamento/configuracoes',
        navIndex: config,
        asset: 'assets/icons/cogwheel.png',
      ),
  ];

  static int selecionado(List<AlnDestino> ds, int index) {
    final i = ds.indexWhere((d) => d.navIndex == index);
    return i >= 0 ? i : ds.indexWhere((d) => d.navIndex == zona);
  }

  static void ir(BuildContext context, String rota) {
    final atual = alnCurrentUri(context).path;
    if (atual != Uri.parse(rota).path) context.go(rota);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Navbar inferior removida: no PC a navegação fica na lateral (AlnSideNav /
    // AlnScaffold) e no celular no menu (hambúrguer) do topo.
    // ignore_for_file: dead_code
    const ocultarNavInferior = true;
    if (ocultarNavInferior || MediaQuery.sizeOf(context).width >= 800) {
      return const SizedBox.shrink();
    }
    final concluido = ref.watch(comeceConcluidoProvider).asData?.value ?? true;
    final brandColor = _maybeAppConfig(ref)?.primaryColor ?? kAlnPrimary;
    final ds = destinos(comeceAqui: !concluido, desktop: false);

    // No celular: só ícones, em faixa rolável na horizontal para caberem todos
    // os itens (NavigationBar espremia/cortava quando há mais de ~6 destinos).
    return _AlnMobileNavStrip(
      destinos: ds,
      selecionado: selecionado(ds, index),
      brandColor: brandColor,
      onTap: (i) => ds[i].navIndex == cerebro
          ? abrirMenuCerebro(context)
          : ir(context, ds[i].rota),
    );
  }
}

/// Barra inferior do celular: ícones de largura fixa, rolagem horizontal e
/// rolagem automática até o item selecionado.
class _AlnMobileNavStrip extends StatefulWidget {
  final List<AlnDestino> destinos;
  final int selecionado;
  final Color brandColor;
  final void Function(int) onTap;

  const _AlnMobileNavStrip({
    required this.destinos,
    required this.selecionado,
    required this.brandColor,
    required this.onTap,
  });

  @override
  State<_AlnMobileNavStrip> createState() => _AlnMobileNavStripState();
}

class _AlnMobileNavStripState extends State<_AlnMobileNavStrip> {
  static const double _itemW = 60;
  final ScrollController _ctrl = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _centralizar(animar: false));
  }

  @override
  void didUpdateWidget(covariant _AlnMobileNavStrip old) {
    super.didUpdateWidget(old);
    if (old.selecionado != widget.selecionado) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _centralizar());
    }
  }

  void _centralizar({bool animar = true}) {
    if (!mounted || !_ctrl.hasClients) return;
    final viewport = _ctrl.position.viewportDimension;
    final alvo = (widget.selecionado * _itemW + _itemW / 2 - viewport / 2)
        .clamp(0.0, _ctrl.position.maxScrollExtent);
    if (animar) {
      _ctrl.animateTo(alvo,
          duration: const Duration(milliseconds: 220), curve: Curves.easeOutCubic);
    } else {
      _ctrl.jumpTo(alvo);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ds = widget.destinos;
    // Poucos itens: distribui na largura toda; muitos: largura fixa + rolagem.
    final largura = MediaQuery.sizeOf(context).width;
    final itemW = ds.length * _itemW < largura ? largura / ds.length : _itemW;
    return Material(
      color: kAlnSurface,
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 56,
          child: ListView.builder(
            controller: _ctrl,
            scrollDirection: Axis.horizontal,
            itemCount: ds.length,
            itemExtent: itemW,
            itemBuilder: (_, i) {
              final d = ds[i];
              final ativo = i == widget.selecionado;
              return Tooltip(
                message: d.label,
                child: InkResponse(
                  onTap: () => widget.onTap(i),
                  radius: 28,
                  child: Center(
                    child: Container(
                      width: 48,
                      height: 32,
                      decoration: BoxDecoration(
                        color: ativo
                            ? widget.brandColor.withValues(alpha: 0.3)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      alignment: Alignment.center,
                      child: alnIconeDestino(
                        d,
                        ativo: ativo,
                        cor: ativo
                            ? Colors.white
                            : (d.navIndex == AlnBottomNav.comece ? kAlnGold : kAlnTextSec),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Item da barra lateral do PC: hover, destaque do ativo e modo recolhido (só ícone + tooltip).
class _AlnSideNavItem extends ConsumerStatefulWidget {
  final AlnDestino destino;
  final bool isSelected;
  final bool recolhida;
  final VoidCallback onTap;
  final Widget? trailing;
  final String? badge;
  final int? saude;

  const _AlnSideNavItem({
    required this.destino,
    required this.isSelected,
    required this.recolhida,
    required this.onTap,
    this.trailing,
    this.badge,
    this.saude,
  });

  @override
  ConsumerState<_AlnSideNavItem> createState() => _AlnSideNavItemState();
}

class _AlnSideNavItemState extends ConsumerState<_AlnSideNavItem> {
  bool _hovered = false;

  void _ensureVisible() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Scrollable.ensureVisible(
        context,
        alignment: 0.45,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
      );
    });
  }

  @override
  void initState() {
    super.initState();
    if (widget.isSelected) _ensureVisible();
  }

  @override
  void didUpdateWidget(covariant _AlnSideNavItem oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isSelected && !oldWidget.isSelected) _ensureVisible();
  }

  @override
  Widget build(BuildContext context) {
    final active = widget.isSelected;
    final d = widget.destino;
    final brandColor = _maybeAppConfig(ref)?.primaryColor ?? kAlnPrimary;
    final lightAccent = Color.lerp(brandColor, Colors.white, 0.35) ?? brandColor;
    final bg = active
        ? brandColor.withValues(alpha: 0.16)
        : (_hovered ? Colors.white.withValues(alpha: 0.05) : Colors.transparent);
    final borderColor = active ? brandColor.withValues(alpha: 0.38) : (_hovered ? kAlnBorder : Colors.transparent);
    final iconColor = active ? lightAccent : (_hovered ? Colors.white : kAlnTextSec);
    final textColor = active || _hovered ? Colors.white : kAlnTextSec;
    final icone = alnIconeDestino(d, ativo: active || _hovered, cor: iconColor, size: 16);

    final item = MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOut,
          margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
          padding: EdgeInsets.symmetric(horizontal: widget.recolhida ? 0 : 8, vertical: 5),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: borderColor, width: 1),
          ),
          child: widget.recolhida
              ? Center(child: icone)
              : Row(
                  children: [
                    icone,
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        d.label,
                        style: alnText(11.5, weight: active ? FontWeight.w700 : FontWeight.w500, color: textColor),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (widget.saude != null) ...[
                      navSaudeBarra(widget.saude!),
                      const SizedBox(width: 5),
                    ],
                    if (widget.badge != null) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                        decoration: BoxDecoration(
                          color: brandColor.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          widget.badge!,
                          style: alnText(7.5, weight: FontWeight.w800, color: lightAccent),
                        ),
                      ),
                      const SizedBox(width: 3),
                    ],
                    if (widget.trailing != null) widget.trailing!,
                  ],
                ),
        ),
      ),
    );
    return widget.recolhida && !_AlnRailFlyoutScope.active(context)
        ? Tooltip(message: d.label, waitDuration: const Duration(milliseconds: 300), child: item)
        : item;
  }
}

/// Subitem do menu lateral com ícone compacto, destaque de ativo e hover.
class _AlnSubNavItem extends ConsumerStatefulWidget {
  final String label;
  final IconData icon;
  final String? asset;
  final Widget? leading;
  final Widget? trailing;
  final bool isSelected;
  final VoidCallback onTap;
  final int? saude;

  const _AlnSubNavItem({
    required this.label,
    required this.icon,
    this.asset,
    this.leading,
    this.trailing,
    required this.isSelected,
    required this.onTap,
    this.saude,
  });

  @override
  ConsumerState<_AlnSubNavItem> createState() => _AlnSubNavItemState();
}

class _AlnSubNavItemState extends ConsumerState<_AlnSubNavItem> {
  bool _hovered = false;

  void _ensureVisible() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Scrollable.ensureVisible(
        context,
        alignment: 0.45,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
      );
    });
  }

  @override
  void initState() {
    super.initState();
    if (widget.isSelected) _ensureVisible();
  }

  @override
  void didUpdateWidget(covariant _AlnSubNavItem oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isSelected && !oldWidget.isSelected) _ensureVisible();
  }

  @override
  Widget build(BuildContext context) {
    final active = widget.isSelected;
    final brandColor = _maybeAppConfig(ref)?.primaryColor ?? kAlnPrimary;
    final lightAccent = Color.lerp(brandColor, Colors.white, 0.35) ?? brandColor;
    final bg = active
        ? brandColor.withValues(alpha: 0.16)
        : (_hovered ? Colors.white.withValues(alpha: 0.05) : Colors.transparent);
    final borderColor = active ? brandColor.withValues(alpha: 0.35) : Colors.transparent;
    final iconColor = active ? lightAccent : (_hovered ? Colors.white : kAlnTextSec);
    final textColor = active || _hovered ? Colors.white : kAlnTextSec;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          margin: const EdgeInsets.only(left: 6, top: 1, bottom: 1, right: 6),
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4.5),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(6),
            border: active ? Border.all(color: borderColor, width: 1) : null,
          ),
          child: Row(
            children: [
              if (widget.leading != null)
                widget.leading!
              else if (widget.asset != null)
                Opacity(
                  opacity: active || _hovered ? 1.0 : 0.85,
                  child: Image.asset(
                    widget.asset!,
                    width: 13,
                    height: 13,
                    fit: BoxFit.contain,
                  ),
                )
              else
                Icon(widget.icon, size: 12, color: iconColor),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  widget.label,
                  style: alnText(
                    10.5,
                    weight: active ? FontWeight.w700 : FontWeight.w500,
                    color: textColor,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (widget.saude != null) ...[
                const SizedBox(width: 6),
                navSaudeBarra(widget.saude!),
              ],
              if (widget.trailing != null) ...[
                const SizedBox(width: 4),
                widget.trailing!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Barra lateral de navegação para PC / Telas Largas (>= 800px). Recolhível: 196 px ↔ 64 px (só ícones).
class AlnSideNav extends ConsumerStatefulWidget {
  final int index;

  /// `true` quando usada dentro do Drawer do celular/PWA: mesma navegação do PC,
  /// sempre expandida, com largura do drawer e fechando ao navegar.
  final bool emDrawer;
  const AlnSideNav({super.key, required this.index, this.emDrawer = false});

  @override
  ConsumerState<AlnSideNav> createState() => _AlnSideNavState();
}

class _AlnSideNavState extends ConsumerState<AlnSideNav> {
  String? _uriInicial;

  /// Fecha o drawer quando a rota muda (toque em qualquer item do menu).
  void _fecharDrawerSeRotaMudou() {
    if (!widget.emDrawer) return;
    final atual = alnCurrentUri(context).toString();
    if (_uriInicial != null && _uriInicial != atual) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final sc = Scaffold.maybeOf(context);
        if (sc != null && sc.isDrawerOpen) sc.closeDrawer();
      });
    }
    _uriInicial = atual;
  }

  /// Posição da rolagem compartilhada entre páginas: cada rota recria a sidebar,
  /// e sem isso ela voltaria ao topo (e itens abaixo da dobra nem seriam montados).
  static double _savedScrollOffset = 0;
  late final ScrollController _sideScroll = ScrollController(initialScrollOffset: _savedScrollOffset)
    ..addListener(() {
      if (_sideScroll.hasClients) _savedScrollOffset = _sideScroll.offset;
    });
  bool _alinhamentoExpanded = false;
  bool _alinhamentoBancoDadosExpanded = false;
  bool _alinhamentoFerramentasExpanded = false;
  bool _acaoExpanded = false;
  bool _financeiroExpanded = false;
  bool _revisaoExpanded = false;
  bool _bemEstarExpanded = false;
  bool _businessExpanded = false;
  bool _bizFinanceiroExpanded = false;
  bool _marketingExpanded = false;
  bool _operacaoExpanded = false;
  bool _empresaExpanded = false;
  bool _posicionamentoExpanded = false;
  bool _plataformasExpanded = false;
  bool _fitflowExpanded = false;
  bool _sentinelaExpanded = false;
  bool _agendaExpanded = false;
  bool _autoflowExpanded = false;
  bool _conectaplayExpanded = false;
  bool _triforceExpanded = false;
  bool _corretorExpanded = false;
  bool _bioflowExpanded = false;
  bool _infraIaExpanded = false;
  bool _imobgrowthExpanded = false;
  bool _imobInfraExpanded = false;
  bool _imobAppsExpanded = false;
  /// Grupos abertos das infras geradas por config: `<key>` (a infra) e `<key>:infra` (as camadas).
  final Set<String> _infraOpen = {};

  /// Nome da infra no menu: o salvo em Marca (Brand Studio) ou o padrão da config.
  String _infraName(InfraWorkspaceConfig cfg) {
    final eco = cfg.brandEcosystem;
    final name = eco == null ? null : ref.watch(ecosystemNamesProvider).asData?.value[eco];
    return (name != null && name.isNotEmpty) ? name : cfg.label;
  }

  /// Logo da infra (Brand Studio) no lugar do ícone; sem logo salva, devolve nulo e vale o ícone.
  Widget? _infraLogo(InfraWorkspaceConfig cfg) {
    final eco = cfg.brandEcosystem;
    final url = eco == null ? null : ref.watch(ecosystemLogosProvider).asData?.value[eco];
    if (url == null || url.isEmpty) return null;
    return ClipRRect(
      borderRadius: BorderRadius.circular(3),
      child: BrandLogoImage(
        url,
        width: 14,
        height: 14,
        fit: BoxFit.contain,
        errorWidget: Icon(cfg.icon, size: 12, color: kAlnTextSec),
      ),
    );
  }

  /// Menu das infras geradas por [InfraWorkspaceConfig.screens]: uma entrada nova na config
  /// aparece aqui sem mexer neste arquivo.
  List<Widget> _generatedInfraRail(BuildContext context, String currentPath) {
    Icon chevron(bool open) => Icon(
          open ? Icons.keyboard_arrow_down_rounded : Icons.keyboard_arrow_right_rounded,
          size: 14,
          color: kAlnTextSec,
        );
    void toggle(String k) => setState(() => _infraOpen.contains(k) ? _infraOpen.remove(k) : _infraOpen.add(k));

    return [
      for (final cfg in InfraWorkspaceConfig.generated) ...[
        _AlnSubNavItem(
          label: _infraName(cfg),
          icon: cfg.icon,
          leading: _infraLogo(cfg),
          trailing: chevron(_infraOpen.contains(cfg.key)),
          isSelected: currentPath.contains('/infra-ia/${cfg.key}') && !_infraOpen.contains(cfg.key),
          onTap: () => toggle(cfg.key),
        ),
        if (_infraOpen.contains(cfg.key))
          Padding(
            padding: const EdgeInsets.only(left: 12.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final s in cfg.screens)
                  if (s == InfraScreen.infraestrutura) ...[
                    _AlnSubNavItem(
                      label: s.label,
                      icon: s.icon,
                      trailing: chevron(_infraOpen.contains('${cfg.key}:infra')),
                      isSelected: currentPath.startsWith('${cfg.basePath}/infraestrutura') &&
                          !_infraOpen.contains('${cfg.key}:infra'),
                      onTap: () => toggle('${cfg.key}:infra'),
                    ),
                    if (_infraOpen.contains('${cfg.key}:infra'))
                      Padding(
                        padding: const EdgeInsets.only(left: 12.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final (seg, label, icon) in kInfraLayers)
                              _AlnSubNavItem(
                                label: label,
                                icon: icon,
                                isSelected: currentPath == '${cfg.basePath}/infraestrutura/$seg',
                                onTap: () => context.go('${cfg.basePath}/infraestrutura/$seg'),
                              ),
                            if (cfg.hasGrillApp) ...[
                              _AlnSubNavItem(
                                label: 'Recursos',
                                icon: Icons.inventory_2_rounded,
                                trailing: chevron(_infraOpen.contains('${cfg.key}:recursos')),
                                isSelected: currentPath.startsWith('${cfg.basePath}/infraestrutura/recursos') &&
                                    !_infraOpen.contains('${cfg.key}:recursos'),
                                onTap: () => toggle('${cfg.key}:recursos'),
                              ),
                              if (_infraOpen.contains('${cfg.key}:recursos'))
                                Padding(
                                  padding: const EdgeInsets.only(left: 12.0),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.stretch,
                                    children: [
                                      for (final (seg, label, icon) in kInfraResources)
                                        _AlnSubNavItem(
                                          label: label,
                                          icon: icon,
                                          isSelected: currentPath.startsWith('${cfg.basePath}/infraestrutura/recursos/$seg'),
                                          onTap: () => context.go('${cfg.basePath}/infraestrutura/recursos/$seg'),
                                        ),
                                    ],
                                  ),
                                ),
                            ],
                          ],
                        ),
                      ),
                  ] else if (s == InfraScreen.aplicacoes) ...[
                    _AlnSubNavItem(
                      label: s.label,
                      icon: s.icon,
                      trailing: chevron(_infraOpen.contains('${cfg.key}:apps')),
                      isSelected: currentPath.startsWith('${cfg.basePath}/aplicacoes') &&
                          !_infraOpen.contains('${cfg.key}:apps'),
                      onTap: () => toggle('${cfg.key}:apps'),
                    ),
                    if (_infraOpen.contains('${cfg.key}:apps'))
                      Padding(
                        padding: const EdgeInsets.only(left: 12.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final (seg, label, icon) in kInfraApplications)
                              _AlnSubNavItem(
                                label: infraApplicationLabel(_infraName(cfg), label),
                                icon: icon,
                                isSelected: currentPath.startsWith('${cfg.basePath}/aplicacoes/$seg'),
                                onTap: () => context.go('${cfg.basePath}/aplicacoes/$seg'),
                              ),
                          ],
                        ),
                      ),
                  ] else
                    _AlnSubNavItem(
                      label: s.label,
                      icon: s.icon,
                      isSelected: s.prefix
                          ? currentPath.startsWith(cfg.screenPath(s))
                          : currentPath == cfg.screenPath(s),
                      onTap: () => context.go(cfg.screenPath(s)),
                    ),
              ],
            ),
          ),
      ],
    ];
  }

  String _navMode = 'tudo'; // 'tudo' | 'vida' | 'cerebro' | 'negocio'

  Future<void> _setNavMode(String m) async {
    setState(() => _navMode = m);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('aln_nav_mode', m);
  }

  void _fecharOutrosGrupos(String manter) {
    if (manter != 'alinhamento') _alinhamentoExpanded = false;
    if (manter != 'acao') _acaoExpanded = false;
    if (manter != 'financeiro') _financeiroExpanded = false;
    if (manter != 'revisao') _revisaoExpanded = false;
    if (manter != 'bemEstar') _bemEstarExpanded = false;
    if (manter != 'business') _businessExpanded = false;
    if (manter != 'bizFinanceiro') _bizFinanceiroExpanded = false;
    if (manter != 'marketing') _marketingExpanded = false;
    if (manter != 'operacao') _operacaoExpanded = false;
    if (manter != 'plataformas') _plataformasExpanded = false;
    if (manter != 'infraIa') _infraIaExpanded = false;
  }

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onGlobalSearchKey);
    SharedPreferences.getInstance().then((p) {
      final m = p.getString('aln_nav_mode');
      if (mounted && m != null && const {'tudo', 'vida', 'cerebro', 'negocio'}.contains(m)) {
        setState(() => _navMode = m);
      }
    });
    _alinhamentoExpanded = widget.index == AlnBottomNav.zona;
    _acaoExpanded = widget.index == AlnBottomNav.acao;
    _financeiroExpanded = widget.index == AlnBottomNav.financeiro;
    _revisaoExpanded = widget.index == AlnBottomNav.revisao;
    _bemEstarExpanded = widget.index == AlnBottomNav.bemEstar;
    _bizFinanceiroExpanded = widget.index == AlnBottomNav.bizFinanceiro;
    _marketingExpanded = widget.index == AlnBottomNav.marketing;
    _operacaoExpanded = widget.index == AlnBottomNav.operacao;
    _plataformasExpanded = widget.index == AlnBottomNav.plataformas;
    _infraIaExpanded = widget.index == AlnBottomNav.infraIa;
    // Cada infra abre só na própria rota (didChangeDependencies): outra infra não abre o ImobGrowth.
    _imobgrowthExpanded = false;
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onGlobalSearchKey);
    _sideScroll.dispose();
    super.dispose();
  }

  bool _onGlobalSearchKey(KeyEvent event) {
    if (!mounted || event is! KeyDownEvent) return false;
    final hw = HardwareKeyboard.instance;
    final isCtrlOrCmd = hw.isControlPressed || hw.isMetaPressed;
    final isAlt = hw.isAltPressed;

    final isKShortcut =
        event.logicalKey == LogicalKeyboardKey.keyK && (isCtrlOrCmd || isAlt);
    final isPShortcut =
        event.logicalKey == LogicalKeyboardKey.keyP && isCtrlOrCmd;

    final focusedWidget = FocusManager.instance.primaryFocus?.context?.widget;
    final isTypingInField = focusedWidget is EditableText;
    final isSlashShortcut =
        !isTypingInField &&
        !isCtrlOrCmd &&
        !isAlt &&
        (event.logicalKey == LogicalKeyboardKey.slash ||
            event.character == '/');

    if (isKShortcut || isPShortcut || isSlashShortcut) {
      if (!isTriforceSearchDialogOpen) {
        showTriforceSearchDialog(context);
      }
      return true;
    }
    return false;
  }

  @override
  void didUpdateWidget(covariant AlnSideNav oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.index == AlnBottomNav.zona && !_alinhamentoExpanded) {
      _alinhamentoExpanded = true;
    }
    if (widget.index == AlnBottomNav.acao && !_acaoExpanded) {
      _acaoExpanded = true;
    }
    if (widget.index == AlnBottomNav.financeiro && !_financeiroExpanded) {
      _financeiroExpanded = true;
    }
    if (widget.index == AlnBottomNav.revisao && !_revisaoExpanded) {
      _revisaoExpanded = true;
    }
    if (widget.index == AlnBottomNav.bemEstar && !_bemEstarExpanded) {
      _bemEstarExpanded = true;
    }
    if (widget.index == AlnBottomNav.bizFinanceiro && !_bizFinanceiroExpanded) {
      _bizFinanceiroExpanded = true;
    }
    if (widget.index == AlnBottomNav.marketing && !_marketingExpanded) {
      _marketingExpanded = true;
    }
    if (widget.index == AlnBottomNav.operacao && !_operacaoExpanded) {
      _operacaoExpanded = true;
    }
    if (widget.index == AlnBottomNav.plataformas && !_plataformasExpanded) {
      _plataformasExpanded = true;
    }
    if (widget.index == AlnBottomNav.infraIa && !_infraIaExpanded) {
      _infraIaExpanded = true;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _fecharDrawerSeRotaMudou();
    try {
      final currentUri = alnCurrentUri(context);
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
          path.startsWith('/alinhamento/pessoas')) {
        if (!_alinhamentoExpanded) {
          setState(() => _alinhamentoExpanded = true);
        }
        if ((path.startsWith('/alinhamento/ids') ||
                path.startsWith('/alinhamento/visoes') ||
                path.startsWith('/alinhamento/pessoas')) &&
            !_alinhamentoBancoDadosExpanded) {
          setState(() => _alinhamentoBancoDadosExpanded = true);
        }
      }
      if (path.startsWith('/alinhamento/bussola')) {
        if (!_alinhamentoExpanded) {
          setState(() => _alinhamentoExpanded = true);
        }
        if (!_alinhamentoFerramentasExpanded) {
          setState(() => _alinhamentoFerramentasExpanded = true);
        }
      }
      if (path == '/alinhamento/acao' ||
          path.startsWith('/alinhamento/dia') ||
          path.startsWith('/alinhamento/tarefas') ||
          path.startsWith('/alinhamento/habitos')) {
        if (!_acaoExpanded) {
          setState(() => _acaoExpanded = true);
        }
      }
      if (path == '/alinhamento/planner-financeiro' ||
          path == '/alinhamento/entradas' ||
          path == '/alinhamento/saidas' ||
          path == '/alinhamento/contas' ||
          path == '/alinhamento/areas-categorias' ||
          path == '/alinhamento/emprestimos' ||
          path == '/alinhamento/planejamento' ||
          path == '/alinhamento/relatorios' ||
          path == '/alinhamento/patrimonio' ||
          path == '/alinhamento/investimentos' ||
          path == '/alinhamento/rendimentos-ativos') {
        if (!_financeiroExpanded) {
          setState(() => _financeiroExpanded = true);
        }
      }
      if (path == '/alinhamento/business' ||
          path == '/alinhamento/business/nichos' ||
          path == '/alinhamento/business/precificacao' ||
          path == '/alinhamento/business/relatorios') {
        final aba = int.tryParse(currentUri.queryParameters['aba'] ?? '9') ?? 9;
        if (aba == 13 || aba == 2) {
          if (!_bizFinanceiroExpanded) {
            setState(() => _bizFinanceiroExpanded = true);
          }
        } else if (aba == 16) {
          if (!_marketingExpanded) {
            setState(() => _marketingExpanded = true);
          }
        } else {
          if (!_businessExpanded) {
            setState(() => _businessExpanded = true);
          }
        }
      } else if (currentUri.path == '/alinhamento/business/imagens-marketing' ||
          currentUri.path == '/alinhamento/business/links') {
        if (!_marketingExpanded) {
          setState(() => _marketingExpanded = true);
        }
      } else if (currentUri.path.contains('/alinhamento/operacao/vps') ||
          currentUri.path.contains('/alinhamento/operacao/monitor-vps')) {
        if (!_operacaoExpanded) {
          setState(() => _operacaoExpanded = true);
        }
      } else if (currentUri.path.startsWith('/alinhamento/operacao/infra-ia')) {
        final isImob = currentUri.path.contains('/imobgrowth');
        final isImobInfra = currentUri.path.contains('/imobgrowth/infraestrutura');
        final isImobApps = currentUri.path.contains('/imobgrowth/app') ||
            currentUri.path.contains('/imobgrowth/sites') ||
            currentUri.path.contains('/imobgrowth/logs-erros');
        // Infras geradas: abrem o grupo da infra (e o das camadas) da rota atual.
        final toOpen = <String>{
          for (final c in InfraWorkspaceConfig.generated)
            if (currentUri.path.startsWith('${c.basePath}/')) ...[
              c.key,
              if (currentUri.path.startsWith('${c.basePath}/infraestrutura')) '${c.key}:infra',
            ],
        };
        if (!_infraIaExpanded ||
            (isImob && !_imobgrowthExpanded) ||
            (isImobInfra && !_imobInfraExpanded) ||
            (isImobApps && !_imobAppsExpanded) ||
            !_infraOpen.containsAll(toOpen)) {
          setState(() {
            _infraIaExpanded = true;
            if (isImob) _imobgrowthExpanded = true;
            if (isImobInfra) _imobInfraExpanded = true;
            if (isImobApps) _imobAppsExpanded = true;
            _infraOpen.addAll(toOpen);
          });
        }
      } else if (currentUri.path.contains('/alinhamento/operacao/plataformas') ||
          currentUri.path.contains('/alinhamento/operacao/fitflow') ||
          currentUri.path.contains('/alinhamento/operacao/sentinela') ||
          currentUri.path.contains('/alinhamento/operacao/agenda') ||
          currentUri.path.startsWith('/alinhamento/business/iptv')) {
        if (!_plataformasExpanded) {
          setState(() => _plataformasExpanded = true);
        }
        if (currentUri.path.contains('/fitflow') && !_fitflowExpanded) {
          setState(() => _fitflowExpanded = true);
        }
        if (currentUri.path.contains('/sentinela') && !_sentinelaExpanded) {
          setState(() => _sentinelaExpanded = true);
        }
        if (currentUri.path.contains('/agenda') && !_agendaExpanded) {
          setState(() => _agendaExpanded = true);
        }
        if (currentUri.path.contains('/autoflow') && !_autoflowExpanded) {
          setState(() => _autoflowExpanded = true);
        }
        if ((currentUri.path.contains('/conectaplay') ||
                currentUri.path.startsWith('/alinhamento/business/iptv')) &&
            !_conectaplayExpanded) {
          setState(() => _conectaplayExpanded = true);
        }
        if (currentUri.path.contains('/triforce') && !_triforceExpanded) {
          setState(() => _triforceExpanded = true);
        }
        if (currentUri.path.contains('/corretorlink') && !_corretorExpanded) {
          setState(() => _corretorExpanded = true);
        }
        if (currentUri.path.contains('/bioflow') && !_bioflowExpanded) {
          setState(() => _bioflowExpanded = true);
        }
      } else if (currentUri.path.contains('/alinhamento/operacao')) {
        if (!_operacaoExpanded) {
          setState(() => _operacaoExpanded = true);
        }
      }
    } catch (_) {}
  }

  static const _marketingSubItems = [
    (label: 'Conteúdos', icon: Icons.post_add_rounded, asset: null as String?, aba: 16),
  ];

  static const _businessSubItems = [
    (label: 'Dashboard', icon: Icons.dashboard_rounded, asset: 'assets/icons/dashboard.png', aba: 9),
    (label: 'Mercados', icon: Icons.public, asset: 'assets/icons/mercados.png', aba: 8),
    (label: 'Nichos', icon: Icons.workspaces_rounded, asset: null as String?, aba: 17),
    (label: 'Infraestruturas', icon: Icons.hub_rounded, asset: 'assets/icons/infraestrutura.png', aba: 0),
    (label: 'Sistemas Integrados', icon: Icons.account_tree_rounded, asset: null as String?, aba: 6),
    (label: 'Agentes de IA', icon: Icons.psychology_rounded, asset: null as String?, aba: 3),
    (label: 'Mapas Estratégicos', icon: Icons.map_rounded, asset: null as String?, aba: 4),
  ];

  @override
  Widget build(BuildContext context) {
    final concluido = ref.watch(comeceConcluidoProvider).asData?.value ?? true;
    final checkinMatinalFeito = ref.watch(checkinMatinalFeitoProvider);
    final recolhidaPref = ref.watch(alnNavRecolhidaProvider);
    final recolhida = !widget.emDrawer && recolhidaPref;
    final zonaModulos = ref.watch(zonaAlinhamentoProvider).asData?.value.modulos ?? const [];
    int? saudePara(String rota, {String? rotaAlt}) {
      for (final m in zonaModulos) {
        if (m.rota == rota || (rotaAlt != null && m.rota == rotaAlt)) return m.saude;
      }
      return null;
    }
    final destinos = AlnBottomNav.destinos(comeceAqui: !concluido, desktop: true);
    final sel = AlnBottomNav.selecionado(destinos, widget.index);

    final appConfig = _maybeAppConfig(ref);
    final brandColor = appConfig?.primaryColor ?? kAlnPrimary;
    final ecosystemLogos = ref.watch(ecosystemLogosProvider).asData?.value ?? const {};
    Widget platformIcon(
      String ecosystem,
      IconData fallbackIcon, {
      String? fallbackAsset,
      Color fallbackColor = Colors.white70,
    }) {
      final fallback = fallbackAsset != null
          ? ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: Image.asset(
                fallbackAsset,
                width: 15,
                height: 15,
                fit: BoxFit.contain,
              ),
            )
          : Icon(fallbackIcon, size: 14, color: fallbackColor);
      final url = ecosystemLogos[ecosystem];
      if (url == null || url.isEmpty) return fallback;
      return ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: BrandLogoImage(
          url,
          width: 15,
          height: 15,
          fit: BoxFit.contain,
          errorWidget: fallback,
        ),
      );
    }
    final customLogoUrl =
        ref.watch(appEcosystemLogoUrlProvider) ?? ref.watch(appLogoUrlProvider);
    final brandTitle =
        (appConfig != null && appConfig.appName.isNotEmpty)
            ? appConfig.appName.toUpperCase()
            : 'TRIFORCE';

    final defaultLogo = Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            brandColor,
            Color.lerp(brandColor, const Color(0xFF6366F1), 0.35) ?? brandColor,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Padding(
        padding: const EdgeInsets.all(5),
        child: Image.asset('assets/icons/trident.png', fit: BoxFit.contain),
      ),
    );

    final logo = (customLogoUrl != null && customLogoUrl.isNotEmpty)
        ? Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: brandColor.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: brandColor.withValues(alpha: 0.45)),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: BrandLogoImage(
                customLogoUrl,
                width: 32,
                height: 32,
                fit: BoxFit.contain,
                errorWidget: defaultLogo,
              ),
            ),
          )
        : defaultLogo;

    final centralDestinos = destinos.where((d) =>
      d.navIndex == AlnBottomNav.inicio ||
      d.navIndex == AlnBottomNav.mentor ||
      d.navIndex == AlnBottomNav.memoria ||
      d.navIndex == AlnBottomNav.comece
    ).toList();

    final pilaresDestinos = destinos.where((d) =>
      d.navIndex == AlnBottomNav.zona ||
      d.navIndex == AlnBottomNav.acao ||
      d.navIndex == AlnBottomNav.planner ||
      d.navIndex == AlnBottomNav.financeiro ||
      d.navIndex == AlnBottomNav.revisao ||
      d.navIndex == AlnBottomNav.bemEstar ||
      d.navIndex == AlnBottomNav.cerebro
    ).toList();

    final negocioDestinos = destinos.where((d) =>
      d.navIndex == AlnBottomNav.business ||
      d.navIndex == AlnBottomNav.marketing ||
      d.navIndex == AlnBottomNav.bizFinanceiro ||
      d.navIndex == AlnBottomNav.consultoria ||
      d.navIndex == AlnBottomNav.produtos ||
      d.navIndex == AlnBottomNav.iptv ||
      d.navIndex == AlnBottomNav.config
    ).toList();

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOut,
      width: widget.emDrawer ? null : (recolhida ? 64 : 220),
      decoration: const BoxDecoration(
        color: kAlnSurface,
        border: Border(right: BorderSide(color: kAlnBorder, width: 1)),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Marca
            Padding(
              padding: EdgeInsets.fromLTRB(recolhida ? 0 : 12, 11, recolhida ? 0 : 12, 9),
              child: recolhida
                  ? Center(child: logo)
                  : Row(
                      children: [
                        logo,
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            brandTitle,
                            style: alnText(13, weight: FontWeight.w900, spacing: 1.1, color: Colors.white),
                            overflow: TextOverflow.clip,
                            maxLines: 1,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Fechar menu',
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                          icon: const Icon(Icons.close_rounded, size: 16, color: kAlnTextSec),
                          onPressed: () {
                            if (widget.emDrawer) {
                              Scaffold.maybeOf(context)?.closeDrawer();
                            } else {
                              ref.read(alnNavFechadaProvider.notifier).fechar();
                            }
                          },
                        ),
                      ],
                    ),
            ),
            const Divider(color: kAlnBorder, height: 1),
            const SizedBox(height: 4),
            // Atalho de Pesquisa de Telas na barra lateral
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              child: MouseRegion(
                cursor: SystemMouseCursors.click,
                child: GestureDetector(
                  onTap: () => showTriforceSearchDialog(context),
                  child: Container(
                    padding: EdgeInsets.symmetric(horizontal: recolhida ? 0 : 8, vertical: 5.5),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.04),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: kAlnBorder),
                    ),
                    child: recolhida
                        ? const Tooltip(
                            message: 'Pesquisar telas (Ctrl+K)',
                            child: Center(
                              child: Icon(Icons.search_rounded, size: 16, color: kAlnTextSec),
                            ),
                          )
                        : Row(
                            children: [
                              const Icon(Icons.search_rounded, size: 14, color: kAlnTextSec),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'Buscar tela...',
                                  style: alnText(11, color: kAlnTextSec),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.06),
                                  borderRadius: BorderRadius.circular(3),
                                ),
                                child: Text('Ctrl K', style: alnText(8, color: kAlnTextSec, weight: FontWeight.w700)),
                              ),
                            ],
                          ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 4),
            if (!recolhida)
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 2, 6, 4),
                child: Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.28),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: kAlnBorder),
                  ),
                  child: Row(
                    children: [
                      for (final (id, lbl) in const [
                        ('tudo', 'Tudo'),
                        ('vida', 'Vida'),
                        ('cerebro', 'Cérebro'),
                        ('negocio', 'Negócio'),
                      ])
                        Expanded(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(6),
                            onTap: () => _setNavMode(id),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              decoration: BoxDecoration(
                                color: _navMode == id ? brandColor.withValues(alpha: 0.28) : Colors.transparent,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                lbl,
                                textAlign: TextAlign.center,
                                style: alnText(
                                  11,
                                  weight: _navMode == id ? FontWeight.w800 : FontWeight.w500,
                                  color: _navMode == id ? Colors.white : kAlnTextSec,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            Expanded(
              child: ScrollConfiguration(
                behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
                child: ListView(
                key: const PageStorageKey<String>('triforce_sidebar_scroll'),
                controller: _sideScroll,
                padding: const EdgeInsets.symmetric(vertical: 4),
                children: [
                  if (_navMode == 'tudo' || _navMode == 'vida') ...[
                    _buildSectionHeader('CENTRAL', recolhida),
                    for (final d in centralDestinos)
                      _AlnSideNavItem(
                        destino: d,
                        isSelected: sel == destinos.indexOf(d),
                        recolhida: recolhida,
                        onTap: () => AlnBottomNav.ir(context, d.rota),
                      ),
                    if (!checkinMatinalFeito)
                      _AlnSideNavItem(
                        destino: const (
                          icon: Icons.wb_sunny_outlined,
                          selectedIcon: Icons.wb_sunny_rounded,
                          label: 'Check-in Matinal',
                          rota: '/alinhamento/dia?checkin=1',
                          navIndex: -99,
                          asset: null,
                        ),
                        isSelected: false,
                        recolhida: recolhida,
                        badge: 'HOJE',
                        onTap: () => abrirCheckinMatinalGlobal(context, ref),
                      ),
                    const SizedBox(height: 6),
                    _buildSectionHeader('PILARES', recolhida),
                    for (final d in pilaresDestinos)
                      if (d.navIndex == AlnBottomNav.cerebro)
                        if (_navMode == 'tudo')
                          TriforceCerebroNav(recolhida: recolhida, selecionado: sel == destinos.indexOf(d))
                        else
                          const SizedBox.shrink()
                      else if (d.navIndex == AlnBottomNav.zona)
                      Builder(
                        builder: (context) {
                          final currentPath = alnCurrentUri(context).path;
                          final isZonaActive = currentPath == '/alinhamento/zona';
                          final isValoresActive = currentPath.startsWith('/alinhamento/governantes') ||
                              currentPath.startsWith('/alinhamento/valores');
                          final isBussolaActive = currentPath.startsWith('/alinhamento/bussola');
                          final isPilaresActive = currentPath.startsWith('/alinhamento/pilares');
                          final isMetasPlannerActive = currentPath.startsWith('/alinhamento/metas-planner');
                          final isOdisseiaActive = currentPath.startsWith('/alinhamento/odisseia');
                          final isIdPessoalActive = currentPath.startsWith('/alinhamento/ids');
                          final isVisionBoardActive = currentPath.startsWith('/alinhamento/visoes');
                          final isTrueFansActive = currentPath.startsWith('/alinhamento/pessoas');
                          final isCapsulasActive = currentPath.startsWith('/alinhamento/capsulas');
                          final isBancoDadosActive = isIdPessoalActive || isVisionBoardActive || isTrueFansActive || isCapsulasActive;
                          final isFerramentasActive = isBussolaActive;
                          final isAlinhamentoActive = isZonaActive ||
                              isValoresActive ||
                              isFerramentasActive ||
                              isPilaresActive ||
                              isMetasPlannerActive ||
                              isOdisseiaActive ||
                              isBancoDadosActive;

                          return _RailGroup(
                            recolhida: recolhida,
                            children: [
                              _AlnSideNavItem(
                                destino: d,
                                isSelected: isAlinhamentoActive,
                                recolhida: recolhida,
                                trailing: recolhida
                                    ? null
                                    : GestureDetector(
                                        behavior: HitTestBehavior.opaque,
                                        onTap: () {
                                          setState(() {
                                            if (!_alinhamentoExpanded) _fecharOutrosGrupos('alinhamento');
                                            _alinhamentoExpanded = !_alinhamentoExpanded;
                                          });
                                        },
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
                                          child: Icon(
                                            _alinhamentoExpanded
                                                ? Icons.keyboard_arrow_down_rounded
                                                : Icons.keyboard_arrow_right_rounded,
                                            size: 16,
                                            color: isAlinhamentoActive
                                                ? const Color(0xFFA78BFA)
                                                : kAlnTextSec,
                                          ),
                                        ),
                                      ),
                                onTap: () {
                                  setState(() {
                                    if (!_alinhamentoExpanded) _fecharOutrosGrupos('alinhamento');
                                    _alinhamentoExpanded = !_alinhamentoExpanded;
                                  });
                                  if (!isZonaActive) {
                                    AlnBottomNav.ir(context, d.rota);
                                  }
                                },
                              ),
                              if (_alinhamentoExpanded || recolhida) ...[
                                Padding(
                                  padding: const EdgeInsets.only(left: 18.0, top: 2.0, bottom: 4.0),
                                  child: Container(
                                    decoration: BoxDecoration(
                                      border: Border(
                                        left: BorderSide(
                                          color: brandColor.withValues(alpha: 0.25),
                                          width: 1.5,
                                        ),
                                      ),
                                    ),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.stretch,
                                      children: [
                                        _AlnSubNavItem(
                                          label: 'Visão Geral',
                                          icon: Icons.explore_rounded,
                                          isSelected: isZonaActive,
                                          onTap: () => context.go('/alinhamento/zona'),
                                        ),
                                        _AlnSubNavItem(
                                          label: 'Valores & ID',
                                          icon: Icons.person_rounded,
                                          isSelected: isValoresActive,
                                          saude: saudePara('/alinhamento/ids'),
                                          onTap: () => context.go('/alinhamento/governantes'),
                                        ),
                                        _AlnSubNavItem(
                                          label: 'Pilares',
                                          icon: Icons.account_balance_rounded,
                                          isSelected: isPilaresActive,
                                          saude: saudePara('/alinhamento/pilares'),
                                          onTap: () => context.go('/alinhamento/pilares'),
                                        ),
                                        _AlnSubNavItem(
                                          label: 'Planner de Metas',
                                          icon: Icons.track_changes_rounded,
                                          isSelected: isMetasPlannerActive,
                                          saude: saudePara('/alinhamento/metas', rotaAlt: '/alinhamento/metas-planner'),
                                          onTap: () => context.go('/alinhamento/metas-planner'),
                                        ),
                                        _AlnSubNavItem(
                                          label: 'Odisseia',
                                          icon: Icons.auto_stories_rounded,
                                          isSelected: isOdisseiaActive,
                                          onTap: () => context.go('/alinhamento/odisseia'),
                                        ),
                                        _AlnSubNavItem(
                                          label: 'Ferramentas',
                                          icon: _alinhamentoFerramentasExpanded
                                              ? Icons.keyboard_arrow_down_rounded
                                              : Icons.keyboard_arrow_right_rounded,
                                          isSelected: isFerramentasActive,
                                          onTap: () {
                                            setState(() {
                                              _alinhamentoFerramentasExpanded = !_alinhamentoFerramentasExpanded;
                                            });
                                          },
                                        ),
                                        if (_alinhamentoFerramentasExpanded) ...[
                                          Padding(
                                            padding: const EdgeInsets.only(left: 12.0),
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.stretch,
                                              children: [
                                                _AlnSubNavItem(
                                                  label: 'Bússola de Decisão',
                                                  icon: Icons.compass_calibration_rounded,
                                                  isSelected: isBussolaActive,
                                                  onTap: () => context.go('/alinhamento/bussola'),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                        _AlnSubNavItem(
                                          label: 'Banco de Dados',
                                          icon: _alinhamentoBancoDadosExpanded
                                              ? Icons.keyboard_arrow_down_rounded
                                              : Icons.keyboard_arrow_right_rounded,
                                          isSelected: isBancoDadosActive,
                                          onTap: () {
                                            setState(() {
                                              _alinhamentoBancoDadosExpanded = !_alinhamentoBancoDadosExpanded;
                                            });
                                          },
                                        ),
                                        if (_alinhamentoBancoDadosExpanded) ...[
                                          Padding(
                                            padding: const EdgeInsets.only(left: 12.0),
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.stretch,
                                              children: [
                                                _AlnSubNavItem(
                                                  label: 'ID Pessoal',
                                                  icon: Icons.fingerprint_rounded,
                                                  isSelected: isIdPessoalActive,
                                                  saude: saudePara('/alinhamento/ids'),
                                                  onTap: () => context.go('/alinhamento/ids'),
                                                ),
                                                _AlnSubNavItem(
                                                  label: 'Vision Board',
                                                  icon: Icons.auto_awesome_rounded,
                                                  isSelected: isVisionBoardActive,
                                                  saude: saudePara('/alinhamento/visoes'),
                                                  onTap: () => context.go('/alinhamento/visoes'),
                                                ),
                                                _AlnSubNavItem(
                                                  label: 'True Fans',
                                                  icon: Icons.people_alt_rounded,
                                                  isSelected: isTrueFansActive,
                                                  onTap: () => context.go('/alinhamento/pessoas'),
                                                ),
                                                _AlnSubNavItem(
                                                  label: 'Cápsula do tempo',
                                                  icon: Icons.hourglass_bottom_rounded,
                                                  isSelected: currentPath.startsWith('/alinhamento/capsulas'),
                                                  onTap: () => context.go('/alinhamento/capsulas'),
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
                            ],
                          );
                        },
                      )
                    else if (d.navIndex == AlnBottomNav.acao)
                      Builder(
                        builder: (context) {
                          final currentPath = alnCurrentUri(context).path;
                          final isZonaAcaoActive = currentPath == '/alinhamento/acao';
                          final isTarefasActive = currentPath.startsWith('/alinhamento/tarefas');
                          final isHabitosActive = currentPath.startsWith('/alinhamento/habitos');
                          final isAcaoActive = isZonaAcaoActive ||
                              isTarefasActive ||
                              isHabitosActive;

                          return _RailGroup(
                            recolhida: recolhida,
                            children: [
                              _AlnSideNavItem(
                                destino: d,
                                isSelected: isAcaoActive,
                                recolhida: recolhida,
                                trailing: recolhida
                                    ? null
                                    : GestureDetector(
                                        behavior: HitTestBehavior.opaque,
                                        onTap: () {
                                          setState(() {
                                            if (!_acaoExpanded) _fecharOutrosGrupos('acao');
                                            _acaoExpanded = !_acaoExpanded;
                                          });
                                        },
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
                                          child: Icon(
                                            _acaoExpanded
                                                ? Icons.keyboard_arrow_down_rounded
                                                : Icons.keyboard_arrow_right_rounded,
                                            size: 16,
                                            color: isAcaoActive
                                                ? Colors.orangeAccent
                                                : kAlnTextSec,
                                          ),
                                        ),
                                      ),
                                onTap: () {
                                  setState(() {
                                    if (!_acaoExpanded) _fecharOutrosGrupos('acao');
                                    _acaoExpanded = !_acaoExpanded;
                                  });
                                  if (!isZonaAcaoActive) {
                                    AlnBottomNav.ir(context, d.rota);
                                  }
                                },
                              ),
                              if (_acaoExpanded || recolhida) ...[
                                Padding(
                                  padding: const EdgeInsets.only(left: 18.0, top: 2.0, bottom: 4.0),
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
                                      crossAxisAlignment: CrossAxisAlignment.stretch,
                                      children: [
                                        _AlnSubNavItem(
                                          label: 'Visão Geral',
                                          icon: Icons.sports_martial_arts_rounded,
                                          isSelected: isZonaAcaoActive,
                                          onTap: () => context.go('/alinhamento/acao'),
                                        ),
                                        _AlnSubNavItem(
                                          label: 'Tarefas',
                                          icon: Icons.check_circle_outline_rounded,
                                          isSelected: isTarefasActive,
                                          saude: saudePara('/alinhamento/calendario'),
                                          onTap: () => context.go('/alinhamento/tarefas'),
                                        ),
                                        _AlnSubNavItem(
                                          label: 'Hábitos',
                                          icon: Icons.repeat_rounded,
                                          isSelected: isHabitosActive,
                                          saude: saudePara('/alinhamento/habitos'),
                                          onTap: () => context.go('/alinhamento/habitos'),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          );
                        },
                      )
                    else if (d.navIndex == AlnBottomNav.financeiro)
                      Builder(
                        builder: (context) {
                          final currentPath = alnCurrentUri(context).path;
                          final isPlannerActive = currentPath == '/alinhamento/planner-financeiro';
                          final isEntradasActive = currentPath == '/alinhamento/entradas';
                          final isSaidasActive = currentPath == '/alinhamento/saidas';
                          final isContasActive = currentPath == '/alinhamento/contas';
                          final isAreasCategoriasActive = currentPath == '/alinhamento/areas-categorias';
                          final isEmprestimosActive = currentPath == '/alinhamento/emprestimos';
                          final isPlanejamentoFinActive = currentPath == '/alinhamento/planejamento';
                          final isRelatoriosActive = currentPath == '/alinhamento/relatorios';
                          final isPatrimonioActive = currentPath == '/alinhamento/patrimonio';
                          final isInvestimentosActive = currentPath == '/alinhamento/investimentos';
                          final isRendimentosActive = currentPath == '/alinhamento/rendimentos-ativos';
                          final isFinanceiroActive = isPlannerActive ||
                              isEntradasActive ||
                              isSaidasActive ||
                              isContasActive ||
                              isAreasCategoriasActive ||
                              isEmprestimosActive ||
                              isPlanejamentoFinActive ||
                              isRelatoriosActive ||
                              isPatrimonioActive ||
                              isInvestimentosActive ||
                              isRendimentosActive;

                          return _RailGroup(
                            recolhida: recolhida,
                            children: [
                              _AlnSideNavItem(
                                destino: d,
                                isSelected: isFinanceiroActive,
                                recolhida: recolhida,
                                trailing: recolhida
                                    ? null
                                    : GestureDetector(
                                        behavior: HitTestBehavior.opaque,
                                        onTap: () {
                                          setState(() {
                                            if (!_financeiroExpanded) _fecharOutrosGrupos('financeiro');
                                            _financeiroExpanded = !_financeiroExpanded;
                                          });
                                        },
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
                                          child: Icon(
                                            _financeiroExpanded
                                                ? Icons.keyboard_arrow_down_rounded
                                                : Icons.keyboard_arrow_right_rounded,
                                            size: 16,
                                            color: isFinanceiroActive
                                                ? const Color(0xFF10B981)
                                                : kAlnTextSec,
                                          ),
                                        ),
                                      ),
                                onTap: () {
                                  setState(() {
                                    if (!_financeiroExpanded) _fecharOutrosGrupos('financeiro');
                                    _financeiroExpanded = !_financeiroExpanded;
                                  });
                                  if (!isPlannerActive) {
                                    AlnBottomNav.ir(context, d.rota);
                                  }
                                },
                              ),
                              if (_financeiroExpanded || recolhida) ...[
                                Padding(
                                  padding: const EdgeInsets.only(left: 18.0, top: 2.0, bottom: 4.0),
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
                                      crossAxisAlignment: CrossAxisAlignment.stretch,
                                      children: [
                                        _AlnSubNavItem(
                                          label: 'Planner Financeiro',
                                          icon: Icons.account_balance_wallet_rounded,
                                          isSelected: isPlannerActive,
                                          saude: saudePara('/alinhamento/planner-financeiro'),
                                          onTap: () => context.go('/alinhamento/planner-financeiro'),
                                        ),
                                        _AlnSubNavItem(
                                          label: 'Entradas',
                                          icon: Icons.south_west_rounded,
                                          isSelected: isEntradasActive,
                                          onTap: () => context.go('/alinhamento/entradas'),
                                        ),
                                        _AlnSubNavItem(
                                          label: 'Contas e Saídas',
                                          icon: Icons.north_east_rounded,
                                          isSelected: isSaidasActive,
                                          onTap: () => context.go('/alinhamento/saidas'),
                                        ),
                                        _AlnSubNavItem(
                                          label: 'Contas',
                                          icon: Icons.credit_card_rounded,
                                          isSelected: isContasActive,
                                          onTap: () => context.go('/alinhamento/contas'),
                                        ),
                                        _AlnSubNavItem(
                                          label: 'Áreas e Categorias',
                                          icon: Icons.folder_special_rounded,
                                          isSelected: isAreasCategoriasActive,
                                          onTap: () => context.go('/alinhamento/areas-categorias'),
                                        ),
                                        _AlnSubNavItem(
                                          label: 'Empréstimos',
                                          icon: Icons.handshake_rounded,
                                          isSelected: isEmprestimosActive,
                                          onTap: () => context.go('/alinhamento/emprestimos'),
                                        ),
                                        _AlnSubNavItem(
                                          label: 'Planejamento',
                                          icon: Icons.flag_rounded,
                                          isSelected: isPlanejamentoFinActive,
                                          onTap: () => context.go('/alinhamento/planejamento'),
                                        ),
                                         _AlnSubNavItem(
                                          label: 'Patrimônio',
                                          icon: Icons.account_balance_rounded,
                                          isSelected: isPatrimonioActive,
                                          onTap: () => context.go('/alinhamento/patrimonio'),
                                        ),
                                        _AlnSubNavItem(
                                          label: 'Investimentos',
                                          icon: Icons.trending_up_rounded,
                                          isSelected: isInvestimentosActive,
                                          onTap: () => context.go('/alinhamento/investimentos'),
                                        ),
                                        _AlnSubNavItem(
                                          label: 'Rendimentos Ativos',
                                          icon: Icons.rocket_launch_rounded,
                                          isSelected: isRendimentosActive,
                                          onTap: () => context.go('/alinhamento/rendimentos-ativos'),
                                        ),
                                        _AlnSubNavItem(
                                          label: 'Relatórios',
                                          icon: Icons.assessment_rounded,
                                          isSelected: isRelatoriosActive,
                                          onTap: () => context.go('/alinhamento/relatorios'),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          );
                        },
                      )
                    else if (d.navIndex == AlnBottomNav.revisao)
                      Builder(
                        builder: (context) {
                          final currentPath = alnCurrentUri(context).path;
                          final anoAtual = DateTime.now().year;
                          final isVisaoGeral = currentPath == '/alinhamento/revisao';
                          final isDia = currentPath.startsWith('/alinhamento/dias');
                          final isSemana = currentPath.startsWith('/alinhamento/semanas');
                          final isMes = currentPath.startsWith('/alinhamento/meses');
                          final isTrimestre = currentPath.startsWith('/alinhamento/trimestre');
                          final isAno = currentPath.startsWith('/alinhamento/anos');
                          final isRevisaoActive = isVisaoGeral || isDia || isSemana || isMes || isTrimestre || isAno;

                          return _RailGroup(
                            recolhida: recolhida,
                            children: [
                              _AlnSideNavItem(
                                destino: d,
                                isSelected: isRevisaoActive,
                                recolhida: recolhida,
                                trailing: recolhida
                                    ? null
                                    : GestureDetector(
                                        behavior: HitTestBehavior.opaque,
                                        onTap: () {
                                          setState(() {
                                            if (!_revisaoExpanded) _fecharOutrosGrupos('revisao');
                                            _revisaoExpanded = !_revisaoExpanded;
                                          });
                                        },
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
                                          child: Icon(
                                            _revisaoExpanded
                                                ? Icons.keyboard_arrow_down_rounded
                                                : Icons.keyboard_arrow_right_rounded,
                                            size: 16,
                                            color: isRevisaoActive ? const Color(0xFFA78BFA) : kAlnTextSec,
                                          ),
                                        ),
                                      ),
                                onTap: () {
                                  setState(() {
                                    if (!_revisaoExpanded) _fecharOutrosGrupos('revisao');
                                    _revisaoExpanded = !_revisaoExpanded;
                                  });
                                  if (!isVisaoGeral) {
                                    AlnBottomNav.ir(context, d.rota);
                                  }
                                },
                              ),
                              if (_revisaoExpanded || recolhida) ...[
                                Padding(
                                  padding: const EdgeInsets.only(left: 18.0, top: 2.0, bottom: 4.0),
                                  child: Container(
                                    decoration: BoxDecoration(
                                      border: Border(
                                        left: BorderSide(
                                          color: kAlnGold.withValues(alpha: 0.35),
                                          width: 1.5,
                                        ),
                                      ),
                                    ),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.stretch,
                                      children: [
                                        _AlnSubNavItem(
                                          label: 'Visão Geral',
                                          icon: Icons.hourglass_bottom_rounded,
                                          isSelected: isVisaoGeral,
                                          onTap: () => context.go('/alinhamento/revisao'),
                                        ),
                                        _AlnSubNavItem(
                                          label: 'Dia',
                                          icon: Icons.today_rounded,
                                          isSelected: isDia,
                                          onTap: () => context.go('/alinhamento/dias'),
                                        ),
                                        _AlnSubNavItem(
                                          label: 'Semana',
                                          icon: Icons.date_range_rounded,
                                          isSelected: isSemana,
                                          onTap: () => context.go('/alinhamento/semanas'),
                                        ),
                                        _AlnSubNavItem(
                                          label: 'Mês',
                                          icon: Icons.calendar_month_rounded,
                                          isSelected: isMes,
                                          onTap: () => context.go('/alinhamento/meses'),
                                        ),
                                        _AlnSubNavItem(
                                          label: 'Trimestre',
                                          icon: Icons.track_changes_rounded,
                                          isSelected: isTrimestre,
                                          onTap: () => context.go('/alinhamento/trimestre/revisao'),
                                        ),
                                        _AlnSubNavItem(
                                          label: 'Ano',
                                          icon: Icons.explore_rounded,
                                          isSelected: isAno,
                                          onTap: () => context.go('/alinhamento/anos/$anoAtual'),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          );
                        },
                      )
                    else if (d.navIndex == AlnBottomNav.bemEstar)
                      Builder(
                        builder: (context) {
                          final currentPath = alnCurrentUri(context).path;
                          final isVisaoGeralBe = currentPath == '/alinhamento/bem-estar';
                          final isGratidaoActive = currentPath.startsWith('/alinhamento/gratidao');
                          final isSonoActive = currentPath.startsWith('/alinhamento/sono');
                          final isBemEstarActive = isVisaoGeralBe || isSonoActive || isGratidaoActive;

                          return _RailGroup(
                            recolhida: recolhida,
                            children: [
                              _AlnSideNavItem(
                                destino: d,
                                isSelected: isBemEstarActive,
                                recolhida: recolhida,
                                saude: saudePara('/alinhamento/bem-estar'),
                                trailing: recolhida
                                    ? null
                                    : GestureDetector(
                                        behavior: HitTestBehavior.opaque,
                                        onTap: () {
                                          setState(() {
                                            if (!_bemEstarExpanded) _fecharOutrosGrupos('bemEstar');
                                            _bemEstarExpanded = !_bemEstarExpanded;
                                          });
                                        },
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
                                          child: Icon(
                                            _bemEstarExpanded
                                                ? Icons.keyboard_arrow_down_rounded
                                                : Icons.keyboard_arrow_right_rounded,
                                            size: 16,
                                            color: isBemEstarActive ? Colors.tealAccent : kAlnTextSec,
                                          ),
                                        ),
                                      ),
                                onTap: () {
                                  setState(() {
                                    if (!_bemEstarExpanded) _fecharOutrosGrupos('bemEstar');
                                    _bemEstarExpanded = !_bemEstarExpanded;
                                  });
                                  if (!isVisaoGeralBe) {
                                    AlnBottomNav.ir(context, d.rota);
                                  }
                                },
                              ),
                              if (_bemEstarExpanded || recolhida) ...[
                                Padding(
                                  padding: const EdgeInsets.only(left: 18.0, top: 2.0, bottom: 4.0),
                                  child: Container(
                                    decoration: BoxDecoration(
                                      border: Border(
                                        left: BorderSide(
                                          color: Colors.tealAccent.withValues(alpha: 0.35),
                                          width: 1.5,
                                        ),
                                      ),
                                    ),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.stretch,
                                      children: [
                                        _AlnSubNavItem(
                                          label: 'Visão Geral',
                                          icon: Icons.self_improvement_rounded,
                                          isSelected: isVisaoGeralBe,
                                          onTap: () => context.go('/alinhamento/bem-estar'),
                                        ),
                                        _AlnSubNavItem(
                                          label: 'Sono',
                                          icon: Icons.bedtime_rounded,
                                          isSelected: isSonoActive,
                                          onTap: () => context.go('/alinhamento/sono'),
                                        ),
                                        _AlnSubNavItem(
                                          label: 'Diário de Gratidão',
                                          icon: Icons.volunteer_activism_rounded,
                                          isSelected: isGratidaoActive,
                                          onTap: () => context.go('/alinhamento/gratidao'),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          );
                        },
                      )
                    else
                      _AlnSideNavItem(
                        destino: d,
                        isSelected: sel == destinos.indexOf(d),
                        recolhida: recolhida,
                        saude: switch (d.navIndex) {
                          AlnBottomNav.planner => saudePara('/alinhamento/projetos'),
                          AlnBottomNav.bemEstar => saudePara('/alinhamento/bem-estar'),
                          _ => null,
                        },
                        onTap: () => AlnBottomNav.ir(context, d.rota),
                      ),
                  ],
                  if (_navMode == 'cerebro') ...[
                    _buildSectionHeader('SEGUNDO CÉREBRO', recolhida),
                    TriforceCerebroNav(recolhida: recolhida, selecionado: true),
                  ],
                  if (_navMode == 'tudo' || _navMode == 'negocio') ...[
                  const SizedBox(height: 6),
                  _buildSectionHeader('OPERAÇÃO', recolhida),
                  Builder(
                    builder: (context) {
                      final currentPath = alnCurrentUri(context).path;
                      final isOperacaoActive = currentPath == '/alinhamento/operacao' ||
                          currentPath.startsWith('/alinhamento/operacao/atendimento') ||
                          currentPath.startsWith('/alinhamento/operacao/leads') ||
                          currentPath.startsWith('/alinhamento/operacao/clientes') ||
                          currentPath.startsWith('/alinhamento/operacao/conexao') ||
                          currentPath.startsWith('/alinhamento/operacao/dominios') ||
                          currentPath.startsWith('/alinhamento/operacao/chips') ||
                          currentPath.startsWith('/alinhamento/operacao/vps') ||
                          currentPath.startsWith('/alinhamento/operacao/monitor-vps');

                      return _RailGroup(
                        recolhida: recolhida,
                        children: [
                          _AlnSideNavItem(
                            destino: const (
                              icon: Icons.forum_outlined,
                              selectedIcon: Icons.forum_rounded,
                              label: 'Operação',
                              rota: '/alinhamento/operacao/atendimento',
                              navIndex: AlnBottomNav.operacao,
                              asset: null,
                            ),
                            isSelected: isOperacaoActive,
                            recolhida: recolhida,
                            badge: recolhida ? null : 'CHAT & CRM',
                            trailing: recolhida
                                ? null
                                : GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTap: () {
                                      setState(() {
                                        if (!_operacaoExpanded) _fecharOutrosGrupos('operacao');
                                        _operacaoExpanded = !_operacaoExpanded;
                                      });
                                    },
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
                                      child: Icon(
                                        _operacaoExpanded
                                            ? Icons.keyboard_arrow_down_rounded
                                            : Icons.keyboard_arrow_right_rounded,
                                        size: 16,
                                        color: isOperacaoActive
                                            ? const Color(0xFF22C55E)
                                            : kAlnTextSec,
                                      ),
                                    ),
                                  ),
                            onTap: () {
                              setState(() {
                                if (!_operacaoExpanded) _fecharOutrosGrupos('operacao');
                                _operacaoExpanded = !_operacaoExpanded;
                              });
                            },
                          ),
                          if (_operacaoExpanded || recolhida) ...[
                            Padding(
                              padding: const EdgeInsets.only(left: 18.0, top: 2.0, bottom: 4.0),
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
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    Builder(
                                      builder: (context) {
                                        final currentPath = alnCurrentUri(context).path;
                                        final isAtendimento = currentPath == '/alinhamento/operacao/atendimento' || currentPath == '/alinhamento/operacao';
                                        return _AlnSubNavItem(
                                          label: 'Central de Atendimento',
                                          icon: Icons.forum_rounded,
                                          trailing: ref.watch(atendimentoUnreadProvider) > 0 ? const UnreadDot() : null,
                                          isSelected: isAtendimento,
                                          onTap: () => context.go('/alinhamento/operacao/atendimento'),
                                        );
                                      },
                                    ),
                                    Builder(
                                      builder: (context) {
                                        final currentPath = alnCurrentUri(context).path;
                                        final isClientes = currentPath.startsWith('/alinhamento/operacao/clientes') ||
                                            currentPath.startsWith('/alinhamento/operacao/infra-ia/imobgrowth/clientes') ||
                                            currentPath.startsWith('/alinhamento/operacao/infra-ia/growth-restaurante/clientes');
                                        return _AlnSubNavItem(
                                          label: 'Clientes',
                                          icon: Icons.people_alt_rounded,
                                          isSelected: isClientes,
                                          onTap: () => context.go('/alinhamento/operacao/clientes'),
                                        );
                                      },
                                    ),
                                    Builder(
                                      builder: (context) {
                                        final currentPath = alnCurrentUri(context).path;
                                        final isLeads = currentPath.startsWith('/alinhamento/operacao/leads') ||
                                            (currentPath == '/alinhamento/business' && alnCurrentUri(context).queryParameters['aba'] == '12');
                                        return _AlnSubNavItem(
                                          label: 'Leads & Diagnósticos',
                                          icon: Icons.person_pin_circle_rounded,
                                          isSelected: isLeads,
                                          onTap: () => context.go('/alinhamento/operacao/leads'),
                                        );
                                      },
                                    ),
                                    Builder(
                                      builder: (context) {
                                        final currentPath = alnCurrentUri(context).path;
                                        final isConexao = currentPath == '/alinhamento/operacao/conexao';
                                        return _AlnSubNavItem(
                                          label: 'Canais & Conexões',
                                          icon: Icons.link_rounded,
                                          isSelected: isConexao,
                                          onTap: () => context.go('/alinhamento/operacao/conexao'),
                                        );
                                      },
                                    ),
                                    Builder(
                                      builder: (context) {
                                        final currentPath = alnCurrentUri(context).path;
                                        final isDominios = currentPath.startsWith('/alinhamento/operacao/dominios');
                                        return _AlnSubNavItem(
                                          label: 'Domínios',
                                          icon: Icons.language_rounded,
                                          isSelected: isDominios,
                                          onTap: () => context.go('/alinhamento/operacao/dominios'),
                                        );
                                      },
                                    ),
                                    Builder(
                                      builder: (context) {
                                        final currentPath = alnCurrentUri(context).path;
                                        final isVps = currentPath == '/alinhamento/operacao/vps' ||
                                            currentPath == '/alinhamento/operacao/monitor-vps' ||
                                            (widget.index == AlnBottomNav.vps &&
                                                currentPath != '/alinhamento/operacao/consumo-api');
                                        return _AlnSubNavItem(
                                          label: 'Monitor VPS',
                                          icon: Icons.dns_rounded,
                                          isSelected: isVps,
                                          onTap: () => context.go('/alinhamento/operacao/vps'),
                                        );
                                      },
                                    ),
                                    Builder(
                                      builder: (context) {
                                        final currentPath = alnCurrentUri(context).path;
                                        final isApiUsage = currentPath == '/alinhamento/operacao/consumo-api';
                                        return _AlnSubNavItem(
                                          label: 'Consumo de API',
                                          icon: Icons.query_stats_rounded,
                                          isSelected: isApiUsage,
                                          onTap: () => context.go('/alinhamento/operacao/consumo-api'),
                                        );
                                      },
                                    ),
                                    Builder(
                                      builder: (context) {
                                        final currentPath = alnCurrentUri(context).path;
                                        final isChips = currentPath.startsWith('/alinhamento/operacao/chips');
                                        return _AlnSubNavItem(
                                          label: 'Chips',
                                          icon: Icons.sim_card_rounded,
                                          isSelected: isChips,
                                          onTap: () => context.go('/alinhamento/operacao/chips'),
                                        );
                                      },
                                    ),
                                    Builder(
                                      builder: (context) {
                                        final currentPath = alnCurrentUri(context).path;
                                        final isEmpresa = currentPath.startsWith('/alinhamento/operacao/empresa');
                                        return Column(
                                          crossAxisAlignment: CrossAxisAlignment.stretch,
                                          children: [
                                            _AlnSubNavItem(
                                              label: 'Empresa',
                                              icon: _empresaExpanded
                                                  ? Icons.keyboard_arrow_down_rounded
                                                  : Icons.keyboard_arrow_right_rounded,
                                              isSelected: isEmpresa,
                                              onTap: () {
                                                setState(() {
                                                  _empresaExpanded = !_empresaExpanded;
                                                });
                                              },
                                            ),
                                            if (_empresaExpanded)
                                              Padding(
                                                padding: const EdgeInsets.only(left: 12.0),
                                                child: _AlnSubNavItem(
                                                  label: 'Cultura & Propósito',
                                                  icon: Icons.favorite_rounded,
                                                  isSelected: currentPath == '/alinhamento/operacao/empresa/cultura',
                                                  onTap: () => context.go('/alinhamento/operacao/empresa/cultura'),
                                                ),
                                              ),
                                            if (_empresaExpanded)
                                              Padding(
                                                padding: const EdgeInsets.only(left: 12.0),
                                                child: Column(
                                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                                  children: [
                                                    _AlnSubNavItem(
                                                      label: 'Posicionamento',
                                                      icon: _posicionamentoExpanded
                                                          ? Icons.keyboard_arrow_down_rounded
                                                          : Icons.keyboard_arrow_right_rounded,
                                                      isSelected: currentPath.startsWith('/alinhamento/operacao/empresa/posicionamento'),
                                                      onTap: () => setState(() => _posicionamentoExpanded = !_posicionamentoExpanded),
                                                    ),
                                                    if (_posicionamentoExpanded)
                                                      Padding(
                                                        padding: const EdgeInsets.only(left: 12.0),
                                                        child: _AlnSubNavItem(
                                                          label: 'Jarvis',
                                                          icon: Icons.auto_awesome_rounded,
                                                          isSelected: currentPath == '/alinhamento/operacao/empresa/posicionamento/jarvis',
                                                          onTap: () => context.go('/alinhamento/operacao/empresa/posicionamento/jarvis'),
                                                        ),
                                                      ),
                                                  ],
                                                ),
                                              ),
                                          ],
                                        );
                                      },
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ],
                      );
                    },
                  ),
                  // ── Item PLATAFORMAS ──
                  Builder(
                    builder: (context) {
                      final currentPath = alnCurrentUri(context).path;
                      final isPlataformasActive = currentPath.contains('/alinhamento/operacao/plataformas') ||
                          currentPath.contains('/alinhamento/operacao/fitflow') ||
                          currentPath.contains('/alinhamento/operacao/sentinela') ||
                          currentPath.contains('/alinhamento/operacao/agenda') ||
                          currentPath.startsWith('/alinhamento/business/iptv');

                      return _RailGroup(
                        recolhida: recolhida,
                        children: [
                          _AlnSideNavItem(
                            destino: const (
                              icon: Icons.layers_outlined,
                              selectedIcon: Icons.layers_rounded,
                              label: 'Plataformas',
                              rota: '/alinhamento/operacao/plataformas/fitflow/usuarios',
                              navIndex: AlnBottomNav.plataformas,
                              asset: null,
                            ),
                            isSelected: isPlataformasActive,
                            recolhida: recolhida,
                            badge: recolhida ? null : 'SAAS',
                            trailing: recolhida
                                ? null
                                : Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (!_plataformasExpanded && ref.watch(errorLogsUnreadProvider) > 0) ...[
                                        const UnreadDot(),
                                        const SizedBox(width: 2),
                                      ],
                                      GestureDetector(
                                        behavior: HitTestBehavior.opaque,
                                        onTap: () {
                                          setState(() {
                                            if (!_plataformasExpanded) _fecharOutrosGrupos('plataformas');
                                            _plataformasExpanded = !_plataformasExpanded;
                                          });
                                        },
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
                                          child: Icon(
                                            _plataformasExpanded
                                                ? Icons.keyboard_arrow_down_rounded
                                                : Icons.keyboard_arrow_right_rounded,
                                            size: 16,
                                            color: isPlataformasActive
                                                ? const Color(0xFF00E5FF)
                                                : kAlnTextSec,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                            onTap: () {
                              setState(() {
                                if (!_plataformasExpanded) _fecharOutrosGrupos('plataformas');
                                _plataformasExpanded = !_plataformasExpanded;
                              });
                            },
                          ),
                          if (_plataformasExpanded || recolhida) ...[
                            Padding(
                              padding: const EdgeInsets.only(left: 18.0, top: 2.0, bottom: 4.0),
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
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    _AlnSubNavItem(
                                      label: 'FitFlow',
                                      icon: Icons.fitness_center_rounded,
                                      leading: platformIcon(
                                        'fit_flow',
                                        Icons.fitness_center_rounded,
                                        fallbackColor: const Color(0xFF10B981),
                                      ),
                                      trailing: Icon(
                                        _fitflowExpanded
                                            ? Icons.keyboard_arrow_down_rounded
                                            : Icons.keyboard_arrow_right_rounded,
                                        size: 14,
                                        color: kAlnTextSec,
                                      ),
                                      isSelected: currentPath.contains('/fitflow'),
                                      onTap: () {
                                        setState(() {
                                          _fitflowExpanded = !_fitflowExpanded;
                                        });
                                      },
                                    ),
                                    if (_fitflowExpanded) ...[
                                      Padding(
                                        padding: const EdgeInsets.only(left: 12.0),
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.stretch,
                                          children: [
                                            _AlnSubNavItem(
                                              label: 'Usuários',
                                              icon: Icons.people_outline_rounded,
                                              isSelected: currentPath == '/alinhamento/operacao/plataformas/fitflow/usuarios' ||
                                                  currentPath == '/alinhamento/operacao/fitflow/usuarios',
                                              onTap: () => context.go('/alinhamento/operacao/plataformas/fitflow/usuarios'),
                                            ),
                                            _AlnSubNavItem(
                                              label: 'Planos',
                                              icon: Icons.workspace_premium_rounded,
                                              isSelected: currentPath == '/alinhamento/operacao/plataformas/fitflow/planos' ||
                                                  currentPath == '/alinhamento/operacao/plataformas/fitflow/financas',
                                              onTap: () => context.go('/alinhamento/operacao/plataformas/fitflow/planos'),
                                            ),
                                            _AlnSubNavItem(
                                              label: 'Marca',
                                              icon: Icons.brush_rounded,
                                              isSelected: currentPath == '/alinhamento/operacao/plataformas/fitflow/whitelabel',
                                              onTap: () => context.go('/alinhamento/operacao/plataformas/fitflow/whitelabel'),
                                            ),
                                            _AlnSubNavItem(
                                              label: 'Versões & Distribuição',
                                              icon: Icons.system_update_rounded,
                                              isSelected: currentPath == '/alinhamento/operacao/plataformas/fitflow/versoes',
                                              onTap: () => context.go('/alinhamento/operacao/plataformas/fitflow/versoes'),
                                            ),
                                            _AlnSubNavItem(
                                              label: 'Relatórios',
                                              icon: Icons.assessment_rounded,
                                              isSelected: currentPath == '/alinhamento/operacao/plataformas/fitflow/relatorios',
                                              onTap: () => context.go('/alinhamento/operacao/plataformas/fitflow/relatorios'),
                                            ),
                                            _AlnSubNavItem(
                                              label: 'Financeiro',
                                              icon: Icons.account_balance_wallet_rounded,
                                              isSelected: currentPath == '/alinhamento/operacao/plataformas/fitflow/custos',
                                              onTap: () => context.go('/alinhamento/operacao/plataformas/fitflow/custos'),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                    const SizedBox(height: 4),
                                    _AlnSubNavItem(
                                      label: 'Sentinela GPS',
                                      icon: Icons.gps_fixed_rounded,
                                      leading: platformIcon(
                                        'guardian_tracker',
                                        Icons.gps_fixed_rounded,
                                        fallbackColor: const Color(0xFF00E5FF),
                                      ),
                                      trailing: Icon(
                                        _sentinelaExpanded
                                            ? Icons.keyboard_arrow_down_rounded
                                            : Icons.keyboard_arrow_right_rounded,
                                        size: 14,
                                        color: kAlnTextSec,
                                      ),
                                      isSelected: currentPath.contains('/sentinela'),
                                      onTap: () {
                                        setState(() {
                                          _sentinelaExpanded = !_sentinelaExpanded;
                                        });
                                      },
                                    ),
                                    if (_sentinelaExpanded) ...[
                                      Padding(
                                        padding: const EdgeInsets.only(left: 12.0),
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.stretch,
                                          children: [
                                            _AlnSubNavItem(
                                              label: 'Usuários',
                                              icon: Icons.people_outline_rounded,
                                              isSelected: currentPath == '/alinhamento/operacao/plataformas/sentinela/usuarios' ||
                                                  currentPath == '/alinhamento/operacao/sentinela/usuarios',
                                              onTap: () => context.go('/alinhamento/operacao/plataformas/sentinela/usuarios'),
                                            ),
                                            _AlnSubNavItem(
                                              label: 'Rastreadores',
                                              icon: Icons.sensors_rounded,
                                              isSelected: currentPath == '/alinhamento/operacao/plataformas/sentinela/rastreadores',
                                              onTap: () => context.go('/alinhamento/operacao/plataformas/sentinela/rastreadores'),
                                            ),
                                            _AlnSubNavItem(
                                              label: 'Veículos',
                                              icon: Icons.directions_car_rounded,
                                              isSelected: currentPath == '/alinhamento/operacao/plataformas/sentinela/veiculos',
                                              onTap: () => context.go('/alinhamento/operacao/plataformas/sentinela/veiculos'),
                                            ),
                                            _AlnSubNavItem(
                                              label: 'Mapa em Tempo Real',
                                              icon: Icons.map_rounded,
                                              isSelected: currentPath == '/alinhamento/operacao/plataformas/sentinela/mapa',
                                              onTap: () => context.go('/alinhamento/operacao/plataformas/sentinela/mapa'),
                                            ),
                                            _AlnSubNavItem(
                                              label: 'Histórico',
                                              icon: Icons.history_rounded,
                                              isSelected: currentPath == '/alinhamento/operacao/plataformas/sentinela/historico',
                                              onTap: () => context.go('/alinhamento/operacao/plataformas/sentinela/historico'),
                                            ),
                                            _AlnSubNavItem(
                                              label: 'Comandos',
                                              icon: Icons.terminal_rounded,
                                              isSelected: currentPath == '/alinhamento/operacao/plataformas/sentinela/comandos',
                                              onTap: () => context.go('/alinhamento/operacao/plataformas/sentinela/comandos'),
                                            ),
                                            _AlnSubNavItem(
                                              label: 'Planos',
                                              icon: Icons.workspace_premium_rounded,
                                              isSelected: currentPath == '/alinhamento/operacao/plataformas/sentinela/planos' ||
                                                  currentPath == '/alinhamento/operacao/plataformas/sentinela/financas',
                                              onTap: () => context.go('/alinhamento/operacao/plataformas/sentinela/planos'),
                                            ),
                                            _AlnSubNavItem(
                                              label: 'Marca',
                                              icon: Icons.brush_rounded,
                                              isSelected: currentPath == '/alinhamento/operacao/plataformas/sentinela/marca',
                                              onTap: () => context.go('/alinhamento/operacao/plataformas/sentinela/marca'),
                                            ),
                                            _AlnSubNavItem(
                                              label: 'Versões & Distribuição',
                                              icon: Icons.system_update_rounded,
                                              isSelected: currentPath == '/alinhamento/operacao/plataformas/sentinela/versoes',
                                              onTap: () => context.go('/alinhamento/operacao/plataformas/sentinela/versoes'),
                                            ),
                                            _AlnSubNavItem(
                                              label: 'Relatórios',
                                              icon: Icons.assessment_rounded,
                                              isSelected: currentPath == '/alinhamento/operacao/plataformas/sentinela/relatorios',
                                              onTap: () => context.go('/alinhamento/operacao/plataformas/sentinela/relatorios'),
                                            ),
                                            _AlnSubNavItem(
                                              label: 'Financeiro',
                                              icon: Icons.account_balance_wallet_rounded,
                                              isSelected: currentPath == '/alinhamento/operacao/plataformas/sentinela/custos',
                                              onTap: () => context.go('/alinhamento/operacao/plataformas/sentinela/custos'),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                    const SizedBox(height: 4),
                                    _AlnSubNavItem(
                                      label: 'Agenda OS',
                                      icon: Icons.content_cut_rounded,
                                      leading: platformIcon(
                                        'barber_flow',
                                        Icons.content_cut_rounded,
                                        fallbackColor: const Color(0xFF8B5CF6),
                                      ),
                                      trailing: Icon(
                                        _agendaExpanded
                                            ? Icons.keyboard_arrow_down_rounded
                                            : Icons.keyboard_arrow_right_rounded,
                                        size: 14,
                                        color: kAlnTextSec,
                                      ),
                                      isSelected: currentPath.contains('/agenda'),
                                      onTap: () {
                                        setState(() {
                                          _agendaExpanded = !_agendaExpanded;
                                        });
                                      },
                                    ),
                                    if (_agendaExpanded) ...[
                                      Padding(
                                        padding: const EdgeInsets.only(left: 12.0),
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.stretch,
                                          children: [
                                            _AlnSubNavItem(
                                              label: 'Usuários',
                                              icon: Icons.people_outline_rounded,
                                              isSelected: currentPath == '/alinhamento/operacao/plataformas/agenda/usuarios' ||
                                                  currentPath == '/alinhamento/operacao/agenda/usuarios',
                                              onTap: () => context.go('/alinhamento/operacao/plataformas/agenda/usuarios'),
                                            ),
                                            _AlnSubNavItem(
                                              label: 'Biblioteca de Imagens',
                                              icon: Icons.image_search_rounded,
                                              isSelected: currentPath == '/alinhamento/operacao/plataformas/agenda/biblioteca-imagens' ||
                                                  currentPath == '/alinhamento/operacao/agenda/biblioteca-imagens',
                                              onTap: () => context.go('/alinhamento/operacao/plataformas/agenda/biblioteca-imagens'),
                                            ),
                                            _AlnSubNavItem(
                                              label: 'Preço, Margem e Finanças',
                                              icon: Icons.attach_money_rounded,
                                              isSelected: currentPath == '/alinhamento/operacao/plataformas/agenda/financas',
                                              onTap: () => context.go('/alinhamento/operacao/plataformas/agenda/financas'),
                                            ),
                                            _AlnSubNavItem(
                                              label: 'Simulador de Contrato',
                                              icon: Icons.calculate_rounded,
                                              isSelected: currentPath == '/alinhamento/operacao/plataformas/agenda/simulador-contrato',
                                              onTap: () => context.go('/alinhamento/operacao/plataformas/agenda/simulador-contrato'),
                                            ),
                                            _AlnSubNavItem(
                                              label: 'Tarefas',
                                              icon: Icons.task_alt_rounded,
                                              isSelected: currentPath == '/alinhamento/operacao/plataformas/agenda/tarefas' ||
                                                  currentPath == '/alinhamento/operacao/agenda/tarefas',
                                              onTap: () => context.go('/alinhamento/operacao/plataformas/agenda/tarefas'),
                                            ),
                                            _AlnSubNavItem(
                                              label: 'Ambiente de Teste',
                                              icon: Icons.science_rounded,
                                              isSelected: currentPath == '/alinhamento/operacao/plataformas/agenda/ambiente-teste',
                                              onTap: () => context.go('/alinhamento/operacao/plataformas/agenda/ambiente-teste'),
                                            ),
                                            _AlnSubNavItem(
                                              label: 'Branding White Label',
                                              icon: Icons.palette_rounded,
                                              isSelected: currentPath == '/alinhamento/operacao/plataformas/agenda/whitelabel',
                                              onTap: () => context.go('/alinhamento/operacao/plataformas/agenda/whitelabel'),
                                            ),
                                            _AlnSubNavItem(
                                              label: 'Personalizar Marca',
                                              icon: Icons.brush_rounded,
                                              isSelected: currentPath == '/alinhamento/operacao/plataformas/agenda/personalizar-marca',
                                              onTap: () => context.go('/alinhamento/operacao/plataformas/agenda/personalizar-marca'),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                    const SizedBox(height: 4),
                                    _AlnSubNavItem(
                                      label: 'AutoFlow',
                                      icon: Icons.directions_car_rounded,
                                      leading: platformIcon(
                                        'auto_flow',
                                        Icons.directions_car_rounded,
                                        fallbackColor: const Color(0xFF14B8A6),
                                      ),
                                      trailing: Icon(
                                        _autoflowExpanded
                                            ? Icons.keyboard_arrow_down_rounded
                                            : Icons.keyboard_arrow_right_rounded,
                                        size: 14,
                                        color: kAlnTextSec,
                                      ),
                                      isSelected: currentPath.contains('/autoflow'),
                                      onTap: () {
                                        setState(() {
                                          _autoflowExpanded = !_autoflowExpanded;
                                        });
                                      },
                                    ),
                                    if (_autoflowExpanded) ...[
                                      Padding(
                                        padding: const EdgeInsets.only(left: 12.0),
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.stretch,
                                          children: [
                                            _AlnSubNavItem(
                                              label: 'Usuários',
                                              icon: Icons.people_outline_rounded,
                                              isSelected: currentPath == '/alinhamento/operacao/plataformas/autoflow/usuarios',
                                              onTap: () => context.go('/alinhamento/operacao/plataformas/autoflow/usuarios'),
                                            ),
                                            _AlnSubNavItem(
                                              label: 'Planos',
                                              icon: Icons.workspace_premium_outlined,
                                              isSelected: currentPath == '/alinhamento/operacao/plataformas/autoflow/planos',
                                              onTap: () => context.go('/alinhamento/operacao/plataformas/autoflow/planos'),
                                            ),
                                            _AlnSubNavItem(
                                              label: 'Marca',
                                              icon: Icons.palette_outlined,
                                              isSelected: currentPath == '/alinhamento/operacao/plataformas/autoflow/marca',
                                              onTap: () => context.go('/alinhamento/operacao/plataformas/autoflow/marca'),
                                            ),
                                            _AlnSubNavItem(
                                              label: 'Versões & Distribuição',
                                              icon: Icons.system_update_rounded,
                                              isSelected: currentPath == '/alinhamento/operacao/plataformas/autoflow/versoes',
                                              onTap: () => context.go('/alinhamento/operacao/plataformas/autoflow/versoes'),
                                            ),
                                            _AlnSubNavItem(
                                              label: 'Relatórios',
                                              icon: Icons.analytics_outlined,
                                              isSelected: currentPath == '/alinhamento/operacao/plataformas/autoflow/relatorios',
                                              onTap: () => context.go('/alinhamento/operacao/plataformas/autoflow/relatorios'),
                                            ),
                                            _AlnSubNavItem(
                                              label: 'Financeiro',
                                              icon: Icons.account_balance_wallet_outlined,
                                              isSelected: currentPath == '/alinhamento/operacao/plataformas/autoflow/financeiro',
                                              onTap: () => context.go('/alinhamento/operacao/plataformas/autoflow/financeiro'),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                    const SizedBox(height: 4),
                                    _AlnSubNavItem(
                                      label: 'ConectaPlay',
                                      icon: Icons.play_circle_filled_rounded,
                                      leading: platformIcon(
                                        'conecta_play',
                                        Icons.play_circle_filled_rounded,
                                        fallbackColor: const Color(0xFFEC4899),
                                      ),
                                      trailing: Icon(
                                        _conectaplayExpanded
                                            ? Icons.keyboard_arrow_down_rounded
                                            : Icons.keyboard_arrow_right_rounded,
                                        size: 14,
                                        color: kAlnTextSec,
                                      ),
                                      isSelected: currentPath.contains('/conectaplay') ||
                                          currentPath.startsWith('/alinhamento/business/iptv'),
                                      onTap: () {
                                        setState(() {
                                          _conectaplayExpanded = !_conectaplayExpanded;
                                        });
                                      },
                                    ),
                                    if (_conectaplayExpanded) ...[
                                      Padding(
                                        padding: const EdgeInsets.only(left: 12.0),
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.stretch,
                                          children: [
                                            _AlnSubNavItem(
                                              label: 'Clientes',
                                              icon: Icons.people_alt_rounded,
                                              isSelected: currentPath == '/alinhamento/business/iptv' ||
                                                  currentPath == '/alinhamento/business/iptv/clientes',
                                              onTap: () => context.go('/alinhamento/business/iptv/clientes'),
                                            ),
                                            _AlnSubNavItem(
                                              label: 'Painéis',
                                              icon: Icons.dns_rounded,
                                              isSelected: currentPath == '/alinhamento/business/iptv/paineis',
                                              onTap: () => context.go('/alinhamento/business/iptv/paineis'),
                                            ),
                                            _AlnSubNavItem(
                                              label: 'Usuários',
                                              icon: Icons.people_outline_rounded,
                                              isSelected: currentPath == '/alinhamento/operacao/plataformas/conectaplay/usuarios',
                                              onTap: () => context.go('/alinhamento/operacao/plataformas/conectaplay/usuarios'),
                                            ),
                                            _AlnSubNavItem(
                                              label: 'Preço, Margem e Finanças',
                                              icon: Icons.attach_money_rounded,
                                              isSelected: currentPath == '/alinhamento/operacao/plataformas/conectaplay/financas',
                                              onTap: () => context.go('/alinhamento/operacao/plataformas/conectaplay/financas'),
                                            ),
                                            _AlnSubNavItem(
                                              label: 'Simulador de Contrato',
                                              icon: Icons.calculate_rounded,
                                              isSelected: currentPath == '/alinhamento/operacao/plataformas/conectaplay/simulador-contrato',
                                              onTap: () => context.go('/alinhamento/operacao/plataformas/conectaplay/simulador-contrato'),
                                            ),
                                            _AlnSubNavItem(
                                              label: 'Ambiente de Teste',
                                              icon: Icons.science_rounded,
                                              isSelected: currentPath == '/alinhamento/operacao/plataformas/conectaplay/ambiente-teste',
                                              onTap: () => context.go('/alinhamento/operacao/plataformas/conectaplay/ambiente-teste'),
                                            ),
                                            _AlnSubNavItem(
                                              label: 'Logs de Erros',
                                              icon: Icons.bug_report_outlined,
                                              isSelected: currentPath == '/alinhamento/operacao/plataformas/conectaplay/logs-erros',
                                              onTap: () => context.go('/alinhamento/operacao/plataformas/conectaplay/logs-erros'),
                                            ),
                                            _AlnSubNavItem(
                                              label: 'Instalações',
                                              icon: Icons.phonelink_setup_rounded,
                                              isSelected: currentPath == '/alinhamento/operacao/plataformas/conectaplay/instalacoes',
                                              onTap: () => context.go('/alinhamento/operacao/plataformas/conectaplay/instalacoes'),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                    const SizedBox(height: 4),
                                    _AlnSubNavItem(
                                      label: 'Triforce',
                                      icon: Icons.auto_awesome_rounded,
                                      leading: platformIcon(
                                        'alinhamento',
                                        Icons.auto_awesome_rounded,
                                        fallbackAsset: 'assets/icons/trident.png',
                                        fallbackColor: const Color(0xFF8B5CF6),
                                      ),
                                      trailing: Icon(
                                        _triforceExpanded
                                            ? Icons.keyboard_arrow_down_rounded
                                            : Icons.keyboard_arrow_right_rounded,
                                        size: 14,
                                        color: kAlnTextSec,
                                      ),
                                      isSelected: currentPath.contains('/triforce'),
                                      onTap: () {
                                        setState(() {
                                          _triforceExpanded = !_triforceExpanded;
                                        });
                                      },
                                    ),
                                    if (_triforceExpanded) ...[
                                      Padding(
                                        padding: const EdgeInsets.only(left: 12.0),
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.stretch,
                                          children: [
                                            _AlnSubNavItem(
                                              label: 'Usuários',
                                              icon: Icons.people_outline_rounded,
                                              isSelected: currentPath == '/alinhamento/operacao/plataformas/triforce/usuarios',
                                              onTap: () => context.go('/alinhamento/operacao/plataformas/triforce/usuarios'),
                                            ),
                                            _AlnSubNavItem(
                                              label: 'Planos',
                                              icon: Icons.workspace_premium_rounded,
                                              isSelected: currentPath == '/alinhamento/operacao/plataformas/triforce/planos',
                                              onTap: () => context.go('/alinhamento/operacao/plataformas/triforce/planos'),
                                            ),
                                            _AlnSubNavItem(
                                              label: 'Logs de Erros',
                                              icon: Icons.bug_report_outlined,
                                              isSelected: currentPath == '/alinhamento/operacao/plataformas/triforce/logs-erros',
                                              trailing: ref.watch(errorLogsUnreadProvider) > 0 ? const UnreadDot() : null,
                                              onTap: () => context.go('/alinhamento/operacao/plataformas/triforce/logs-erros'),
                                            ),
                                            _AlnSubNavItem(
                                              label: 'Instalações do App',
                                              icon: Icons.install_mobile_outlined,
                                              isSelected: currentPath == '/alinhamento/operacao/plataformas/triforce/instalacoes',
                                              onTap: () => context.go('/alinhamento/operacao/plataformas/triforce/instalacoes'),
                                            ),
                                            _AlnSubNavItem(
                                              label: 'Marca',
                                              icon: Icons.brush_rounded,
                                              isSelected: currentPath == '/alinhamento/operacao/plataformas/triforce/marca',
                                              onTap: () => context.go('/alinhamento/operacao/plataformas/triforce/marca'),
                                            ),
                                            _AlnSubNavItem(
                                              label: 'Versões & Distribuição',
                                              icon: Icons.system_update_rounded,
                                              isSelected: currentPath == '/alinhamento/operacao/plataformas/triforce/versoes',
                                              onTap: () => context.go('/alinhamento/operacao/plataformas/triforce/versoes'),
                                            ),
                                            _AlnSubNavItem(
                                              label: 'Relatórios',
                                              icon: Icons.analytics_outlined,
                                              isSelected: currentPath == '/alinhamento/operacao/plataformas/triforce/relatorios',
                                              onTap: () => context.go('/alinhamento/operacao/plataformas/triforce/relatorios'),
                                            ),
                                            _AlnSubNavItem(
                                              label: 'Financeiro',
                                              icon: Icons.account_balance_wallet_outlined,
                                              isSelected: currentPath == '/alinhamento/operacao/plataformas/triforce/financeiro',
                                              onTap: () => context.go('/alinhamento/operacao/plataformas/triforce/financeiro'),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                    const SizedBox(height: 4),
                                    _AlnSubNavItem(
                                      label: 'BioFlow',
                                      icon: Icons.nfc_rounded,
                                      leading: platformIcon(
                                        'bioflow',
                                        Icons.nfc_rounded,
                                        fallbackColor: const Color(0xFF8B5CF6),
                                      ),
                                      trailing: Icon(
                                        _bioflowExpanded
                                            ? Icons.keyboard_arrow_down_rounded
                                            : Icons.keyboard_arrow_right_rounded,
                                        size: 14,
                                        color: kAlnTextSec,
                                      ),
                                      isSelected: currentPath.contains('/bioflow'),
                                      onTap: () {
                                        setState(() {
                                          _bioflowExpanded = !_bioflowExpanded;
                                        });
                                      },
                                    ),
                                    if (_bioflowExpanded) ...[
                                      Padding(
                                        padding: const EdgeInsets.only(left: 12.0),
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.stretch,
                                          children: [
                                            _AlnSubNavItem(
                                              label: 'BioSites',
                                              icon: Icons.web_rounded,
                                              isSelected: currentPath == '/alinhamento/operacao/plataformas/bioflow/biosites',
                                              onTap: () => context.go('/alinhamento/operacao/plataformas/bioflow/biosites'),
                                            ),
                                            _AlnSubNavItem(
                                              label: 'Plaquinhas NFC',
                                              icon: Icons.nfc_rounded,
                                              isSelected: currentPath == '/alinhamento/operacao/plataformas/bioflow/plaquinhas',
                                              onTap: () => context.go('/alinhamento/operacao/plataformas/bioflow/plaquinhas'),
                                            ),
                                            _AlnSubNavItem(
                                              label: 'Análises',
                                              icon: Icons.insights_rounded,
                                              isSelected: currentPath == '/alinhamento/operacao/plataformas/bioflow/analises',
                                              onTap: () => context.go('/alinhamento/operacao/plataformas/bioflow/analises'),
                                            ),
                                            _AlnSubNavItem(
                                              label: 'Usuários',
                                              icon: Icons.people_outline_rounded,
                                              isSelected: currentPath == '/alinhamento/operacao/plataformas/bioflow/usuarios',
                                              onTap: () => context.go('/alinhamento/operacao/plataformas/bioflow/usuarios'),
                                            ),
                                            _AlnSubNavItem(
                                              label: 'Planos',
                                              icon: Icons.workspace_premium_rounded,
                                              isSelected: currentPath == '/alinhamento/operacao/plataformas/bioflow/planos',
                                              onTap: () => context.go('/alinhamento/operacao/plataformas/bioflow/planos'),
                                            ),
                                            _AlnSubNavItem(
                                              label: 'Marca',
                                              icon: Icons.palette_outlined,
                                              isSelected: currentPath == '/alinhamento/operacao/plataformas/bioflow/marca',
                                              onTap: () => context.go('/alinhamento/operacao/plataformas/bioflow/marca'),
                                            ),
                                            _AlnSubNavItem(
                                              label: 'Versões & Distribuição',
                                              icon: Icons.system_update_rounded,
                                              isSelected: currentPath == '/alinhamento/operacao/plataformas/bioflow/versoes',
                                              onTap: () => context.go('/alinhamento/operacao/plataformas/bioflow/versoes'),
                                            ),
                                            _AlnSubNavItem(
                                              label: 'Relatórios',
                                              icon: Icons.analytics_outlined,
                                              isSelected: currentPath == '/alinhamento/operacao/plataformas/bioflow/relatorios',
                                              onTap: () => context.go('/alinhamento/operacao/plataformas/bioflow/relatorios'),
                                            ),
                                            _AlnSubNavItem(
                                              label: 'Financeiro',
                                              icon: Icons.account_balance_wallet_outlined,
                                              isSelected: currentPath == '/alinhamento/operacao/plataformas/bioflow/financeiro',
                                              onTap: () => context.go('/alinhamento/operacao/plataformas/bioflow/financeiro'),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                    const SizedBox(height: 4),
                                    _AlnSubNavItem(
                                      label: 'Logs de Erros',
                                      icon: Icons.bug_report_outlined,
                                      isSelected: currentPath == '/alinhamento/operacao/plataformas/logs-erros',
                                      trailing: ref.watch(errorLogsUnreadProvider) > 0 ? const UnreadDot() : null,
                                      onTap: () => context.go('/alinhamento/operacao/plataformas/logs-erros'),
                                    ),
                                    _AlnSubNavItem(
                                      label: 'Gerenciamento de Sites',
                                      icon: Icons.language_rounded,
                                      isSelected: currentPath == '/alinhamento/operacao/plataformas/sites',
                                      onTap: () => context.go('/alinhamento/operacao/plataformas/sites'),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ],
                      );
                    },
                  ),
                  // ── Item INFRAESTRUTURAS DE IA ──
                  Builder(
                    builder: (context) {
                      final currentPath = alnCurrentUri(context).path;
                      final isInfraIaActive = currentPath.startsWith('/alinhamento/operacao/infra-ia');
                      void toggle() {
                        setState(() {
                          if (!_infraIaExpanded) _fecharOutrosGrupos('infraIa');
                          _infraIaExpanded = !_infraIaExpanded;
                        });
                      }

                      return _RailGroup(
                        recolhida: recolhida,
                        children: [
                          _AlnSideNavItem(
                            destino: const (
                              icon: Icons.auto_awesome_outlined,
                              selectedIcon: Icons.auto_awesome_rounded,
                              label: 'Infraestruturas de IA',
                              rota: '/alinhamento/operacao/infra-ia/imobgrowth/mercado',
                              navIndex: AlnBottomNav.infraIa,
                              asset: null,
                            ),
                            // Destaca o grupo só quando recolhido: aberto, o destaque fica no item filho.
                            isSelected: isInfraIaActive && (!_infraIaExpanded || recolhida),
                            recolhida: recolhida,
                            badge: recolhida ? null : 'IA',
                            trailing: recolhida
                                ? null
                                : GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTap: toggle,
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
                                      child: Icon(
                                        _infraIaExpanded
                                            ? Icons.keyboard_arrow_down_rounded
                                            : Icons.keyboard_arrow_right_rounded,
                                        size: 16,
                                        color: isInfraIaActive ? const Color(0xFF00E5FF) : kAlnTextSec,
                                      ),
                                    ),
                                  ),
                            onTap: recolhida
                                ? () => context.go('/alinhamento/operacao/infra-ia/imobgrowth/mercado')
                                : toggle,
                          ),
                          if (_infraIaExpanded || recolhida)
                            Padding(
                              padding: const EdgeInsets.only(left: 18.0, top: 2.0, bottom: 4.0),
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
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    _AlnSubNavItem(
                                      label: _infraName(InfraWorkspaceConfig.imobgrowth),
                                      icon: Icons.real_estate_agent_rounded,
                                      leading: _infraLogo(InfraWorkspaceConfig.imobgrowth),
                                      trailing: Icon(
                                        _imobgrowthExpanded
                                            ? Icons.keyboard_arrow_down_rounded
                                            : Icons.keyboard_arrow_right_rounded,
                                        size: 14,
                                        color: kAlnTextSec,
                                      ),
                                      isSelected: currentPath.contains('/infra-ia/imobgrowth') && !_imobgrowthExpanded,
                                      onTap: () => setState(() => _imobgrowthExpanded = !_imobgrowthExpanded),
                                    ),
                                    if (_imobgrowthExpanded)
                                      Padding(
                                        padding: const EdgeInsets.only(left: 12.0),
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.stretch,
                                          children: [
                                            _AlnSubNavItem(
                                              label: 'Mercado',
                                              icon: Icons.public_rounded,
                                              isSelected: currentPath ==
                                                  '/alinhamento/operacao/infra-ia/imobgrowth/mercado',
                                              onTap: () =>
                                                  context.go('/alinhamento/operacao/infra-ia/imobgrowth/mercado'),
                                            ),
                                            _AlnSubNavItem(
                                              label: 'Nichos',
                                              icon: Icons.hub_rounded,
                                              isSelected: currentPath
                                                  .startsWith('/alinhamento/operacao/infra-ia/imobgrowth/nichos'),
                                              onTap: () =>
                                                  context.go('/alinhamento/operacao/infra-ia/imobgrowth/nichos'),
                                            ),
                                            _AlnSubNavItem(
                                              label: 'Dores',
                                              icon: Icons.healing_rounded,
                                              isSelected: currentPath ==
                                                  '/alinhamento/operacao/infra-ia/imobgrowth/dores',
                                              onTap: () =>
                                                  context.go('/alinhamento/operacao/infra-ia/imobgrowth/dores'),
                                            ),
                                            _AlnSubNavItem(
                                              label: 'Persona',
                                              icon: Icons.person_search_rounded,
                                              isSelected: currentPath ==
                                                  '/alinhamento/operacao/infra-ia/imobgrowth/personas',
                                              onTap: () =>
                                                  context.go('/alinhamento/operacao/infra-ia/imobgrowth/personas'),
                                            ),
                                            _AlnSubNavItem(
                                              label: 'Marca',
                                              icon: Icons.palette_outlined,
                                              isSelected: currentPath == '/alinhamento/operacao/infra-ia/imobgrowth/marca',
                                              onTap: () => context.go('/alinhamento/operacao/infra-ia/imobgrowth/marca'),
                                            ),
                                            _AlnSubNavItem(
                                              label: 'Mecanismo / Oferta',
                                              icon: Icons.diamond_rounded,
                                              isSelected: currentPath == '/alinhamento/operacao/infra-ia/imobgrowth/oferta',
                                              onTap: () => context.go('/alinhamento/operacao/infra-ia/imobgrowth/oferta'),
                                            ),
                                            _AlnSubNavItem(
                                              label: 'Extração Maps',
                                              icon: Icons.travel_explore_rounded,
                                              isSelected: currentPath == '/alinhamento/operacao/infra-ia/imobgrowth/extracao-maps',
                                              onTap: () => context.go('/alinhamento/operacao/infra-ia/imobgrowth/extracao-maps'),
                                            ),
                                            _AlnSubNavItem(
                                              label: 'Infraestrutura',
                                              icon: Icons.layers_rounded,
                                              trailing: Icon(
                                                _imobInfraExpanded
                                                    ? Icons.keyboard_arrow_down_rounded
                                                    : Icons.keyboard_arrow_right_rounded,
                                                size: 14,
                                                color: kAlnTextSec,
                                              ),
                                              // Destaca o grupo só quando recolhido: aberto, o destaque fica na camada.
                                              isSelected: currentPath.startsWith('/alinhamento/operacao/infra-ia/imobgrowth/infraestrutura') && !_imobInfraExpanded,
                                              onTap: () => setState(() => _imobInfraExpanded = !_imobInfraExpanded),
                                            ),
                                            if (_imobInfraExpanded)
                                              Padding(
                                                padding: const EdgeInsets.only(left: 12.0),
                                                child: Column(
                                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                                  children: [
                                                    _AlnSubNavItem(
                                                      label: 'Dados',
                                                      icon: Icons.storage_rounded,
                                                      isSelected: currentPath == '/alinhamento/operacao/infra-ia/imobgrowth/infraestrutura/dados',
                                                      onTap: () => context.go('/alinhamento/operacao/infra-ia/imobgrowth/infraestrutura/dados'),
                                                    ),
                                                    _AlnSubNavItem(
                                                      label: 'Inteligência',
                                                      icon: Icons.psychology_rounded,
                                                      isSelected: currentPath == '/alinhamento/operacao/infra-ia/imobgrowth/infraestrutura/inteligencia',
                                                      onTap: () => context.go('/alinhamento/operacao/infra-ia/imobgrowth/infraestrutura/inteligencia'),
                                                    ),
                                                    _AlnSubNavItem(
                                                      label: 'Orquestração',
                                                      icon: Icons.account_tree_rounded,
                                                      isSelected: currentPath == '/alinhamento/operacao/infra-ia/imobgrowth/infraestrutura/orquestracao',
                                                      onTap: () => context.go('/alinhamento/operacao/infra-ia/imobgrowth/infraestrutura/orquestracao'),
                                                    ),
                                                    _AlnSubNavItem(
                                                      label: 'Interface',
                                                      icon: Icons.forum_rounded,
                                                      isSelected: currentPath == '/alinhamento/operacao/infra-ia/imobgrowth/infraestrutura/interface',
                                                      onTap: () => context.go('/alinhamento/operacao/infra-ia/imobgrowth/infraestrutura/interface'),
                                                    ),
                                                    _AlnSubNavItem(
                                                      label: 'Governança',
                                                      icon: Icons.verified_user_rounded,
                                                      isSelected: currentPath == '/alinhamento/operacao/infra-ia/imobgrowth/infraestrutura/governanca',
                                                      onTap: () => context.go('/alinhamento/operacao/infra-ia/imobgrowth/infraestrutura/governanca'),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            _AlnSubNavItem(
                                              label: 'Banco de Módulos',
                                              icon: Icons.extension_rounded,
                                              isSelected: currentPath == '/alinhamento/operacao/infra-ia/imobgrowth/modulos',
                                              onTap: () => context.go('/alinhamento/operacao/infra-ia/imobgrowth/modulos'),
                                            ),
                                            _AlnSubNavItem(
                                              label: 'Precificação',
                                              icon: Icons.price_change_outlined,
                                              isSelected: currentPath ==
                                                  '/alinhamento/operacao/infra-ia/imobgrowth/precificacao',
                                              onTap: () =>
                                                  context.go('/alinhamento/operacao/infra-ia/imobgrowth/precificacao'),
                                            ),
                                            _AlnSubNavItem(
                                              label: 'Relatórios',
                                              icon: Icons.assignment_outlined,
                                              isSelected: currentPath ==
                                                  '/alinhamento/operacao/infra-ia/imobgrowth/relatorios',
                                              onTap: () =>
                                                  context.go('/alinhamento/operacao/infra-ia/imobgrowth/relatorios'),
                                            ),
                                            _AlnSubNavItem(
                                              label: 'Tarefas',
                                              icon: Icons.task_alt_rounded,
                                              isSelected: currentPath == '/alinhamento/operacao/infra-ia/imobgrowth/tarefas',
                                              onTap: () => context.go('/alinhamento/operacao/infra-ia/imobgrowth/tarefas'),
                                            ),
                                            _AlnSubNavItem(
                                              label: 'Financeiro',
                                              icon: Icons.account_balance_wallet_outlined,
                                              isSelected: currentPath == '/alinhamento/operacao/infra-ia/imobgrowth/financeiro',
                                              onTap: () => context.go('/alinhamento/operacao/infra-ia/imobgrowth/financeiro'),
                                            ),
                                            _AlnSubNavItem(
                                              label: 'Aplicações',
                                              icon: Icons.apps_rounded,
                                              trailing: Icon(
                                                _imobAppsExpanded
                                                    ? Icons.keyboard_arrow_down_rounded
                                                    : Icons.keyboard_arrow_right_rounded,
                                                size: 14,
                                                color: kAlnTextSec,
                                              ),
                                              isSelected: (currentPath.startsWith('/alinhamento/operacao/infra-ia/imobgrowth/app') ||
                                                      currentPath == '/alinhamento/operacao/infra-ia/imobgrowth/sites' ||
                                                      currentPath == '/alinhamento/operacao/infra-ia/imobgrowth/logs-erros') &&
                                                  !_imobAppsExpanded,
                                              onTap: () => setState(() => _imobAppsExpanded = !_imobAppsExpanded),
                                            ),
                                            if (_imobAppsExpanded)
                                              Padding(
                                                padding: const EdgeInsets.only(left: 12.0),
                                                child: Column(
                                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                                  children: [
                                                    _AlnSubNavItem(
                                                      label: 'ImobGrowth App',
                                                      icon: Icons.phone_iphone_rounded,
                                                      isSelected: currentPath.startsWith('/alinhamento/operacao/infra-ia/imobgrowth/app') ||
                                                          currentPath == '/alinhamento/operacao/infra-ia/imobgrowth/logs-erros',
                                                      onTap: () => context.go('/alinhamento/operacao/infra-ia/imobgrowth/app'),
                                                    ),
                                                    _AlnSubNavItem(
                                                      label: 'ImobGrowth Sites',
                                                      icon: Icons.language_rounded,
                                                      isSelected: currentPath == '/alinhamento/operacao/infra-ia/imobgrowth/sites',
                                                      onTap: () => context.go('/alinhamento/operacao/infra-ia/imobgrowth/sites'),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                    ..._generatedInfraRail(context, currentPath),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                  if (negocioDestinos.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    _buildSectionHeader('NEGÓCIO', recolhida),
                    for (final d in negocioDestinos)
                      if (d.navIndex == AlnBottomNav.business) ...[
                        Builder(
                          builder: (context) {
                            final currentUri = alnCurrentUri(context);
                            final isNichosRoute = currentUri.path == '/alinhamento/business/nichos';
                            final isPrecificacaoRoute = currentUri.path == '/alinhamento/business/precificacao';
                            final isRelatoriosRoute = currentUri.path == '/alinhamento/business/relatorios';
                            final isBiz = currentUri.path == '/alinhamento/business';
                            final activeAba = isBiz
                                ? int.tryParse(currentUri.queryParameters['aba'] ?? '9') ?? 9
                                : -1;
                            final isInfraActive = isNichosRoute ||
                                isPrecificacaoRoute ||
                                isRelatoriosRoute ||
                                (isBiz &&
                                    activeAba != 13 &&
                                    activeAba != 2 &&
                                    activeAba != 15 &&
                                    activeAba != 16);
                            return _RailGroup(
                              recolhida: recolhida,
                              children: [
                                _AlnSideNavItem(
                                  destino: d,
                                  isSelected: isInfraActive,
                                  recolhida: recolhida,
                                  badge: recolhida ? null : '${_businessSubItems.length} ÁREAS',
                                  trailing: recolhida
                                      ? null
                                      : GestureDetector(
                                          behavior: HitTestBehavior.opaque,
                                          onTap: () {
                                            setState(() {
                                              if (!_businessExpanded) _fecharOutrosGrupos('business');
                                              _businessExpanded = !_businessExpanded;
                                            });
                                          },
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
                                            child: Icon(
                                              _businessExpanded
                                                  ? Icons.keyboard_arrow_down_rounded
                                                  : Icons.keyboard_arrow_right_rounded,
                                              size: 16,
                                              color: isInfraActive
                                                  ? const Color(0xFFA78BFA)
                                                  : kAlnTextSec,
                                            ),
                                          ),
                                        ),
                                  onTap: () {
                                    setState(() {
                                      if (!_businessExpanded) _fecharOutrosGrupos('business');
                                      _businessExpanded = !_businessExpanded;
                                    });
                                    if (!isInfraActive) {
                                      AlnBottomNav.ir(context, d.rota);
                                    }
                                  },
                                ),
                                if (_businessExpanded || recolhida) ...[
                                  Padding(
                                    padding: const EdgeInsets.only(left: 18.0, top: 2.0, bottom: 4.0),
                                    child: Container(
                                      decoration: BoxDecoration(
                                        border: Border(
                                          left: BorderSide(
                                            color: brandColor.withValues(alpha: 0.25),
                                            width: 1.5,
                                          ),
                                        ),
                                      ),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.stretch,
                                        children: [
                                          for (final sub in _businessSubItems)
                                            _AlnSubNavItem(
                                              label: sub.label,
                                              icon: sub.icon,
                                              asset: sub.asset,
                                              isSelected: sub.aba == 17
                                                  ? isNichosRoute
                                                  : sub.aba == 18
                                                      ? isPrecificacaoRoute
                                                      : sub.aba == 19
                                                          ? isRelatoriosRoute
                                                          : (isBiz && activeAba == sub.aba),
                                              onTap: () {
                                                if (sub.aba == 17) {
                                                  context.go('/alinhamento/business/nichos');
                                                } else if (sub.aba == 18) {
                                                  context.go('/alinhamento/business/precificacao');
                                                } else if (sub.aba == 19) {
                                                  context.go('/alinhamento/business/relatorios');
                                                } else {
                                                  context.go('/alinhamento/business?aba=${sub.aba}');
                                                }
                                              },
                                            ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            );
                          },
                        ),
                      ] else if (d.navIndex == AlnBottomNav.marketing) ...[
                        Builder(
                          builder: (context) {
                            final currentUri = alnCurrentUri(context);
                            final isBiz = currentUri.path == '/alinhamento/business';
                            final activeAba = isBiz
                                ? int.tryParse(currentUri.queryParameters['aba'] ?? '')
                                : null;
                            final isMarketingActive = (isBiz && activeAba == 16) ||
                                currentUri.path == '/alinhamento/business/imagens-marketing' ||
                                currentUri.path == '/alinhamento/business/links';
                            return _RailGroup(
                              recolhida: recolhida,
                              children: [
                                _AlnSideNavItem(
                                  destino: d,
                                  isSelected: isMarketingActive,
                                  recolhida: recolhida,
                                  badge: recolhida ? null : '3 TELAS',
                                  trailing: recolhida
                                      ? null
                                      : GestureDetector(
                                          behavior: HitTestBehavior.opaque,
                                          onTap: () {
                                            setState(() {
                                              _marketingExpanded = !_marketingExpanded;
                                            });
                                          },
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
                                            child: Icon(
                                              _marketingExpanded
                                                  ? Icons.keyboard_arrow_down_rounded
                                                  : Icons.keyboard_arrow_right_rounded,
                                              size: 16,
                                              color: isMarketingActive
                                                  ? const Color(0xFFEC4899)
                                                  : kAlnTextSec,
                                            ),
                                          ),
                                        ),
                                  onTap: () {
                                    setState(() {
                                      _marketingExpanded = !_marketingExpanded;
                                    });
                                    AlnBottomNav.ir(context, '/alinhamento/business?aba=16');
                                  },
                                ),
                                if (_marketingExpanded || recolhida) ...[
                                  Padding(
                                    padding: const EdgeInsets.only(left: 18.0, top: 2.0, bottom: 4.0),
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
                                        crossAxisAlignment: CrossAxisAlignment.stretch,
                                        children: [
                                          for (final sub in _marketingSubItems)
                                            _AlnSubNavItem(
                                              label: sub.label,
                                              icon: sub.icon,
                                              asset: sub.asset,
                                              isSelected: isBiz && activeAba == sub.aba,
                                              onTap: () {
                                                context.go('/alinhamento/business?aba=${sub.aba}');
                                              },
                                            ),
                                          _AlnSubNavItem(
                                            label: 'Imagens de Marketing',
                                            icon: Icons.photo_library_rounded,
                                            isSelected: currentUri.path == '/alinhamento/business/imagens-marketing',
                                            onTap: () => context.go('/alinhamento/business/imagens-marketing'),
                                          ),
                                          _AlnSubNavItem(
                                            label: 'Links',
                                            icon: Icons.link_rounded,
                                            isSelected: currentUri.path == '/alinhamento/business/links',
                                            onTap: () => context.go('/alinhamento/business/links'),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            );
                          },
                        ),
                      ] else if (d.navIndex == AlnBottomNav.bizFinanceiro) ...[
                        Builder(
                          builder: (context) {
                            final currentUri = alnCurrentUri(context);
                            final isBiz = currentUri.path == '/alinhamento/business';
                            final activeAba = isBiz
                                ? int.tryParse(currentUri.queryParameters['aba'] ?? '')
                                : null;
                            final isFinanceiroActive = isBiz && (activeAba == 13 || activeAba == 2);
                            final activeSub = isBiz
                                ? int.tryParse(currentUri.queryParameters['sub'] ?? (activeAba == 2 ? '2' : '0')) ?? 0
                                : -1;
                            return _RailGroup(
                              recolhida: recolhida,
                              children: [
                                _AlnSideNavItem(
                                  destino: d,
                                  isSelected: isFinanceiroActive,
                                  recolhida: recolhida,
                                  badge: recolhida ? null : '5 TELAS',
                                  trailing: recolhida
                                      ? null
                                      : GestureDetector(
                                          behavior: HitTestBehavior.opaque,
                                          onTap: () {
                                            setState(() {
                                              _bizFinanceiroExpanded = !_bizFinanceiroExpanded;
                                            });
                                          },
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
                                            child: Icon(
                                              _bizFinanceiroExpanded
                                                  ? Icons.keyboard_arrow_down_rounded
                                                  : Icons.keyboard_arrow_right_rounded,
                                              size: 16,
                                              color: isFinanceiroActive
                                                  ? const Color(0xFF10B981)
                                                  : kAlnTextSec,
                                            ),
                                          ),
                                        ),
                                  onTap: () {
                                    setState(() {
                                      _bizFinanceiroExpanded = !_bizFinanceiroExpanded;
                                    });
                                    AlnBottomNav.ir(context, '/alinhamento/business?aba=13&sub=0');
                                  },
                                ),
                                if (_bizFinanceiroExpanded || recolhida) ...[
                                  Padding(
                                    padding: const EdgeInsets.only(left: 18.0, top: 2.0, bottom: 4.0),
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
                                        crossAxisAlignment: CrossAxisAlignment.stretch,
                                        children: [
                                          for (final sub in kBizFinanceiroSubItems)
                                            _AlnSubNavItem(
                                              label: sub.label,
                                              icon: sub.icon,
                                              isSelected: isFinanceiroActive && activeSub == sub.sub,
                                              onTap: () {
                                                context.go('/alinhamento/business?aba=13&sub=${sub.sub}');
                                              },
                                            ),
                                          _AlnSubNavItem(
                                            label: 'Financeiro FGA',
                                            icon: Icons.account_balance_wallet_outlined,
                                            isSelected: currentUri.path == '/alinhamento/operacao/plataformas/sentinela/financeiro',
                                            onTap: () => context.go('/alinhamento/operacao/plataformas/sentinela/financeiro'),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            );
                          },
                        ),
                      ] else
                        _AlnSideNavItem(
                          destino: d,
                          isSelected: sel == destinos.indexOf(d),
                          recolhida: recolhida,
                          onTap: () => AlnBottomNav.ir(context, d.rota),
                        ),
                  ],
                  ],
                ],
              ),
              ),
            ),
            // Recolher / expandir (não existe no drawer do celular)
            if (!widget.emDrawer) ...[
            const Divider(color: kAlnBorder, height: 1),
            Tooltip(
              message: recolhida ? 'Expandir menu' : 'Recolher menu',
              child: InkWell(
                onTap: () => ref.read(alnNavRecolhidaProvider.notifier).alternar(),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(
                    mainAxisAlignment: recolhida ? MainAxisAlignment.center : MainAxisAlignment.start,
                    children: [
                      if (!recolhida) const SizedBox(width: 18),
                      Icon(
                        recolhida
                            ? Icons.keyboard_double_arrow_right_rounded
                            : Icons.keyboard_double_arrow_left_rounded,
                        color: kAlnTextSec,
                        size: 20,
                      ),
                      if (!recolhida) ...[
                        const SizedBox(width: 10),
                        Text('Recolher', style: alnText(12.5, color: kAlnTextSec)),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            ],
          ],
        ),
      ),
      ),
    );
  }

  Widget _buildSectionHeader(String title, bool recolhida) {
    if (recolhida) {
      return const Padding(
        padding: EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        child: Divider(color: kAlnBorder, height: 1),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
      child: Text(
        title,
        style: alnText(
          10,
          weight: FontWeight.w700,
          spacing: 1.2,
          color: kAlnTextSec.withValues(alpha: 0.6),
        ),
      ),
    );
  }
}

/// Scaffold responsivo do Triforce:
/// - No Mobile (< 800px): exibe Scaffold comum com barra de navegação inferior (AlnBottomNav).
/// - No PC / Desktop (>= 800px): organiza em Row com barra lateral fixa (AlnSideNav) e conteúdo expandido.
class AlnScaffold extends ConsumerWidget {
  final int? navIndex;
  final PreferredSizeWidget? appBar;
  final Widget body;
  final Widget? floatingActionButton;
  final FloatingActionButtonLocation? floatingActionButtonLocation;
  final Color? backgroundColor;
  final Widget? bottomSheet;
  final Widget? drawer;
  final bool extendBody;
  final bool extendBodyBehindAppBar;
  final Widget? bottomNavigationBar;
  final bool resizeToAvoidBottomInset;

  /// Mostra o 🤖 Tri flutuante no canto (criar ID, meta anual, hábito e tarefa vital).
  final bool mostrarAssistente;

  const AlnScaffold({
    super.key,
    this.navIndex,
    this.appBar,
    required this.body,
    this.floatingActionButton,
    this.floatingActionButtonLocation,
    this.backgroundColor,
    this.bottomSheet,
    this.drawer,
    this.extendBody = false,
    this.extendBodyBehindAppBar = false,
    this.bottomNavigationBar,
    this.resizeToAvoidBottomInset = true,
    this.mostrarAssistente = true,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Bloqueio diário: sem check-in matinal feito, leva para a página do check-in.
    return CheckinGate(child: _construir(context, ref));
  }

  Widget _construir(BuildContext context, WidgetRef ref) {
    final isDesktop = MediaQuery.sizeOf(context).width >= 800;
    final navFechada = ref.watch(alnNavFechadaProvider);

    // O Tri fica no canto inferior direito; sobe quando a tela tem um botão flutuante próprio.
    final corpo = mostrarAssistente
        ? Stack(
            children: [
              Positioned.fill(child: body),
              Positioned(right: 16, bottom: floatingActionButton != null ? 84 : 16, child: const AssistenteFab()),
            ],
          )
        : body;

    final resolvedNavIndex =
        navIndex ?? (bottomNavigationBar is AlnBottomNav ? (bottomNavigationBar as AlnBottomNav).index : null);

    // Se já estiver dentro de um AlnScaffold pai (ex.: ShellRoute do Segundo Cérebro),
    // não duplica a barra lateral (AlnSideNav) nem o TriforceAppBar.
    if (context.findAncestorWidgetOfExactType<AlnScaffold>() != null) {
      return Scaffold(
        backgroundColor: backgroundColor ?? kAlnBackground,
        appBar: appBar,
        body: corpo,
        bottomSheet: bottomSheet,
        floatingActionButton: floatingActionButton,
        floatingActionButtonLocation: floatingActionButtonLocation,
        extendBody: extendBody,
        extendBodyBehindAppBar: extendBodyBehindAppBar,
        resizeToAvoidBottomInset: resizeToAvoidBottomInset,
      );
    }

    // No celular/PWA o drawer mostra a mesma navegação do PC (AlnSideNav).
    final effectiveDrawer = drawer ??
        Drawer(
          width: 300,
          backgroundColor: kAlnSurface,
          child: AlnSideNav(index: resolvedNavIndex ?? AlnBottomNav.zona, emDrawer: true),
        );

    if (!isDesktop) {
      return Scaffold(
        backgroundColor: backgroundColor ?? kAlnBackground,
        appBar: TriforceAppBar(toolbar: appBar),
        body: corpo,
        drawer: effectiveDrawer,
        bottomSheet: bottomSheet,
        floatingActionButton: floatingActionButton,
        floatingActionButtonLocation: floatingActionButtonLocation,
        extendBody: extendBody,
        extendBodyBehindAppBar: extendBodyBehindAppBar,
        resizeToAvoidBottomInset: resizeToAvoidBottomInset,
        bottomNavigationBar:
            bottomNavigationBar ?? (resolvedNavIndex != null ? AlnBottomNav(index: resolvedNavIndex) : null),
      );
    }

    return Scaffold(
      backgroundColor: backgroundColor ?? kAlnBackground,
      resizeToAvoidBottomInset: resizeToAvoidBottomInset,
      body: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!navFechada) AlnSideNav(index: resolvedNavIndex ?? AlnBottomNav.zona),
          Expanded(
            child: Theme(
              data: Theme.of(context).copyWith(
                visualDensity: const VisualDensity(horizontal: -1.5, vertical: -1.5),
              ),
              child: Scaffold(
                backgroundColor: backgroundColor ?? kAlnBackground,
                appBar: TriforceAppBar(toolbar: appBar),
                body: corpo,
                drawer: drawer,
                bottomSheet: bottomSheet,
                floatingActionButton: floatingActionButton,
                floatingActionButtonLocation: floatingActionButtonLocation,
                extendBody: extendBody,
                extendBodyBehindAppBar: extendBodyBehindAppBar,
                resizeToAvoidBottomInset: resizeToAvoidBottomInset,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class AlnCentro extends StatelessWidget {
  final Widget child;
  final double maxWidth;
  const AlnCentro({super.key, required this.child, this.maxWidth = 1040});

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 6),
        child: SizedBox(width: double.infinity, child: child),
      ),
    ),
  );
}

/// Escolhe uma imagem, envia e entrega o storageId a [salvar] (que grava no registro e recarrega a tela).
Future<void> alnEscolherCapa(
  BuildContext context,
  WidgetRef ref,
  Future<void> Function(String storageId) salvar,
) async {
  final picked = await FilePicker.pickFile(type: FileType.image);
  if (picked == null) return;
  try {
    final bytes = await picked.readAsBytes();
    final storageId = await ref.read(alinhamentoRepositoryProvider).uploadImagem(bytes, picked.name);
    await salvar(storageId);
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Falha ao enviar a capa: $e')));
    }
  }
}

/// Topo de página: capa (ou gradiente), botões voltar/editar e ícone sobreposto.
class AlnCapaHeader extends StatelessWidget {
  final String? capaUrl;
  final String? icone;
  final IconData fallbackIcon;
  final Color cor;
  final String rotaVoltar;
  final VoidCallback onEdit;

  /// Quando informado, mostra o botão "Adicionar capa" / "Trocar capa" sobre a imagem.
  final VoidCallback? onTrocarCapa;

  const AlnCapaHeader({
    super.key,
    required this.capaUrl,
    required this.icone,
    required this.fallbackIcon,
    required this.cor,
    required this.rotaVoltar,
    required this.onEdit,
    this.onTrocarCapa,
  });

  @override
  Widget build(BuildContext context) {
    final gradiente = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [cor.withValues(alpha: 0.55), kAlnBackground],
        ),
      ),
    );
    return SizedBox(
      height: 250,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            bottom: 40,
            child: capaUrl != null
                ? Image.network(capaUrl!, fit: BoxFit.cover, errorBuilder: (_, _, _) => gradiente)
                : gradiente,
          ),
          Positioned(
            top: MediaQuery.of(context).padding.top + 8,
            left: 8,
            right: 8,
            child: Row(
              children: [
                _botao(Icons.arrow_back_ios_new_rounded, 'Voltar', () {
                  if (context.canPop()) {
                    context.pop();
                  } else {
                    context.go(rotaVoltar);
                  }
                }),
                const Spacer(),
                _botao(Icons.edit_rounded, 'Editar', onEdit),
              ],
            ),
          ),
          if (onTrocarCapa != null)
            Positioned(
              right: 12,
              bottom: 52,
              child: TextButton.icon(
                style: TextButton.styleFrom(
                  backgroundColor: Colors.black45,
                  foregroundColor: Colors.white,
                  visualDensity: VisualDensity.compact,
                ),
                icon: const Icon(Icons.image_outlined, size: 16),
                label: Text(capaUrl == null ? 'Adicionar capa' : 'Trocar capa', style: alnText(12)),
                onPressed: onTrocarCapa,
              ),
            ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: AlnCentro(
              child: Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  width: 80,
                  height: 80,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: kAlnSurfaceAlt,
                    shape: BoxShape.circle,
                    border: Border.all(color: kAlnBackground, width: 4),
                  ),
                  child: icone != null
                      ? Text(icone!, style: const TextStyle(fontSize: 40))
                      : Icon(fallbackIcon, color: cor, size: 34),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _botao(IconData icon, String tooltip, VoidCallback onTap) => IconButton(
    tooltip: tooltip,
    style: IconButton.styleFrom(backgroundColor: Colors.black45),
    icon: Icon(icon, color: Colors.white, size: 18),
    onPressed: onTap,
  );
}

/// Título colorido de seção no estilo "➢ Título 🧭" do Notion.
class AlnSecaoTitulo extends StatelessWidget {
  final String titulo;
  final String emoji;
  final Color cor;
  final double fontSize;
  const AlnSecaoTitulo({super.key, required this.titulo, required this.emoji, required this.cor, this.fontSize = 22});

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
    decoration: BoxDecoration(color: cor.withValues(alpha: 0.22), borderRadius: BorderRadius.circular(6)),
    child: Text(
      '➢ $titulo $emoji',
      style: alnText(fontSize, weight: FontWeight.w700, color: cor),
    ),
  );
}

/// Bloco de citação (o "> texto" do Notion) usado como instrução da seção.
class AlnCitacao extends StatelessWidget {
  final String texto;
  const AlnCitacao(this.texto, {super.key});

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(top: 10, bottom: 8),
    padding: const EdgeInsets.fromLTRB(12, 2, 4, 2),
    decoration: const BoxDecoration(
      border: Border(left: BorderSide(color: kAlnTextSec, width: 2.5)),
    ),
    child: Text(texto, style: alnText(13, color: kAlnTextSec).copyWith(height: 1.45)),
  );
}

/// Campo "+ Novo item" que adiciona ao apertar Enter.
class AlnAddField extends StatefulWidget {
  final String hint;
  final Future<void> Function(String texto) onAdd;
  const AlnAddField({super.key, required this.hint, required this.onAdd});

  @override
  State<AlnAddField> createState() => _AlnAddFieldState();
}

class _AlnAddFieldState extends State<AlnAddField> {
  final _ctrl = TextEditingController();
  final _focus = FocusNode();
  bool _ocupado = false;

  @override
  void dispose() {
    _ctrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final texto = _ctrl.text.trim();
    if (texto.isEmpty || _ocupado) return;
    setState(() => _ocupado = true);
    try {
      await widget.onAdd(texto);
      _ctrl.clear();
    } finally {
      if (mounted) setState(() => _ocupado = false);
      _focus.requestFocus();
    }
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: _ctrl,
    focusNode: _focus,
    enabled: !_ocupado,
    onSubmitted: (_) => _submit(),
    textInputAction: TextInputAction.done,
    style: alnText(14),
    decoration: InputDecoration(
      isDense: true,
      border: InputBorder.none,
      prefixIcon: const Icon(Icons.add_rounded, color: kAlnTextSec, size: 18),
      prefixIconConstraints: const BoxConstraints(minWidth: 30),
      hintText: widget.hint,
      hintStyle: alnText(14, color: const Color(0xFF6B7280)),
      suffixIcon: _ocupado
          ? const Padding(
              padding: EdgeInsets.all(10),
              child: SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
            )
          : null,
    ),
  );
}

/// Linha clicável com marcador à esquerda (bullet, emoji, checkbox...).
class AlnLinha extends StatelessWidget {
  final Widget lead;
  final String texto;
  final String? subtitulo;
  final Widget? trailing;
  final bool riscado;
  final VoidCallback? onTap;

  const AlnLinha({
    super.key,
    required this.lead,
    required this.texto,
    this.subtitulo,
    this.trailing,
    this.riscado = false,
    this.onTap,
  });

  static const bullet = Padding(
    padding: EdgeInsets.only(top: 9, left: 6, right: 4),
    child: CircleAvatar(radius: 2.5, backgroundColor: Colors.white),
  );

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(6),
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          lead,
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  texto,
                  style: alnText(
                    14.5,
                    color: riscado ? kAlnTextSec : Colors.white,
                  ).copyWith(height: 1.45, decoration: riscado ? TextDecoration.lineThrough : null),
                ),
                if (subtitulo != null) Text(subtitulo!, style: alnText(11.5, color: kAlnTextSec)),
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    ),
  );
}

/// Grade de imagens + bloco "Adicionar uma imagem" (Galeria / Momentos).
class AlnGaleria extends StatelessWidget {
  final List<({String id, String? url})> imagens;
  final bool ocupado;
  final VoidCallback onAdd;
  final void Function(String id) onRemove;
  final String addLabel;

  const AlnGaleria({
    super.key,
    required this.imagens,
    required this.ocupado,
    required this.onAdd,
    required this.onRemove,
    this.addLabel = 'Adicionar uma imagem',
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final cols = c.maxWidth >= 900 ? 4 : 2;
        const gap = 14.0;
        final w = (c.maxWidth - gap * (cols - 1)) / cols;
        const quebrada = Icon(Icons.broken_image_outlined, color: kAlnTextSec);
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final img in imagens)
              SizedBox(
                width: w,
                child: AspectRatio(
                  aspectRatio: 4 / 3,
                  child: Material(
                    color: kAlnSurface,
                    clipBehavior: Clip.antiAlias,
                    borderRadius: BorderRadius.circular(10),
                    child: InkWell(
                      onTap: img.url == null ? null : () => _ver(context, img.id, img.url!),
                      child: img.url == null
                          ? quebrada
                          : Image.network(img.url!, fit: BoxFit.cover, errorBuilder: (_, _, _) => quebrada),
                    ),
                  ),
                ),
              ),
            SizedBox(
              width: w,
              child: Material(
                color: kAlnSurface,
                borderRadius: BorderRadius.circular(10),
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: ocupado ? null : onAdd,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    child: Row(
                      children: [
                        ocupado
                            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                            : const Icon(Icons.image_outlined, color: kAlnTextSec, size: 20),
                        const SizedBox(width: 12),
                        Flexible(
                          child: Text(addLabel, style: alnText(13.5, color: kAlnTextSec)),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _ver(BuildContext context, String id, String url) async {
    final remover = await showDialog<bool>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: kAlnSurfaceAlt,
        insetPadding: const EdgeInsets.all(16),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: InteractiveViewer(child: Image.network(url, fit: BoxFit.contain)),
            ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx, true),
                    child: const Text('Remover', style: TextStyle(color: Color(0xFFF87171))),
                  ),
                  TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Fechar')),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    if (remover == true) onRemove(id);
  }
}

/// Diálogo simples de edição de texto com opção de excluir.
/// Retorna o novo texto, '' para excluir, ou null se cancelar.
Future<String?> alnEditarTexto(BuildContext context, {required String titulo, required String texto}) {
  final ctrl = TextEditingController(text: texto);
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: kAlnSurfaceAlt,
      title: Text(titulo, style: alnText(17, weight: FontWeight.w800)),
      content: TextField(
        controller: ctrl,
        autofocus: true,
        minLines: 1,
        maxLines: 5,
        style: alnText(14),
        decoration: alnInputDecoration(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, ''),
          child: const Text('Excluir', style: TextStyle(color: Color(0xFFF87171))),
        ),
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: kAlnPrimary),
          onPressed: () {
            if (ctrl.text.trim().isNotEmpty) Navigator.pop(ctx, ctrl.text.trim());
          },
          child: const Text('Salvar'),
        ),
      ],
    ),
  );
}

InputDecoration alnInputDecoration({String? hint, String? label}) => InputDecoration(
  hintText: hint,
  labelText: label,
  labelStyle: alnText(12.5, color: kAlnTextSec),
  hintStyle: alnText(12.5, color: const Color(0xFF6B7280)),
  filled: true,
  fillColor: kAlnSurface,
  isDense: true,
  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
  enabledBorder: OutlineInputBorder(
    borderRadius: BorderRadius.circular(10),
    borderSide: const BorderSide(color: kAlnBorder),
  ),
  focusedBorder: OutlineInputBorder(
    borderRadius: BorderRadius.circular(10),
    borderSide: const BorderSide(color: kAlnPrimary),
  ),
);

/// Seção "Links rápidos" (substitui os ícones do cabeçalho): chips que abrem telas relacionadas.
class AlnLinksRapidos extends StatelessWidget {
  final List<(String emoji, String rotulo, String rota)> links;
  final String titulo;
  const AlnLinksRapidos({super.key, required this.links, this.titulo = 'Links rápidos'});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        '🔗 $titulo',
        style: alnText(13, weight: FontWeight.w800, color: kAlnTextSec),
      ),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final (emoji, rotulo, rota) in links)
            ActionChip(avatar: Text(emoji), label: Text(rotulo), onPressed: () => context.push(rota)),
        ],
      ),
    ],
  );
}

/// Foto de perfil do usuário (ou a inicial do e-mail, quando não há foto).
class AlnAvatarUsuario extends StatelessWidget {
  final String? url;
  final String email;
  final double size;
  const AlnAvatarUsuario({super.key, this.url, required this.email, this.size = 32});

  @override
  Widget build(BuildContext context) {
    final inicial = email.isEmpty ? '🙂' : email[0].toUpperCase();
    return CircleAvatar(
      radius: size / 2,
      backgroundColor: kAlnPrimary,
      backgroundImage: url == null ? null : NetworkImage(url!),
      onBackgroundImageError: url == null ? null : (_, _) {},
      child: url == null ? Text(inicial, style: alnText(size * 0.42, weight: FontWeight.w800)) : null,
    );
  }
}

/// ℹ️ Explicação sob demanda: os textos longos saem da tela e ficam atrás deste ícone.
class AlnInfo extends StatelessWidget {
  final String texto;
  final String? titulo;
  final double size;
  const AlnInfo({super.key, required this.texto, this.titulo, this.size = 16});

  static Future<void> mostrar(BuildContext context, String texto, {String? titulo}) => showDialog<void>(
    context: context,
    builder: (c) => AlertDialog(
      backgroundColor: kAlnSurface,
      title: titulo == null ? null : Text(titulo, style: alnText(16, weight: FontWeight.w800)),
      content: SingleChildScrollView(
        child: Text(texto, style: alnText(14, color: kAlnTextSec)),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Entendi'))],
    ),
  );

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: 'O que é isto?',
    visualDensity: VisualDensity.compact,
    padding: EdgeInsets.zero,
    constraints: BoxConstraints.tightFor(width: size + 16, height: size + 16),
    icon: Icon(Icons.info_outline_rounded, size: size, color: kAlnTextSec),
    onPressed: () => mostrar(context, texto, titulo: titulo),
  );
}

/// Seção recolhida por padrão: só o título e um resumo curto até o usuário abrir.
class AlnRecolhivel extends StatelessWidget {
  final String emoji;
  final String titulo;
  final String? resumo;
  final String? info;
  final bool aberto;
  final List<Widget> children;
  const AlnRecolhivel({
    super.key,
    required this.emoji,
    required this.titulo,
    required this.children,
    this.resumo,
    this.info,
    this.aberto = false,
  });

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 8),
    decoration: BoxDecoration(
      color: kAlnSurface,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: kAlnBorder),
    ),
    clipBehavior: Clip.antiAlias,
    child: Material(
      color: Colors.transparent,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
        dense: true,
        visualDensity: const VisualDensity(horizontal: -1, vertical: -1.5),
        initiallyExpanded: aberto,
        maintainState: true,
        iconColor: Colors.white,
        collapsedIconColor: kAlnTextSec,
        tilePadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
        childrenPadding: const EdgeInsets.only(bottom: 8),
        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
        title: Row(
          children: [
            Text('$emoji ', style: alnText(14.5)),
            Flexible(
              child: Text(
                titulo,
                style: alnText(14, weight: FontWeight.w800),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (info != null) AlnInfo(texto: info!, titulo: titulo),
          ],
        ),
        subtitle: resumo == null ? null : Text(resumo!, style: alnText(11.5, color: kAlnTextSec)),
        children: children,
      ),
    ),
    ),
  );
}

/// Até 3 indicadores lado a lado — o resto fica nas seções recolhidas.
class AlnIndicadores extends StatelessWidget {
  final List<({String emoji, String rotulo, String valor, Color? cor})> itens;
  const AlnIndicadores({super.key, required this.itens});

  @override
  Widget build(BuildContext context) {
    final vis = itens.take(3).toList();
    return Row(
      children: [
        for (var i = 0; i < vis.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
              decoration: BoxDecoration(
                color: kAlnSurface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: kAlnBorder),
              ),
              child: Column(
                children: [
                  Text(
                    vis[i].valor,
                    style: alnText(17.5, weight: FontWeight.w900, color: vis[i].cor ?? Colors.white),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${vis[i].emoji} ${vis[i].rotulo}',
                    style: alnText(11, color: kAlnTextSec),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// 🔔 Lembretes pendentes (fechar o dia, revisão semanal, fim de ciclo, sequência em risco).
class AlnLembretesCard extends ConsumerWidget {
  const AlnLembretesCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final itens = ref.watch(lembretesProvider).asData?.value ?? const [];
    if (itens.isEmpty) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(12, 10, 4, 6),
      decoration: BoxDecoration(
        color: kAlnGold.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: kAlnGold.withValues(alpha: 0.35)),
      ),
      child: Material(
        color: Colors.transparent,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '🔔 Lembretes',
              style: alnText(13, weight: FontWeight.w800, color: kAlnGold),
            ),
            for (final l in itens)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Text('${l['emoji'] ?? '🔔'}', style: alnText(18)),
                title: Text('${l['titulo'] ?? ''}', style: alnText(13.5, weight: FontWeight.w700)),
                subtitle: Text('${l['texto'] ?? ''}', style: alnText(12, color: kAlnTextSec)),
                trailing: const Icon(Icons.chevron_right_rounded, color: kAlnTextSec),
                onTap: l['rota'] == null
                    ? null
                    : () async {
                        await context.push(l['rota'] as String);
                        ref.invalidate(lembretesProvider);
                      },
              ),
          ],
        ),
      ),
    );
  }
}


/// Grupo da barra lateral. Expandida: coluna normal (item + subitens).
/// Recolhida: só o item (ícone); os subitens aparecem num flyout ao passar o mouse.
class _RailGroup extends StatelessWidget {
  final bool recolhida;
  final List<Widget> children;
  const _RailGroup({required this.recolhida, required this.children});

  @override
  Widget build(BuildContext context) {
    if (!recolhida || children.length < 2) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
    }
    final header = children.first;
    return AlnRailFlyout(
      title: header is _AlnSideNavItem ? header.destino.label : null,
      trigger: header,
      menu: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children.sublist(1),
      ),
    );
  }
}

class _AlnRailFlyoutScope extends InheritedWidget {
  const _AlnRailFlyoutScope({required super.child});
  static bool active(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_AlnRailFlyoutScope>() != null;
  @override
  bool updateShouldNotify(covariant InheritedWidget oldWidget) => false;
}

/// Mostra [menu] num painel flutuante ao lado do [trigger] enquanto o mouse estiver
/// sobre um dos dois. A rolagem do painel funciona, mas a barra de rolagem fica oculta.
class AlnRailFlyout extends StatefulWidget {
  final Widget trigger;
  final Widget menu;
  final String? title;
  const AlnRailFlyout({super.key, required this.trigger, required this.menu, this.title});

  @override
  State<AlnRailFlyout> createState() => _AlnRailFlyoutState();
}

class _AlnRailFlyoutState extends State<AlnRailFlyout> {
  final OverlayPortalController _portal = OverlayPortalController();
  final GlobalKey _triggerKey = GlobalKey();
  Timer? _closeTimer;
  String? _path;

  void _open() {
    _closeTimer?.cancel();
    if (!_portal.isShowing) _portal.show();
  }

  void _scheduleClose() {
    _closeTimer?.cancel();
    _closeTimer = Timer(const Duration(milliseconds: 180), () {
      if (mounted && _portal.isShowing) _portal.hide();
    });
  }

  @override
  void dispose() {
    _closeTimer?.cancel();
    super.dispose();
  }

  Widget _buildOverlay(BuildContext ctx) {
    final box = _triggerKey.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return const SizedBox.shrink();
    final origin = box.localToGlobal(Offset.zero);
    final screen = MediaQuery.sizeOf(ctx);
    final left = origin.dx + box.size.width + 2;
    final nearBottom = origin.dy > screen.height * 0.5;

    final panel = ConstrainedBox(
      constraints: BoxConstraints(
        minWidth: 200,
        maxWidth: 240,
        maxHeight: nearBottom ? origin.dy + box.size.height - 8 : screen.height - origin.dy - 8,
      ),
      child: Material(
        color: kAlnSurface,
        elevation: 8,
        shadowColor: Colors.black,
        borderRadius: BorderRadius.circular(10),
        clipBehavior: Clip.antiAlias,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: kAlnBorder),
          ),
          child: ScrollConfiguration(
            behavior: ScrollConfiguration.of(ctx).copyWith(scrollbars: false),
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (widget.title != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 4, 14, 6),
                      child: Text(
                        widget.title!.toUpperCase(),
                        style: alnText(9.5, weight: FontWeight.w800, spacing: 1.0, color: kAlnTextSec),
                      ),
                    ),
                  widget.menu,
                ],
              ),
            ),
          ),
        ),
      ),
    );

    return Positioned(
      left: left,
      top: nearBottom ? null : origin.dy,
      bottom: nearBottom ? screen.height - (origin.dy + box.size.height) : null,
      child: MouseRegion(
        onEnter: (_) => _open(),
        onExit: (_) => _scheduleClose(),
        child: panel,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final path = alnCurrentUri(context).path;
    if (_path != null && _path != path && _portal.isShowing) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _portal.isShowing) _portal.hide();
      });
    }
    _path = path;

    return OverlayPortal(
      controller: _portal,
      overlayChildBuilder: _buildOverlay,
      child: MouseRegion(
        key: _triggerKey,
        onEnter: (_) => _open(),
        onExit: (_) => _scheduleClose(),
        child: _AlnRailFlyoutScope(child: widget.trigger),
      ),
    );
  }
}

/// Navegador de mês ('YYYY-MM') — setas + rótulo, no padrão do seletor de ano de Meses.
class AlnSeletorMes extends StatelessWidget {
  final String mes;
  final ValueChanged<String> onChanged;
  const AlnSeletorMes({super.key, required this.mes, required this.onChanged});

  static const _nomes = [
    'janeiro', 'fevereiro', 'março', 'abril', 'maio', 'junho',
    'julho', 'agosto', 'setembro', 'outubro', 'novembro', 'dezembro',
  ];

  static String atual() {
    final n = DateTime.now();
    return '${n.year}-${n.month.toString().padLeft(2, '0')}';
  }

  String _mover(int delta) {
    final p = mes.split('-').map(int.parse).toList();
    final d = DateTime(p[0], p[1] + delta);
    return '${d.year}-${d.month.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final p = mes.split('-').map(int.parse).toList();
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton(
          tooltip: 'Mês anterior',
          onPressed: () => onChanged(_mover(-1)),
          icon: const Icon(Icons.chevron_left_rounded, color: Colors.white),
        ),
        InkWell(
          onTap: mes == atual() ? null : () => onChanged(atual()),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Text('${_nomes[p[1] - 1]} ${p[0]}', style: alnText(15, weight: FontWeight.w800)),
          ),
        ),
        IconButton(
          tooltip: 'Próximo mês',
          onPressed: () => onChanged(_mover(1)),
          icon: const Icon(Icons.chevron_right_rounded, color: Colors.white),
        ),
      ],
    );
  }
}
