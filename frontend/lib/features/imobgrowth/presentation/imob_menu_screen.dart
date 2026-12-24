import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:flow_os/core/auth/auth_service.dart';
import 'package:flow_os/core/config/app_config.dart';
import 'package:flow_os/core/screens/screen_access.dart';
import 'package:flow_os/features/imobgrowth/data/imobgrowth_repository.dart';
import 'package:flow_os/features/imobgrowth/presentation/erp/erp_widgets.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_notifications_screen.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_shell.dart';

typedef _Item = ({String label, IconData icon, String path});

/// Aba "Menu" do celular: tudo que não cabe na barra inferior.
class ImobMenuScreen extends ConsumerStatefulWidget {
  const ImobMenuScreen({super.key});

  @override
  ConsumerState<ImobMenuScreen> createState() => _ImobMenuScreenState();
}

class _ImobMenuScreenState extends ConsumerState<ImobMenuScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final accent = imobAccent(ref);
    final tenant = ref.watch(imobMyTenantProvider).valueOrNull;
    final user = ref.watch(currentUserProvider);
    final acting = ref.watch(imobActingTenantSlugProvider) != null;
    final isManager = tenant?.isManager ?? false;
    final notifications = imobNotificationCount(ref);
    final allowed = ref.watch(screenGateProvider);

    final name = [user?.name, tenant?.ownerName, tenant?.name].firstWhere((v) => v != null && v.isNotEmpty, orElse: () => '')!;
    final creci = [tenant?.creci, tenant?.creciState].where((v) => v != null && v.isNotEmpty).join('/');
    final subtitle = [tenant?.name, if (creci.isNotEmpty) 'CRECI $creci'].where((v) => v != null && v.isNotEmpty).join(' · ');
    final photo = (user?.photoUrl?.isNotEmpty ?? false) ? user!.photoUrl! : (tenant?.logoUrl ?? '');

    final sections = <String, List<_Item>>{
      'Geral': [
        (label: 'Início', icon: Icons.dashboard_outlined, path: '/imobgrowth/inicio'),
        (label: 'Indicadores', icon: Icons.insights_outlined, path: '/imobgrowth/indicadores'),
        (label: 'Notificações', icon: Icons.notifications_none_rounded, path: '/imobgrowth/notificacoes'),
      ],
      'Atendimentos': [
        (label: 'Atendimentos', icon: Icons.assignment_ind_outlined, path: '/imobgrowth/leads'),
        (label: 'Agenda', icon: Icons.event_outlined, path: '/imobgrowth/agenda'),
        (label: 'Clientes', icon: Icons.people_outline_rounded, path: '/imobgrowth/clientes'),
        if (isManager) (label: 'Transferir leads', icon: Icons.swap_horiz_rounded, path: '/imobgrowth/transferir'),
      ],
      'Imóveis': [
        (label: 'Imóveis', icon: Icons.home_outlined, path: '/imobgrowth/imoveis'),
        (label: 'Comunidade', icon: Icons.hub_outlined, path: '/imobgrowth/comunidade'),
      ],
      if (tenant?.erpEnabled ?? false)
        'Gestão': [for (final t in erpTabs) (label: t.label, icon: t.icon, path: t.path)],
      'Mais': [
        (label: 'Meu site', icon: Icons.storefront_outlined, path: '/imobgrowth/site'),
        (label: 'Blog e medição', icon: Icons.article_outlined, path: '/imobgrowth/conteudo'),
        (label: 'WhatsApp', icon: Icons.forum_outlined, path: '/imobgrowth/whatsapp'),
        (label: 'Suporte', icon: Icons.help_outline_rounded, path: '/imobgrowth/suporte'),
        if (isManager) (label: 'Equipe', icon: Icons.groups_outlined, path: '/imobgrowth/equipe'),
        (label: 'Meu plano', icon: Icons.workspace_premium_outlined, path: '/imobgrowth/plano'),
        (label: 'Meu perfil', icon: Icons.person_outline_rounded, path: '/imobgrowth/perfil'),
        if (ref.watch(appConfigProvider).flavor == Flavor.imobgrowth)
          (label: 'Configurações', icon: Icons.settings_outlined, path: '/imobgrowth/configuracoes'),
        if (!acting) (label: 'Sair', icon: Icons.logout_rounded, path: 'sair'),
      ],
    };
    final q = _query.trim().toLowerCase();
    bool visible(_Item i) => allowed(i.path) && i.label.toLowerCase().contains(q);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: ImobCentered(
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Row(children: [
                CircleAvatar(
                  radius: 26,
                  backgroundColor: accent,
                  backgroundImage: photo.isNotEmpty ? NetworkImage(photo) : null,
                  child: photo.isNotEmpty
                      ? null
                      : Text(name.isEmpty ? '?' : name.characters.first.toUpperCase(),
                          style: imobText(18, weight: FontWeight.w800, color: imobOn(accent))),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: imobText(17, weight: FontWeight.w800)),
                    if (subtitle.isNotEmpty)
                      Text(subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: imobText(12.5, color: context.imob.textSec)),
                  ]),
                ),
              ]),
            ),
          ),
          TextField(
            style: imobText(14),
            decoration: imobInput(context, 'Buscar').copyWith(suffixIcon: const Icon(Icons.search_rounded)),
            onChanged: (v) => setState(() => _query = v),
          ),
          for (final section in sections.entries)
            if (section.value.any(visible)) ...[
              Padding(
                padding: const EdgeInsets.only(top: 18, bottom: 8),
                child: Text(section.key, style: imobText(13, weight: FontWeight.w700, color: context.imob.textSec)),
              ),
              LayoutBuilder(builder: (context, box) {
                final width = (box.maxWidth - 10) / 2;
                return Wrap(spacing: 10, runSpacing: 10, children: [
                  for (final item in section.value)
                    if (visible(item))
                      SizedBox(
                        width: width,
                        child: _tile(item, accent, item.path == '/imobgrowth/notificacoes' ? notifications : 0),
                      ),
                ]);
              }),
            ],
        ]),
      ),
    );
  }

  Widget _tile(_Item item, Color accent, int badge) => Material(
        color: context.imob.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(context.imob.card(16)),
          side: BorderSide(color: context.imob.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => item.path == 'sair' ? ref.read(authStateProvider.notifier).logout() : context.go(item.path),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(item.icon, size: 22, color: accent),
                const Spacer(),
                if (badge > 0) Badge(label: Text(badge > 99 ? '99+' : '$badge')),
              ]),
              const SizedBox(height: 14),
              Text(item.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: imobText(14, weight: FontWeight.w700)),
            ]),
          ),
        ),
      );
}
