import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:flow_os/core/auth/auth_service.dart';
import 'package:flow_os/core/screens/screen_access.dart';
import 'package:flow_os/features/imobgrowth/data/imobgrowth_repository.dart';
import 'package:flow_os/features/imobgrowth/presentation/erp/erp_widgets.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_shell.dart';

typedef ImobMenuItem = ({String label, IconData icon, String path});

/// Itens do Menu do celular; a barra inferior puxa daqui quando sobra vaga.
/// Notificações e perfil ficam no topo; plano, suporte e configurações, dentro do Perfil.
Map<String, List<ImobMenuItem>> imobMenuSections({
  required bool isManager,
  required bool erpEnabled,
  required bool canLogout,
}) =>
    {
      'Geral': [
        (label: 'Início', icon: Icons.dashboard_outlined, path: '/imobgrowth/inicio'),
        (label: 'Indicadores', icon: Icons.insights_outlined, path: '/imobgrowth/indicadores'),
      ],
      'Atendimentos': [
        (label: 'Atendimentos', icon: Icons.assignment_ind_outlined, path: '/imobgrowth/leads'),
        (label: 'Agenda', icon: Icons.event_outlined, path: '/imobgrowth/agenda'),
        (label: 'Clientes', icon: Icons.people_outline_rounded, path: '/imobgrowth/clientes'),
        (label: 'Contratos digitais', icon: Icons.draw_outlined, path: '/imobgrowth/contratos-digitais'),
        if (isManager) (label: 'Transferir leads', icon: Icons.swap_horiz_rounded, path: '/imobgrowth/transferir'),
      ],
      'Imóveis': [
        (label: 'Imóveis', icon: Icons.home_outlined, path: '/imobgrowth/imoveis'),
        (label: 'Comunidade', icon: Icons.hub_outlined, path: '/imobgrowth/comunidade'),
      ],
      if (erpEnabled) 'Gestão': [for (final t in erpTabs) (label: t.label, icon: t.icon, path: t.path)],
      'Mais': [
        (label: 'Meu site', icon: Icons.storefront_outlined, path: '/imobgrowth/site'),
        (label: 'Blog e medição', icon: Icons.article_outlined, path: '/imobgrowth/conteudo'),
        (label: 'WhatsApp', icon: Icons.forum_outlined, path: '/imobgrowth/whatsapp'),
        if (isManager) (label: 'Equipe', icon: Icons.groups_outlined, path: '/imobgrowth/equipe'),
        if (canLogout) (label: 'Sair', icon: Icons.logout_rounded, path: 'sair'),
      ],
    };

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
    final allowed = ref.watch(screenGateProvider);

    final name = [user?.name, tenant?.ownerName, tenant?.name].firstWhere((v) => v != null && v.isNotEmpty, orElse: () => '')!;
    final creci = [tenant?.creci, tenant?.creciState].where((v) => v != null && v.isNotEmpty).join('/');
    final subtitle = [tenant?.name, if (creci.isNotEmpty) 'CRECI $creci'].where((v) => v != null && v.isNotEmpty).join(' · ');
    final photo = (user?.photoUrl?.isNotEmpty ?? false) ? user!.photoUrl! : (tenant?.logoUrl ?? '');

    final sections = imobMenuSections(
      isManager: isManager,
      erpEnabled: tenant?.erpEnabled ?? false,
      canLogout: !acting,
    );
    final q = _query.trim().toLowerCase();
    bool visible(ImobMenuItem i) => allowed(i.path) && i.label.toLowerCase().contains(q);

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
                  backgroundImage: photo.isNotEmpty ? CachedNetworkImageProvider(photo) : null,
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
                        child: _tile(item, accent),
                      ),
                ]);
              }),
            ],
        ]),
      ),
    );
  }

  Widget _tile(ImobMenuItem item, Color accent) => Material(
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
              Icon(item.icon, size: 22, color: accent),
              const SizedBox(height: 14),
              Text(item.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: imobText(14, weight: FontWeight.w700)),
            ]),
          ),
        ),
      );
}
