import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:flow_os/core/screens/screen_access.dart';
import 'package:flow_os/features/imobgrowth/data/imobgrowth_repository.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_home_screen.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_shell.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_image.dart';

const _kMaxItems = 5;

/// Início de quem não usa a Agenda: carteira, site e o que pede atenção nos imóveis.
class ImobPropertiesHome extends ConsumerWidget {
  const ImobPropertiesHome({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accent = imobAccent(ref);
    final allowed = ref.watch(screenGateProvider);
    final showProperties = allowed('/imobgrowth/imoveis');
    final tenant = ref.watch(imobMyTenantProvider).valueOrNull;
    final async = showProperties ? ref.watch(imobPropertiesProvider) : null;

    if (async != null && !async.hasValue) {
      if (!async.hasError) return const ImobListSkeleton(itemHeight: 72);
      return ImobError(async.error, onRetry: () => ref.invalidate(imobPropertiesProvider));
    }

    final all = async?.requireValue ?? const <ImobProperty>[];
    int count(Set<String> status) => all.where((p) => status.contains(p.status)).length;
    int contacts(ImobProperty p) => p.leads30d + p.whatsapp30d;

    final attention = <(ImobProperty, String)>[
      for (final p in all)
        if (p.status != 'sold' && p.status != 'rented')
          if (p.pendingApproval)
            (p, 'Aguardando aprovação')
          else if (p.cover == null)
            (p, 'Sem foto')
          else if (p.price <= 0)
            (p, 'Sem preço'),
    ];
    final wanted = [for (final p in all) if (contacts(p) > 0) p]..sort((a, b) => contacts(b).compareTo(contacts(a)));
    final recent = [...all]..sort((a, b) => (b.createdAt ?? DateTime(0)).compareTo(a.createdAt ?? DateTime(0)));
    final highlights = wanted.isNotEmpty ? wanted : recent;

    Widget section(String title) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 10),
          child: Text(title, style: imobText(18, weight: FontWeight.w800)),
        );

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: ImobCentered(
        child: RefreshIndicator(
          color: accent,
          onRefresh: () async {
            ref.invalidate(imobPropertiesProvider);
            ref.invalidate(imobMyTenantProvider);
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 32),
            children: [
              ImobGreeting(accent: accent),
              if (showProperties) ...[
                // Os cartões ficam metade sobre o topo colorido.
                Stack(children: [
                  Positioned(top: 0, left: 0, right: 0, height: 40, child: ColoredBox(color: accent)),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Row(children: [
                      _CountCard(value: count(const {'available'}), label: 'Disponíveis'),
                      const SizedBox(width: 8),
                      _CountCard(value: count(const {'reserved'}), label: 'Reservados'),
                      const SizedBox(width: 8),
                      _CountCard(value: count(const {'sold', 'rented'}), label: 'Fechados'),
                    ]),
                  ),
                ]),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: imobOn(accent),
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(context.imob.button(16))),
                    ),
                    onPressed: () => context.push('/imobgrowth/imoveis/novo'),
                    icon: const Icon(Icons.add_home_rounded),
                    label: Text('Novo imóvel', style: imobText(15, weight: FontWeight.w800, color: imobOn(accent))),
                  ),
                ),
              ],
              if (tenant != null && allowed('/imobgrowth/site'))
                _SiteCard(
                  tenant: tenant,
                  accent: accent,
                  contacts: showProperties ? all.fold<int>(0, (sum, p) => sum + contacts(p)) : null,
                ),
              if (showProperties && all.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(children: [
                    Icon(Icons.home_work_outlined, size: 56, color: accent),
                    const SizedBox(height: 12),
                    Text('Cadastre seu primeiro imóvel', style: imobText(16, weight: FontWeight.w800)),
                    const SizedBox(height: 6),
                    Text('Ele aparece na hora no seu site, pronto para enviar aos clientes.',
                        textAlign: TextAlign.center, style: imobText(13, color: context.imob.textSec)),
                  ]),
                ),
              if (attention.isNotEmpty) ...[
                section('Precisam de atenção'),
                for (final (p, reason) in attention.take(_kMaxItems))
                  _PropertyTile(property: p, detail: reason, accent: accent, warn: true),
              ],
              if (highlights.isNotEmpty) ...[
                section(wanted.isNotEmpty ? 'Mais procurados' : 'Cadastrados recentemente'),
                for (final p in highlights.take(_kMaxItems))
                  _PropertyTile(
                    property: p,
                    accent: accent,
                    detail: wanted.isNotEmpty
                        ? '${contacts(p)} ${contacts(p) == 1 ? 'contato' : 'contatos'} em 30 dias'
                        : '${imobBrl(p.price)}${imobPricePeriod(p.purpose, p.seasonUnit)}',
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _CountCard extends StatelessWidget {
  final int value;
  final String label;
  const _CountCard({required this.value, required this.label});

  @override
  Widget build(BuildContext context) => Expanded(
        child: Material(
          color: context.imob.surface,
          elevation: 2,
          shadowColor: Colors.black26,
          borderRadius: BorderRadius.circular(context.imob.card(14)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => context.go('/imobgrowth/imoveis'),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('$value', style: imobText(24, weight: FontWeight.w800)),
                const SizedBox(height: 6),
                // Encolhe em telas estreitas em vez de cortar o texto.
                FittedBox(fit: BoxFit.scaleDown, child: Text(label, style: imobText(12.5, weight: FontWeight.w800))),
              ]),
            ),
          ),
        ),
      );
}

