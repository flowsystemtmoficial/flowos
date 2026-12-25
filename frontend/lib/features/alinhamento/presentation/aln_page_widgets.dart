import 'package:flow_os/core/widgets/brand_logo_image.dart';
import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/config/app_config.dart';
import '../../../core/config/imob_infra_mode.dart';
import '../../../core/config/dynamic_config_service.dart'
    show appEcosystemLogoUrlProvider, appLogoUrlProvider, ecosystemLogosProvider, ecosystemNamesProvider;
import '../data/atendimento_unread.dart';
import '../data/infra_products.dart';
import '../data/error_logs_unread.dart';
import '../data/alinhamento_repository.dart'
    show
        alinhamentoRepositoryProvider,
        checkinMatinalFeitoProvider,
        comeceConcluidoProvider,
        lembretesProvider,
        zonaAlinhamentoProvider;
import 'alinhamento_theme.dart';
import 'infra_copilot.dart' show InfraCopilot, infraDaRota;
import 'infra_workspace_config.dart';
import 'nav_node.dart';
import 'assistente_bot.dart' show AssistenteFab;
import 'piramide_screen.dart' show corScore;
import 'triforce_header.dart';
import 'triforce_cerebro_nav.dart';
import 'triforce_search_dialog.dart';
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
/// Saúde (0–100) de um módulo da zona de alinhamento, pela rota.
typedef _SaudePara = int? Function(String rota, {String? rotaAlt});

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
  /// Grupos abertos dos nós renderizados a partir da árvore [triforceNavSecoes] (Operação, Empresa).
  final Set<String> _navAbertos = {};
  /// Grupos abertos das infras geradas por config: `<key>` (a infra) e `<key>:infra` (as camadas).

  // ── Seções renderizadas pela árvore (nav_node.dart) ─────────────────────────

  /// Árvore do menu com os produtos dos mapas mentais. O `build` assina as mudanças.
  List<NavSecao> _secoes() => triforceNavSecoes(
        produtos: ref.read(infraProductsProvider).valueOrNull ?? const {},
        nomesMarca: ref.read(ecosystemNamesProvider).asData?.value ?? const {},
      );

  /// Nós de topo renderizados pela árvore: seções Operação e Empresa.
  Iterable<NavNode> _navMigrados() sync* {
    for (final secao in _secoes()) {
      if (secao.titulo == 'EMPRESA') yield* secao.nos;
      if (secao.titulo == 'OPERAÇÃO') yield* secao.nos;
      if (secao.titulo == 'PILARES') yield* secao.nos.where((n) => n.isGrupo);
      if (secao.titulo == 'NEGÓCIO') yield* secao.nos.where((n) => n.isGrupo);
    }
  }

  /// Abre (accordion) o grupo da rota atual. Só adiciona: o toque do usuário continua valendo.
  void _abrirGruposDaArvore(Uri uri) {
    final precisa = <String>{};
    for (final no in _navMigrados()) {
      no.expandirPara(uri, precisa);
    }
    if (precisa.isEmpty || _navAbertos.containsAll(precisa)) return;
    setState(() {
      _fecharOutrosGrupos('');
      _navAbertos.addAll(precisa);
    });
    _salvarNavAbertos();
  }

  static const _kNavAbertosPref = 'aln_nav_grupos_abertos';

  /// Restaura os grupos que ficaram abertos na última sessão (o da rota atual abre por cima).
  Future<void> _carregarNavAbertos() async {
    try {
      final p = await SharedPreferences.getInstance();
      final salvos = p.getStringList(_kNavAbertosPref);
      if (mounted && salvos != null && salvos.isNotEmpty) {
        setState(() => _navAbertos.addAll(salvos));
      }
    } catch (_) {}
  }

  void _salvarNavAbertos() {
    SharedPreferences.getInstance()
        .then((p) => p.setStringList(_kNavAbertosPref, _navAbertos.toList()))
        .catchError((_) => false);
  }

  void _navRecolherTudo() {
    setState(_navAbertos.clear);
    _salvarNavAbertos();
  }

  void _navAlternar(NavNode no, {bool topo = false}) {
    setState(() {
      if (_navAbertos.contains(no.id)) {
        _navAbertos.remove(no.id);
      } else {
        if (topo) _fecharOutrosGrupos(no.id);
        _navAbertos.add(no.id);
      }
    });
    _salvarNavAbertos();
  }

  void _navIr(NavNode no) {
    if (no.acao != null) {
      no.acao!();
    } else if (no.rota != null) {
      context.go(no.rota!);
    }
  }

  /// Nome do nó: infras de IA mostram o nome salvo em Marca (Brand Studio).
  String _navLabel(NavNode no) {
    final eco = no.ecosystem;
    if (eco != null && InfraWorkspaceConfig.all.any((c) => c.brandEcosystem == eco)) {
      final nome = ref.watch(ecosystemNamesProvider).asData?.value[eco];
      if (nome != null && nome.isNotEmpty) {
        final sufixo = no.sufixo;
        return sufixo == null ? nome : '$nome $sufixo';
      }
    }
    return no.label;
  }

  Widget? _navLogo(NavNode no) {
    final eco = no.ecosystem;
    // Itens "<infra> App/PDV" têm sufixo: só os grupos mostram o logo.
    if (eco == null || no.sufixo != null) return null;
    final fallback = no.fallbackAsset != null
        ? ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: Image.asset(no.fallbackAsset!, width: 14, height: 14, fit: BoxFit.contain),
          )
        : Icon(no.icon, size: 12, color: no.cor ?? kAlnTextSec);
    final url = ref.watch(ecosystemLogosProvider).asData?.value[eco];
    if (url == null || url.isEmpty) return no.fallbackAsset != null || no.cor != null ? fallback : null;
    return ClipRRect(
      borderRadius: BorderRadius.circular(3),
      child: BrandLogoImage(url, width: 14, height: 14, fit: BoxFit.contain, errorWidget: fallback),
    );
  }

  /// Bolinha de não lido: atendimento e logs de erros.
  bool _navNaoLido(NavNode no) => switch (no.id) {
        'op-atendimento' => ref.watch(atendimentoUnreadProvider) > 0,
        'plat-logs' || 'plat-triforce-logs-erros' => ref.watch(errorLogsUnreadProvider) > 0,
        _ => false,
      };

  Widget _navChevron(bool aberto, {double size = 14, Color? cor}) => Icon(
        aberto ? Icons.keyboard_arrow_down_rounded : Icons.keyboard_arrow_right_rounded,
        size: size,
        color: cor ?? kAlnTextSec,
      );

  /// Modo só-infra: as telas de dentro do ImobGrowth viram o primeiro nível do menu.
  Widget _navSoInfra(bool recolhida) {
    return Builder(
      builder: (context) {
        final uri = alnCurrentUri(context);
        final infra = [for (final secao in _secoes()) ...secao.nos]
            .firstWhere((n) => n.id == 'op-infra')
            .filhos
            .firstWhere((n) => n.id == InfraWorkspaceConfig.imobgrowth.key);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [for (final no in infra.filhos) _navTopo(no, recolhida, uri)],
        );
      },
    );
  }

  /// Itens de topo de uma seção da árvore (por título), opcionalmente só alguns ids.
  Widget _navSecao(String titulo, bool recolhida, {Set<String>? ids}) {
    return Builder(
      builder: (context) {
        final uri = alnCurrentUri(context);
        final nos = [
          for (final secao in _secoes())
            if (secao.titulo == titulo)
              for (final no in secao.nos)
                if (ids == null || ids.contains(no.id)) no,
        ];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [for (final no in nos) _navTopo(no, recolhida, uri)],
        );
      },
    );
  }

  /// Grupo de Pilares: cabeçalho do destino ([d], ícone/asset do app) + filhos da árvore.
  Widget _navGrupoDestino(
    AlnDestino d,
    String id,
    bool recolhida,
    _SaudePara saude, {
    bool acordeao = true,
    String? irSempre,
    bool irSoSeGrupoInativo = false,
  }) {
    return Builder(
      builder: (context) {
        final uri = alnCurrentUri(context);
        final no = [for (final sec in _secoes()) ...sec.nos].firstWhere((n) => n.id == id);
        final cor = no.cor ?? kAlnTextSec;
        final ativo = no.ativo(uri);
        final aberto = _navAbertos.contains(id);
        final visaoGeral = no.filhos.first.ativo(uri);
        return _RailGroup(
          recolhida: recolhida,
          children: [
            _AlnSideNavItem(
              destino: d,
              isSelected: ativo,
              recolhida: recolhida,
              badge: recolhida ? null : no.badge,
              saude: id == 'bem-estar' ? saude('/alinhamento/bem-estar') : null,
              trailing: recolhida
                  ? null
                  : GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _navAlternar(no, topo: acordeao),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
                        child: _navChevron(aberto, size: 16, cor: ativo ? cor : kAlnTextSec),
                      ),
                    ),
              onTap: () {
                _navAlternar(no, topo: acordeao);
                if (irSempre != null) {
                  AlnBottomNav.ir(context, irSempre);
                } else if (irSoSeGrupoInativo ? !ativo : !visaoGeral) {
                  AlnBottomNav.ir(context, d.rota);
                }
              },
            ),
            if (aberto || recolhida)
              Padding(
                padding: const EdgeInsets.only(left: 18.0, top: 2.0, bottom: 4.0),
                child: Container(
                  decoration: BoxDecoration(
                    border: Border(left: BorderSide(color: cor.withValues(alpha: 0.35), width: 1.5)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [for (final f in no.filhos) _navSub(f, uri, saude: saude)],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  /// Id do grupo da árvore para um destino de Pilares que tem subitens.
  String? _navPilarId(int navIndex) {
    if (navIndex == AlnBottomNav.zona) return 'alinhamento';
    if (navIndex == AlnBottomNav.acao) return 'acao';
    if (navIndex == AlnBottomNav.financeiro) return 'financeiro';
    if (navIndex == AlnBottomNav.revisao) return 'revisao';
    if (navIndex == AlnBottomNav.bemEstar) return 'bem-estar';
    return null;
  }

  Widget _navTopo(NavNode no, bool recolhida, Uri uri) {
    final cor = no.cor ?? const Color(0xFF00E5FF);
    final ativo = no.ativo(uri);
    final AlnDestino destino = (
      icon: no.icon,
      selectedIcon: no.icon,
      label: _navLabel(no),
      rota: no.rota ?? '',
      navIndex: -1,
      asset: null,
    );
    if (!no.isGrupo) {
      return _AlnSideNavItem(
        destino: destino,
        isSelected: ativo,
        recolhida: recolhida,
        badge: recolhida ? null : no.badge,
        onTap: () => _navIr(no),
      );
    }
    final aberto = _navAbertos.contains(no.id);
    return _RailGroup(
      recolhida: recolhida,
      children: [
        _AlnSideNavItem(
          destino: destino,
          isSelected: ativo,
          recolhida: recolhida,
          badge: recolhida ? null : no.badge,
          trailing: recolhida
              ? null
              : GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _navAlternar(no, topo: true),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (no.id == 'op-plataformas' && !aberto && ref.watch(errorLogsUnreadProvider) > 0) ...[
                        const UnreadDot(),
                        const SizedBox(width: 4),
                      ],
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
                        child: _navChevron(aberto, size: 16, cor: ativo ? cor : kAlnTextSec),
                      ),
                    ],
                  ),
                ),
          onTap: () => _navAlternar(no, topo: true),
        ),
        if (aberto || recolhida)
          Padding(
            padding: const EdgeInsets.only(left: 18.0, top: 2.0, bottom: 4.0),
            child: Container(
              decoration: BoxDecoration(
                border: Border(left: BorderSide(color: cor.withValues(alpha: 0.35), width: 1.5)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [for (final f in no.filhos) _navSub(f, uri)],
              ),
            ),
          ),
      ],
    );
  }

  Widget _navSub(NavNode no, Uri uri, {_SaudePara? saude}) {
    final ativo = no.ativo(uri);
    if (!no.isGrupo) {
      return _AlnSubNavItem(
        label: _navLabel(no),
        icon: no.icon,
        leading: _navLogo(no),
        asset: no.ecosystem == null ? no.fallbackAsset : null,
        trailing: _navNaoLido(no) ? const UnreadDot() : null,
        saude: no.saudeRota == null ? null : saude?.call(no.saudeRota!, rotaAlt: no.saudeAlt),
        isSelected: ativo,
        onTap: () => _navIr(no),
      );
    }
    final aberto = _navAbertos.contains(no.id);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _AlnSubNavItem(
          label: _navLabel(no),
          icon: no.icon,
          leading: _navLogo(no),
          trailing: _navChevron(aberto),
          isSelected: ativo && !aberto,
          onTap: () => _navAlternar(no),
        ),
        if (aberto)
          Padding(
            padding: const EdgeInsets.only(left: 12.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [for (final f in no.filhos) _navSub(f, uri, saude: saude)],
            ),
          ),
      ],
    );
  }

  String _navMode = 'tudo'; // 'tudo' | 'vida' | 'cerebro' | 'negocio'

  Future<void> _setNavMode(String m) async {
    setState(() => _navMode = m);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('aln_nav_mode', m);
  }

  void _fecharOutrosGrupos(String manter) {
    _navAbertos.removeWhere((k) => k != manter);
  }

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onGlobalSearchKey);
    _carregarNavAbertos();
    SharedPreferences.getInstance().then((p) {
      final m = p.getString('aln_nav_mode');
      if (mounted && m != null && const {'tudo', 'vida', 'cerebro', 'negocio'}.contains(m)) {
        setState(() => _navMode = m);
      }
    });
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
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _fecharDrawerSeRotaMudou();
    try {
      final currentUri = alnCurrentUri(context);
      _abrirGruposDaArvore(currentUri);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(infraProductsProvider);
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
    final customLogoUrl =
        ref.watch(appEcosystemLogoUrlProvider) ?? ref.watch(appLogoUrlProvider);
    final soInfra = appConfig != null && isImobInfraOnly(appConfig);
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
              child: Row(
                children: [
                  if (soInfra) const Spacer() else Expanded(child: MouseRegion(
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
              )),
                  if (!recolhida && _navAbertos.isNotEmpty)
                    IconButton(
                      tooltip: 'Recolher todos os grupos',
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                      icon: const Icon(Icons.unfold_less_rounded, size: 16, color: kAlnTextSec),
                      onPressed: _navRecolherTudo,
                    ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            if (!recolhida && !soInfra)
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
                  if (soInfra) _navSoInfra(recolhida),
                  if (!soInfra && (_navMode == 'tudo' || _navMode == 'vida')) ...[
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
                      else if (_navPilarId(d.navIndex) case final pid?)
                        _navGrupoDestino(d, pid, recolhida, saudePara)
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
                  if (!soInfra && _navMode == 'cerebro') ...[
                    _buildSectionHeader('SEGUNDO CÉREBRO', recolhida),
                    TriforceCerebroNav(recolhida: recolhida, selecionado: true),
                  ],
                  if (!soInfra && (_navMode == 'tudo' || _navMode == 'negocio')) ...[
                  const SizedBox(height: 6),
                  _buildSectionHeader('OPERAÇÃO', recolhida),
                  _navSecao('OPERAÇÃO', recolhida),
                  const SizedBox(height: 6),
                  _buildSectionHeader('EMPRESA', recolhida),
                  _navSecao('EMPRESA', recolhida),
                  if (negocioDestinos.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    _buildSectionHeader('NEGÓCIO', recolhida),
                    for (final d in negocioDestinos)
                      if (d.navIndex == AlnBottomNav.business)
                        _navGrupoDestino(d, 'infra-ia', recolhida, saudePara, irSoSeGrupoInativo: true)
                      else if (d.navIndex == AlnBottomNav.bizFinanceiro)
                        _navGrupoDestino(d, 'biz-financeiro', recolhida, saudePara,
                            acordeao: false, irSempre: '/alinhamento/business?aba=13&sub=0')
                      else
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

  /// Mostra o 🤖 Tri flutuante no canto (criar ID, meta anual, hábito e tarefa vital). Nas telas de
  /// Infraestrutura de IA o copilot da infra entra no lugar dele, independente desta opção.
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
    if (isImobInfraOnlyOf(context)) return _construir(context, ref);
    return CheckinGate(child: _construir(context, ref));
  }

  Widget _construir(BuildContext context, WidgetRef ref) {
    final isDesktop = MediaQuery.sizeOf(context).width >= 800;
    final navFechada = ref.watch(alnNavFechadaProvider);

    // O assistente fica no canto inferior direito; sobe quando a tela tem um botão flutuante próprio.
    final soInfra = isImobInfraOnlyOf(context);
    final rota = alnCurrentUri(context).path;
    final infra = infraDaRota(rota);
    final bottomAssistente = floatingActionButton != null ? 84.0 : 16.0;
    Widget? assistente;
    // O copilot vale em todas as telas da infra, mesmo nas que dispensam o Tri.
    if (infra != null) {
      // Sem copilot na tela cheia da IA (já é o chat) nem em scaffold aninhado (o pai já mostra).
      final aninhado = context.findAncestorWidgetOfExactType<AlnScaffold>() != null;
      if (!aninhado && rota != '${infra.basePath}/jarvis') {
        assistente = Positioned.fill(child: InfraCopilot(config: infra, rota: rota, bottom: bottomAssistente));
      }
    } else if (mostrarAssistente && !soInfra) {
      assistente = Positioned(right: 16, bottom: bottomAssistente, child: const AssistenteFab());
    }
    final corpo = assistente == null
        ? body
        : Stack(children: [Positioned.fill(child: body), assistente]);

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
        bottomNavigationBar: soInfra && (bottomNavigationBar == null || bottomNavigationBar is AlnBottomNav)
            ? null
            : bottomNavigationBar ?? (resolvedNavIndex != null ? AlnBottomNav(index: resolvedNavIndex) : null),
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
