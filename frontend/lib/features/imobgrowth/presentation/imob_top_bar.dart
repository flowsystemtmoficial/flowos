import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:flow_os/core/auth/auth_service.dart';
import 'package:flow_os/core/config/app_config.dart';
import 'package:flow_os/core/screens/screen_access.dart';
import 'package:flow_os/features/imobgrowth/data/imob_runtime_config.dart';
import 'package:flow_os/features/imobgrowth/data/imobgrowth_repository.dart';
import 'package:flow_os/features/imobgrowth/presentation/erp/erp_widgets.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_notifications_screen.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_shell.dart';

/// Largura a partir da qual o app usa a barra superior no lugar da barra flutuante.
const kImobWideWidth = 900.0;

typedef _Entry = ({String label, IconData icon, String path});

/// Barra superior no computador: logo, áreas do app, suporte, notificações, atalhos e perfil.
class ImobTopBar extends ConsumerWidget {
  final Color accent;
  final String location;
  const ImobTopBar({super.key, required this.accent, required this.location});

  /// Telas abertas por cima (voltar retorna à anterior); as demais substituem.
  static const _pushed = {'/imobgrowth/imoveis/novo', '/imobgrowth/leads/novo'};

  void _go(BuildContext context, String path) => _pushed.contains(path) ? context.push(path) : context.go(path);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tenant = ref.watch(imobMyTenantProvider).valueOrNull;
    final whiteLabel = ref.watch(imobRuntimeConfigProvider) != null;
    final acting = ref.watch(imobActingTenantSlugProvider) != null;
    final notifications = imobNotificationCount(ref);
    final allowed = ref.watch(screenGateProvider);
    final compact = MediaQuery.sizeOf(context).width < 1150;
    final isManager = tenant?.isManager ?? false;
    // Pelo Triforce o tema é o do painel: a tela de Configurações não teria efeito.
    final hasSettings = ref.watch(appConfigProvider).flavor == Flavor.imobgrowth;
    final name = tenant?.appName?.isNotEmpty == true ? tenant!.appName! : (tenant?.name ?? 'ImobGrowth');
    final logo = tenant?.logoUrl;
    final hasLogo = logo != null && logo.isNotEmpty;

    const agenda = (label: 'Agenda', icon: Icons.event_outlined, path: '/imobgrowth/agenda');
    const whatsapp = (label: 'WhatsApp', icon: Icons.forum_outlined, path: '/imobgrowth/whatsapp');
    const blog = (label: 'Blog e medição', icon: Icons.article_outlined, path: '/imobgrowth/conteudo');
    const team = (label: 'Equipe', icon: Icons.groups_outlined, path: '/imobgrowth/equipe');
    const plan = (label: 'Meu plano', icon: Icons.workspace_premium_outlined, path: '/imobgrowth/plano');
    const profile = (label: 'Meu perfil', icon: Icons.person_outline_rounded, path: '/imobgrowth/perfil');

    const settings = (label: 'Configurações', icon: Icons.settings_outlined, path: '/imobgrowth/configuracoes');

    final avatar = CircleAvatar(
      radius: 18,
      backgroundColor: accent,
      backgroundImage: hasLogo ? CachedNetworkImageProvider(logo) : null,
      child: hasLogo
          ? null
          : Text(name.isEmpty ? '?' : name.characters.first.toUpperCase(),
              style: imobText(14, weight: FontWeight.w800, color: imobOn(accent))),
    );