/// Link do site do corretor: abrir, copiar e enviar.
class _SiteCard extends StatelessWidget {
  final ImobTenant tenant;
  final Color accent;

  /// Contatos dos imóveis nos últimos 30 dias; `null` sem a tela de Imóveis.
  final int? contacts;
  const _SiteCard({required this.tenant, required this.accent, required this.contacts});

  @override
  Widget build(BuildContext context) {
    final url = ImobUrls.site(tenant);
    void open(String link) => launchUrl(Uri.parse(link), mode: LaunchMode.externalApplication);

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 12, 12, 0),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.imob.surface,
        borderRadius: BorderRadius.circular(context.imob.card(16)),
        border: Border.all(color: context.imob.border),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.storefront_outlined, size: 20, color: accent),
          const SizedBox(width: 8),
          Text('Meu site', style: imobText(15, weight: FontWeight.w800)),
        ]),
        const SizedBox(height: 6),
        Text(url.replaceFirst('https://', ''),
            maxLines: 1, overflow: TextOverflow.ellipsis, style: imobText(13, color: context.imob.textSec)),
        if (contacts != null) ...[
          const SizedBox(height: 4),
          Text('$contacts ${contacts == 1 ? 'contato' : 'contatos'} nos imóveis em 30 dias',
              style: imobText(13, color: context.imob.textSec)),
        ],
        const SizedBox(height: 8),
        Wrap(spacing: 4, children: [
          TextButton.icon(
            onPressed: () => open(url),
            icon: const Icon(Icons.open_in_new_rounded, size: 18),
            label: const Text('Abrir'),
          ),
          TextButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: url));
              imobSnack(context, 'Link do site copiado.');
            },
            icon: const Icon(Icons.copy_rounded, size: 18),
            label: const Text('Copiar'),
          ),
          TextButton.icon(
            onPressed: () => open('https://wa.me/?text=${Uri.encodeComponent(url)}'),
            icon: const Icon(Icons.share_rounded, size: 18),
            label: const Text('Enviar'),
          ),
        ]),
      ]),
    );
  }
}

class _PropertyTile extends StatelessWidget {
  final ImobProperty property;
  final String detail;
  final Color accent;
  final bool warn;
  const _PropertyTile({required this.property, required this.detail, required this.accent, this.warn = false});

  @override
  Widget build(BuildContext context) {
    final cover = property.cover;
    final placeholder = ColoredBox(
      color: context.imob.surfaceAlt,
      child: Icon(Icons.photo_outlined, color: context.imob.textSec),
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: Material(
        color: context.imob.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(context.imob.card(14)),
          side: BorderSide(color: context.imob.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          contentPadding: const EdgeInsets.only(left: 10, right: 8),
          onTap: () => context.push('/imobgrowth/imoveis/${property.id}', extra: property),
          leading: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: SizedBox.square(
              dimension: 48,
              child: cover == null
                  ? placeholder
                  : ImobImage(cover, cacheWidth: 150, fallback: placeholder),
            ),
          ),
          title: Text(property.title,
              maxLines: 1, overflow: TextOverflow.ellipsis, style: imobText(14.5, weight: FontWeight.w800)),
          subtitle: Text(detail,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: imobText(12.5,
                  color: warn
                      ? (Theme.of(context).brightness == Brightness.light ? const Color(0xFFB45309) : const Color(0xFFF59E0B))
                      : context.imob.textSec)),
          trailing: Icon(Icons.chevron_right_rounded, color: context.imob.textSec),
        ),
      ),
    );
  }
}
