import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:flow_os/features/imobgrowth/data/imobgrowth_repository.dart';
import 'imob_shell.dart';

/// Lista de imóveis do corretor, com filtros, destaque e reordenação.
class ImobPropertiesScreen extends ConsumerStatefulWidget {
  const ImobPropertiesScreen({super.key});

  @override
  ConsumerState<ImobPropertiesScreen> createState() => _ImobPropertiesScreenState();
}

class _ImobPropertiesScreenState extends ConsumerState<ImobPropertiesScreen> {
  String _purpose = 'all';
  String _status = 'all';
  List<ImobProperty>? _order; // ordem local otimista durante o arrasto

  bool get _filtered => _purpose != 'all' || _status != 'all';

  Future<void> _toggleFeatured(ImobProperty p) async {
    try {
      await ref.read(imobGrowthRepositoryProvider).saveProperty(
            {'featured': !p.featured},
            id: p.id,
            tenantSlug: ref.read(imobActingTenantSlugProvider),
          );
      ref.invalidate(imobPropertiesProvider);
    } catch (e) {
      if (mounted) imobSnack(context, '$e', error: true);
    }
  }

  Future<void> _delete(ImobProperty p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kImobSurface,
        title: Text('Excluir imóvel?', style: imobText(16, weight: FontWeight.w800)),
        content: Text('"${p.title}" sai do app e do site. Essa ação não pode ser desfeita.',
            style: imobText(13, color: kImobTextSec)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFDC2626)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(imobGrowthRepositoryProvider).deleteProperty(p.id, tenantSlug: ref.read(imobActingTenantSlugProvider));
      ref.invalidate(imobPropertiesProvider);
      if (mounted) imobSnack(context, 'Imóvel excluído.');
    } catch (e) {
      if (mounted) imobSnack(context, '$e', error: true);
    }
  }

  Future<void> _reorder(List<ImobProperty> list, int oldIndex, int newIndex) async {
    final next = [...list];
    next.insert(newIndex, next.removeAt(oldIndex));
    setState(() => _order = next);
    try {
      await ref.read(imobGrowthRepositoryProvider).reorderProperties(
            next.map((p) => p.id).toList(),
            tenantSlug: ref.read(imobActingTenantSlugProvider),
          );
      ref.invalidate(imobPropertiesProvider);
    } catch (e) {
      if (mounted) imobSnack(context, '$e', error: true);
    } finally {
      if (mounted) setState(() => _order = null);
    }
  }

  void _share(ImobTenant? t, ImobProperty p) {
    if (t == null) return;
    final url = ImobUrls.property(t, p);
    final text = Uri.encodeComponent('${p.title} — ${imobBrl(p.price)}\n$url');
    launchUrl(Uri.parse('https://wa.me/?text=$text'), mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final accent = imobAccent(ref);
    final tenant = ref.watch(imobMyTenantProvider).valueOrNull;
    final async = ref.watch(imobPropertiesProvider);

    return Scaffold(
      backgroundColor: kImobBg,
      appBar: imobAppBar(tenant?.name ?? 'Meus imóveis', actions: [
        IconButton(
          tooltip: 'Atualizar',
          onPressed: () => ref.invalidate(imobPropertiesProvider),
          icon: const Icon(Icons.refresh_rounded, color: kImobTextSec),
        ),
      ]),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: accent,
        foregroundColor: Colors.white,
        onPressed: () => context.push('/imobgrowth/imoveis/novo'),
        icon: const Icon(Icons.add_home_rounded),
        label: const Text('Novo imóvel'),
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => _ErrorView(message: '$e', onRetry: () => ref.invalidate(imobPropertiesProvider)),
        data: (all) {
          final source = _order ?? all;
          final list = source.where((p) {
            if (_purpose != 'all' && p.purpose != _purpose) return false;
            if (_status != 'all' && p.status != _status) return false;
            return true;
          }).toList();
          final available = all.where((p) => p.status == 'available').length;

          final header = Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${all.length} imóveis · $available disponíveis', style: imobText(13, color: kImobTextSec)),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: [
                  for (final e in const {'all': 'Todos', 'sale': 'Venda', 'rent': 'Aluguel'}.entries)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(e.value),
                        selected: _purpose == e.key,
                        selectedColor: accent.withValues(alpha: 0.3),
                        onSelected: (_) => setState(() => _purpose = e.key),
                      ),
                    ),
                  const SizedBox(width: 4),
                  DropdownButton<String>(
                    value: _status,
                    dropdownColor: kImobSurfaceAlt,
                    underline: const SizedBox.shrink(),
                    style: imobText(13),
                    items: [
                      const DropdownMenuItem(value: 'all', child: Text('Todos os status')),
                      for (final s in kImobStatuses.entries) DropdownMenuItem(value: s.key, child: Text(s.value)),
                    ],
                    onChanged: (v) => setState(() => _status = v ?? 'all'),
                  ),
                ]),
              ),
              if (!_filtered && all.length > 1)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text('Arraste pelo ícone ≡ para definir a ordem no site.',
                      style: imobText(11.5, color: kImobTextSec)),
                ),
            ]),
          );

          if (all.isEmpty) {
            return ListView(children: [
              header,
              _EmptyView(accent: accent, onCreate: () => context.push('/imobgrowth/imoveis/novo')),
            ]);
          }

          Widget card(ImobProperty p, int i) => _PropertyCard(
                key: ValueKey(p.id),
                property: p,
                accent: accent,
                dragIndex: _filtered ? null : i,
                onTap: () => context.push('/imobgrowth/imoveis/${p.id}', extra: p),
                onFeatured: () => _toggleFeatured(p),
                onDelete: () => _delete(p),
                onShare: () => _share(tenant, p),
                onCopy: tenant == null
                    ? null
                    : () {
                        Clipboard.setData(ClipboardData(text: ImobUrls.property(tenant, p)));
                        imobSnack(context, 'Link do imóvel copiado.');
                      },
              );

          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(imobPropertiesProvider),
            child: _filtered
                ? ListView(
                    padding: const EdgeInsets.only(bottom: 96),
                    children: [header, for (var i = 0; i < list.length; i++) card(list[i], i)],
                  )
                : ReorderableListView.builder(
                    header: header,
                    padding: const EdgeInsets.only(bottom: 96),
                    buildDefaultDragHandles: false,
                    itemCount: list.length,
                    onReorderItem: (o, n) => _reorder(list, o, n),
                    itemBuilder: (_, i) => card(list[i], i),
                  ),
          );
        },
      ),
    );
  }
}