    return Container(
      decoration: BoxDecoration(
        color: context.imob.surface,
        border: Border(bottom: BorderSide(color: context.imob.border)),
      ),
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: 64,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: NavigationToolbar(
              // Centraliza os menus em relação à tela, não ao vão entre logo e ícones.
              centerMiddle: true,
              leading: Center(
                widthFactor: 1,
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => context.go('/imobgrowth/inicio'),
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      avatar,
                      if (!compact) ...[
                        const SizedBox(width: 10),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 180),
                          child: Text(name,
                              maxLines: 1, overflow: TextOverflow.ellipsis, style: imobText(15, weight: FontWeight.w800)),
                        ),
                      ],
                    ]),
                  ),
                ),
              ),
              middle: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  _NavLink(
                    label: 'Início',
                    accent: accent,
                    selected: location.startsWith('/imobgrowth/inicio'),
                    onTap: () => context.go('/imobgrowth/inicio'),
                  ),
                  if (allowed('/imobgrowth/indicadores')) _NavLink(
                    label: 'Indicadores',
                    accent: accent,
                    selected: location.startsWith('/imobgrowth/indicadores'),
                    onTap: () => context.go('/imobgrowth/indicadores'),
                  ),
                  _NavMenu(
                    label: 'Atendimentos',
                    accent: accent,
                    selected: location.startsWith('/imobgrowth/leads') ||
                        location.startsWith(agenda.path) ||
                        location.startsWith('/imobgrowth/contratos-digitais') ||
                        location.startsWith(whatsapp.path),
                    entries: const [
                      (label: 'Quadro de atendimentos', icon: Icons.view_kanban_outlined, path: '/imobgrowth/leads'),
                      (label: 'Novo atendimento', icon: Icons.person_add_alt_1_outlined, path: '/imobgrowth/leads/novo'),
                      (label: 'Clientes', icon: Icons.people_outline_rounded, path: '/imobgrowth/clientes'),
                      (label: 'Contratos digitais', icon: Icons.draw_outlined, path: '/imobgrowth/contratos-digitais'),
                      agenda,
                      whatsapp,
                    ],
                    onSelected: (path) => _go(context, path),
                  ),
                  _NavMenu(
                    label: 'Imóveis',
                    accent: accent,
                    selected: location.startsWith('/imobgrowth/imoveis') ||
                        location.startsWith('/imobgrowth/comunidade'),
                    entries: const [
                      (label: 'Meus imóveis', icon: Icons.home_work_outlined, path: '/imobgrowth/imoveis'),
                      (label: 'Novo imóvel', icon: Icons.add_home_outlined, path: '/imobgrowth/imoveis/novo'),
                      (label: 'Comunidade', icon: Icons.hub_outlined, path: '/imobgrowth/comunidade'),
                    ],
                    onSelected: (path) => _go(context, path),
                  ),
                  if (tenant?.erpEnabled ?? false)
                    _NavMenu(
                      label: 'Gestão',
                      accent: accent,
                      selected: location.startsWith('/imobgrowth/gestao'),
                      entries: [for (final t in erpTabs) (label: t.label, icon: t.icon, path: t.path)],
                      onSelected: (path) => _go(context, path),
                    ),
                  _NavMenu(
                    // Cliente com marca própria não vê o nome ImobGrowth.
                    label: whiteLabel ? 'Sites' : 'ImobGrowth Sites',
                    accent: accent,
                    selected: location.startsWith('/imobgrowth/site') || location.startsWith(blog.path),
                    entries: const [
                      (label: 'Meu site', icon: Icons.storefront_outlined, path: '/imobgrowth/site'),
                      blog,
                    ],
                    onSelected: (path) => _go(context, path),
                  ),
                ]),
              ),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                if (!allowed('/imobgrowth/suporte'))
                  const SizedBox.shrink()
                else if (compact)
                  IconButton(
                    tooltip: 'Suporte',
                    onPressed: () => context.go('/imobgrowth/suporte'),
                    icon: Icon(Icons.help_outline_rounded, color: accent),
                  )
                else
                  TextButton.icon(
                    onPressed: () => context.go('/imobgrowth/suporte'),
                    icon: Icon(Icons.help_outline_rounded, size: 18, color: accent),
                    label: Text('Suporte', style: imobText(13, weight: FontWeight.w700, color: accent)),
                  ),
                const SizedBox(width: 4),
                if (allowed('/imobgrowth/notificacoes')) IconButton(
                  tooltip: 'Notificações',
                  onPressed: () => context.go('/imobgrowth/notificacoes'),
                  icon: Badge(
                    isLabelVisible: notifications > 0,
                    label: Text(notifications > 99 ? '99+' : '$notifications'),
                    child: Icon(Icons.notifications_none_rounded, color: context.imob.textSec),
                  ),
                ),
                PopupMenuButton<String>(
                  tooltip: 'Menu',
                  position: PopupMenuPosition.under,
                  color: context.imob.surfaceAlt,
                  icon: Icon(Icons.apps_rounded, color: context.imob.textSec),
                  onSelected: (path) => _go(context, path),
                  itemBuilder: (_) => [
                    for (final e in [agenda, whatsapp, blog, if (isManager) team, plan, if (hasSettings) settings])
                      if (allowed(e.path)) _menuItem(context, e),
                  ],
                ),
                const SizedBox(width: 4),
                PopupMenuButton<String>(
                  tooltip: 'Perfil',
                  position: PopupMenuPosition.under,
                  color: context.imob.surfaceAlt,
                  onSelected: (path) => path == 'sair' ? ref.read(authStateProvider.notifier).logout() : _go(context, path),
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      enabled: false,
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(name, style: imobText(14, weight: FontWeight.w800, color: context.imob.text)),
                        Text(isManager ? 'Gestor' : 'Corretor', style: imobText(12, color: context.imob.textSec)),
                      ]),
                    ),
                    const PopupMenuDivider(),
                    for (final e in [profile, plan, if (isManager) team, if (hasSettings) settings])
                      if (allowed(e.path)) _menuItem(context, e),
                    // Admin do Triforce gerenciando o cliente não sai por aqui.
                    if (!acting) _menuItem(context, (label: 'Sair', icon: Icons.logout_rounded, path: 'sair')),
                  ],
                  child: Padding(padding: const EdgeInsets.all(4), child: avatar),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

PopupMenuItem<String> _menuItem(BuildContext context, _Entry e) => PopupMenuItem(
      value: e.path,
      child: Row(children: [
        Icon(e.icon, size: 18, color: context.imob.textSec),
        const SizedBox(width: 10),
        Text(e.label, style: imobText(13, weight: FontWeight.w600)),
      ]),
    );

Widget _navLabel(BuildContext context, String label, {required Color accent, required bool selected, bool menu = false}) =>
    Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Text(label,
            style: imobText(13.5,
                weight: selected ? FontWeight.w800 : FontWeight.w600, color: selected ? accent : context.imob.text)),
        if (menu) ...[
          const SizedBox(width: 2),
          Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: selected ? accent : context.imob.textSec),
        ],
      ]),
    );

class _NavLink extends StatelessWidget {
  final String label;
  final Color accent;
  final bool selected;
  final VoidCallback onTap;
  const _NavLink({required this.label, required this.accent, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) => InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: _navLabel(context, label, accent: accent, selected: selected),
      );
}

class _NavMenu extends ConsumerWidget {
  final String label;
  final Color accent;
  final bool selected;
  final List<_Entry> entries;
  final ValueChanged<String> onSelected;
  const _NavMenu({
    required this.label,
    required this.accent,
    required this.selected,
    required this.entries,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final allowed = ref.watch(screenGateProvider);
    final visible = entries.where((e) => allowed(e.path)).toList();
    // Menu sem nenhuma tela ligada some da barra.
    if (visible.isEmpty) return const SizedBox.shrink();
    return PopupMenuButton<String>(
      tooltip: label,
      position: PopupMenuPosition.under,
      color: context.imob.surfaceAlt,
      onSelected: onSelected,
      itemBuilder: (_) => [for (final e in visible) _menuItem(context, e)],
      child: _navLabel(context, label, accent: accent, selected: selected, menu: true),
    );
  }
}

/// Põe a barra superior em telas de fora do shell (editor de imóvel).
class ImobWithTopBar extends StatelessWidget {
  final Color accent;
  final String location;
  final Widget child;
  const ImobWithTopBar({super.key, required this.accent, required this.location, required this.child});

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.sizeOf(context).width < kImobWideWidth) return child;
    return Material(
      color: context.imob.bg,
      child: Column(children: [
        ImobTopBar(accent: accent, location: location),
        Expanded(child: MediaQuery.removePadding(context: context, removeTop: true, child: child)),
      ]),
    );
  }
}