class _PropertyCard extends StatelessWidget {
  final ImobProperty property;
  final Color accent;
  final int? dragIndex;
  final VoidCallback onTap;
  final VoidCallback onFeatured;
  final VoidCallback onDelete;
  final VoidCallback onShare;
  final VoidCallback? onCopy;

  const _PropertyCard({
    super.key,
    required this.property,
    required this.accent,
    required this.dragIndex,
    required this.onTap,
    required this.onFeatured,
    required this.onDelete,
    required this.onShare,
    required this.onCopy,
  });

  @override
  Widget build(BuildContext context) {
    final p = property;
    final statusColor = switch (p.status) {
      'available' => const Color(0xFF10B981),
      'reserved' => const Color(0xFFF59E0B),
      'hidden' => kImobTextSec,
      _ => const Color(0xFFEF4444),
    };
    final specs = [
      if (p.areaM2 > 0) '${p.areaM2.toStringAsFixed(0)} m²',
      if (p.bedrooms > 0) '${p.bedrooms} quartos',
      if (p.bathrooms > 0) '${p.bathrooms} banh.',
      if (p.parkingSpots > 0) '${p.parkingSpots} vagas',
    ].join(' · ');

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      decoration: BoxDecoration(
        color: kImobSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: kImobBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
            width: 112,
            height: 112,
            child: p.cover != null
                ? Image.network(p.cover!, fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const _NoPhoto())
                : const _NoPhoto(),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(kImobStatuses[p.status] ?? p.status,
                        style: imobText(10, weight: FontWeight.w800, color: statusColor)),
                  ),
                  const SizedBox(width: 6),
                  Text(kImobPurposes[p.purpose] ?? '', style: imobText(11, color: kImobTextSec)),
                ]),
                const SizedBox(height: 4),
                Text(p.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: imobText(14, weight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(
                  p.purpose == 'rent' ? '${imobBrl(p.price)}/mês' : imobBrl(p.price),
                  style: imobText(14, weight: FontWeight.w800, color: accent),
                ),
                if (p.location.isNotEmpty || specs.isNotEmpty)
                  Text([p.location, specs].where((e) => e.isNotEmpty).join(' — '),
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: imobText(11.5, color: kImobTextSec)),
              ]),
            ),
          ),
          Column(children: [
            IconButton(
              tooltip: p.featured ? 'Remover destaque' : 'Destacar no site',
              onPressed: onFeatured,
              icon: Icon(p.featured ? Icons.star_rounded : Icons.star_outline_rounded,
                  color: p.featured ? const Color(0xFFFBBF24) : kImobTextSec),
            ),
            PopupMenuButton<String>(
              color: kImobSurfaceAlt,
              icon: const Icon(Icons.more_vert_rounded, color: kImobTextSec),
              onSelected: (v) => switch (v) {
                'edit' => onTap(),
                'share' => onShare(),
                'copy' => onCopy?.call(),
                'delete' => onDelete(),
                _ => null,
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'edit', child: Text('Editar')),
                PopupMenuItem(value: 'share', child: Text('Enviar no WhatsApp')),
                PopupMenuItem(value: 'copy', child: Text('Copiar link')),
                PopupMenuItem(value: 'delete', child: Text('Excluir')),
              ],
            ),
            if (dragIndex != null)
              ReorderableDragStartListener(
                index: dragIndex!,
                child: const Padding(
                  padding: EdgeInsets.all(8),
                  child: Icon(Icons.drag_handle_rounded, color: kImobTextSec),
                ),
              ),
          ]),
        ]),
      ),
    );
  }
}

class _NoPhoto extends StatelessWidget {
  const _NoPhoto();

  @override
  Widget build(BuildContext context) => Container(
        color: kImobSurfaceAlt,
        child: const Center(child: Icon(Icons.photo_outlined, color: kImobTextSec)),
      );
}

class _EmptyView extends StatelessWidget {
  final Color accent;
  final VoidCallback onCreate;
  const _EmptyView({required this.accent, required this.onCreate});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(32),
        child: Column(children: [
          Icon(Icons.home_work_outlined, size: 56, color: accent),
          const SizedBox(height: 12),
          Text('Cadastre seu primeiro imóvel', style: imobText(16, weight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text('Ele aparece na hora no seu site-catálogo, pronto para enviar aos clientes.',
              textAlign: TextAlign.center, style: imobText(13, color: kImobTextSec)),
          const SizedBox(height: 16),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: accent),
            onPressed: onCreate,
            icon: const Icon(Icons.add_home_rounded),
            label: const Text('Novo imóvel'),
          ),
        ]),
      );
}

class _ErrorView extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const _ErrorView({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(message.replaceFirst('Exception: ', ''),
                textAlign: TextAlign.center, style: imobText(13, color: Colors.redAccent)),
            const SizedBox(height: 12),
            OutlinedButton(onPressed: onRetry, child: const Text('Tentar de novo')),
          ]),
        ),
      );
}
