import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:flow_os/features/imobgrowth/data/imob_network.dart';
import 'package:flow_os/features/imobgrowth/data/imobgrowth_repository.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_network_screen.dart';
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
  int _page = 0;
  static const _pageSize = 5;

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

  Future<void> _approve(ImobProperty p, bool approve) async {
    try {
      await ref.read(imobGrowthRepositoryProvider).approveProperty(p.id, approve, tenantSlug: ref.read(imobActingTenantSlugProvider));
      ref.invalidate(imobPropertiesProvider);
      if (mounted) imobSnack(context, approve ? 'Imóvel aprovado.' : 'Imóvel recusado: ficou oculto.');
    } catch (e) {
      if (mounted) imobSnack(context, '$e'.replaceFirst('Exception: ', ''), error: true);
    }
  }

  Future<void> _delete(ImobProperty p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.imob.surface,
        title: Text('Excluir imóvel?', style: imobText(16, weight: FontWeight.w800)),
        content: Text('"${p.title}" sai do app e do site. Essa ação não pode ser desfeita.',
            style: imobText(13, color: context.imob.textSec)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFDC2626), foregroundColor: Colors.white),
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

  Future<void> _persistOrder(List<ImobProperty> next) async {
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

  /// Arrasto na lista (celular): índices relativos à página atual.
  Future<void> _reorder(List<ImobProperty> full, int oldIndex, int newIndex) {
    final offset = _page * _pageSize;
    final next = [...full];
    next.insert(offset + newIndex, next.removeAt(offset + oldIndex));
    return _persistOrder(next);
  }

  /// Mover uma posição para frente/trás (funciona entre páginas e no grid do desktop).
  Future<void> _move(List<ImobProperty> full, ImobProperty p, int delta) {
    final i = full.indexWhere((e) => e.id == p.id);
    final j = i + delta;
    if (i < 0 || j < 0 || j >= full.length) return Future.value();
    final next = [...full];
    next.insert(j, next.removeAt(i));
    return _persistOrder(next);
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
    final shares = ref.watch(imobMySharesProvider).valueOrNull ?? const <String, double>{};
    final async = ref.watch(imobPropertiesProvider);
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final bottomPad = wide ? 110.0 : 130.0;

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      floatingActionButton: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            boxShadow: [BoxShadow(color: accent.withValues(alpha: 0.5), blurRadius: 26, offset: const Offset(0, 8))],
          ),
          child: FloatingActionButton.extended(
            elevation: 0,
            backgroundColor: accent,
            foregroundColor: imobOn(accent),
            onPressed: () => context.push('/imobgrowth/imoveis/novo'),
            icon: const Icon(Icons.add_home_rounded),
            label: Text('Novo imóvel', style: imobText(14, weight: FontWeight.w800, color: imobOn(accent))),
          ),
      ),
      body: async.when(
        loading: () => const ImobListSkeleton(),
        error: (e, _) => _ErrorView(message: '$e', onRetry: () => ref.invalidate(imobPropertiesProvider)),
        data: (all) {
          final source = _order ?? all;
          final list = source.where((p) {
            if (_purpose != 'all' && p.purpose != _purpose) return false;
            if (_status != 'all' && p.status != _status) return false;
            return true;
          }).toList();
          int count(String s) => all.where((p) => p.status == s).length;

          final pages = (list.length / _pageSize).ceil().clamp(1, 9999);
          final page = _page.clamp(0, pages - 1);
          final from = page * _pageSize;
          final pageItems = list.skip(from).take(_pageSize).toList();

          final header = _Header(
            accent: accent,
            tenant: tenant,
            total: all.length,
            available: count('available'),
            reserved: count('reserved'),
            closed: count('sold') + count('rented'),
            purpose: _purpose,
            status: _status,
            showDragHint: !_filtered && all.length > 1,
            gridMode: wide,
            onPurpose: (v) => setState(() {
              _purpose = v;
              _page = 0;
            }),
            onStatus: (v) => setState(() {
              _status = v;
              _page = 0;
            }),
          );

          if (all.isEmpty) {
            return _Centered(
              maxWidth: wide ? 1400 : 1000,
              child: ListView(children: [
                header,
                _EmptyView(accent: accent, onCreate: () => context.push('/imobgrowth/imoveis/novo')),
              ]),
            );
          }

          Widget card(ImobProperty p, int i, {bool grid = false}) => _PropertyCard(
                key: ValueKey(p.id),
                property: p,
                accent: accent,
                grid: grid,
                dragIndex: (_filtered || grid) ? null : i,
                onMoveUp: (_filtered || !grid) ? null : () => _move(source, p, -1),
                onMoveDown: (_filtered || !grid) ? null : () => _move(source, p, 1),
                onTap: () => context.push('/imobgrowth/imoveis/${p.id}', extra: p),
                onFeatured: () => _toggleFeatured(p),
                onDelete: () => _delete(p),
                onShare: () => _share(tenant, p),
                onNetwork: (tenant?.isManager ?? false) ? () => showImobShareDialog(context, ref, p) : null,
                onApprove: (tenant?.isManager ?? false) && p.pendingApproval ? (ok) => _approve(p, ok) : null,
                inNetwork: shares.containsKey(p.id),
                onCopy: tenant == null
                    ? null
                    : () {
                        Clipboard.setData(ClipboardData(text: ImobUrls.property(tenant, p)));
                        imobSnack(context, 'Link do imóvel copiado.');
                      },
              );

          final pager = _Pager(
            accent: accent,
            page: page,
            pages: pages,
            from: list.isEmpty ? 0 : from + 1,
            to: from + pageItems.length,
            total: list.length,
            onPage: (v) => setState(() => _page = v),
          );

          final empty = list.isEmpty
              ? Padding(
                  padding: const EdgeInsets.all(40),
                  child: Center(child: Text('Nenhum imóvel com esses filtros.', style: imobText(13, color: context.imob.textSec))),
                )
              : const SizedBox.shrink();

          // Desktop: grid de 3 colunas
          if (wide) {
            return _Centered(
              maxWidth: 1400,
              child: RefreshIndicator(
                color: accent,
                onRefresh: () async => ref.invalidate(imobPropertiesProvider),
                child: ListView(
                  padding: EdgeInsets.only(bottom: bottomPad),
                  children: [
                    header,
                    empty,
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: LayoutBuilder(builder: (context, c) {
                        const gap = 16.0;
                        final w = (c.maxWidth - gap * 2) / 3 - 0.5;
                        return Wrap(
                          spacing: gap,
                          runSpacing: gap,
                          children: [for (var i = 0; i < pageItems.length; i++) SizedBox(width: w, child: card(pageItems[i], i, grid: true))],
                        );
                      }),
                    ),
                    pager,
                  ],
                ),
              ),
            );
          }

          // Celular: lista com arrastar para reordenar (dentro da página)
          return _Centered(
            child: RefreshIndicator(
              color: accent,
              onRefresh: () async => ref.invalidate(imobPropertiesProvider),
              child: _filtered
                  ? ListView(
                      padding: EdgeInsets.only(bottom: bottomPad),
                      children: [header, empty, for (var i = 0; i < pageItems.length; i++) card(pageItems[i], i), pager],
                    )
                  : ReorderableListView.builder(
                      header: header,
                      footer: pager,
                      padding: EdgeInsets.only(bottom: bottomPad),
                      buildDefaultDragHandles: false,
                      proxyDecorator: (child, _, _) => Material(color: Colors.transparent, child: child),
                      itemCount: pageItems.length,
                      onReorderItem: (o, n) => _reorder(source, o, n),
                      itemBuilder: (_, i) => card(pageItems[i], i),
                    ),
            ),
          );
        },
      ),
    );
  }
}

/// Paginação: anterior, números e próxima.
class _Pager extends StatelessWidget {
  final Color accent;
  final int page, pages, from, to, total;
  final ValueChanged<int> onPage;
  const _Pager({required this.accent, required this.page, required this.pages, required this.from, required this.to, required this.total, required this.onPage});

  @override
  Widget build(BuildContext context) {
    if (total == 0) return const SizedBox.shrink();
    // janela de até 5 números ao redor da página atual
    var start = (page - 2).clamp(0, (pages - 5).clamp(0, pages));
    final end = (start + 5).clamp(0, pages);
    Widget btn({required Widget child, required VoidCallback? onTap, bool selected = false}) => GestureDetector(
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              color: selected ? accent : context.imob.surface,
              border: Border.all(color: selected ? accent : context.imob.border),
              boxShadow: selected ? [BoxShadow(color: accent.withValues(alpha: 0.35), blurRadius: 12)] : null,
            ),
            child: child,
          ),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 22, 16, 0),
      child: Column(children: [
        Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [
          btn(
            onTap: page > 0 ? () => onPage(page - 1) : null,
            child: Icon(Icons.chevron_left_rounded, color: page > 0 ? context.imob.text : context.imob.text.withValues(alpha: 0.24)),
          ),
          for (var i = start; i < end; i++)
            btn(
              selected: i == page,
              onTap: () => onPage(i),
              child: Text('${i + 1}', style: imobText(14, weight: FontWeight.w800, color: i == page ? imobOn(accent) : context.imob.textSec)),
            ),
          btn(
            onTap: page < pages - 1 ? () => onPage(page + 1) : null,
            child: Icon(Icons.chevron_right_rounded, color: page < pages - 1 ? context.imob.text : context.imob.text.withValues(alpha: 0.24)),
          ),
        ]),
        const SizedBox(height: 10),
        Text('Mostrando $from–$to de $total imóveis', style: imobText(12, color: context.imob.textSec)),
      ]),
    );
  }
}

/// Limita a largura do conteúdo em telas grandes.
class _Centered extends StatelessWidget {
  final Widget child;
  final double maxWidth;
  const _Centered({required this.child, this.maxWidth = 1000});

  @override
  Widget build(BuildContext context) =>
      Align(alignment: Alignment.topCenter, child: ConstrainedBox(constraints: BoxConstraints(maxWidth: maxWidth), child: child));
}

class _Header extends StatelessWidget {
  final Color accent;
  final ImobTenant? tenant;
  final int total, available, reserved, closed;
  final String purpose, status;
  final bool showDragHint;
  final bool gridMode;
  final ValueChanged<String> onPurpose, onStatus;

  const _Header({
    required this.accent,
    required this.tenant,
    required this.total,
    required this.available,
    required this.reserved,
    required this.closed,
    required this.purpose,
    required this.status,
    required this.showDragHint,
    required this.gridMode,
    required this.onPurpose,
    required this.onStatus,
  });

  @override
  Widget build(BuildContext context) {
    final hour = DateTime.now().hour;
    final greet = hour < 12 ? 'Bom dia' : (hour < 18 ? 'Boa tarde' : 'Boa noite');
    final name = (tenant?.ownerName?.trim().isNotEmpty == true ? tenant!.ownerName! : tenant?.name ?? '').split(' ').first;

    final stats = [
      (label: 'Disponíveis', value: available, icon: Icons.check_circle_rounded, color: const Color(0xFF10B981), key: 'available'),
      (label: 'Reservados', value: reserved, icon: Icons.bookmark_rounded, color: const Color(0xFFF59E0B), key: 'reserved'),
      (label: 'Fechados', value: closed, icon: Icons.verified_rounded, color: const Color(0xFFA78BFA), key: 'sold'),
    ];

    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(name.isEmpty ? greet : '$greet, $name 👋', style: imobText(13, color: context.imob.textSec, weight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text('Seus imóveis', style: imobText(28, weight: FontWeight.w900).copyWith(letterSpacing: -0.8)),
              ]),
            ),
          ]),
          const SizedBox(height: 16),
          // Cartão hero com o total
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(context.imob.card(22)),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [accent.withValues(alpha: 0.30), accent.withValues(alpha: 0.06), context.imob.surface],
              ),
              border: Border.all(color: accent.withValues(alpha: 0.35)),
            ),
            child: Row(children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  color: accent,
                  boxShadow: [BoxShadow(color: accent.withValues(alpha: 0.5), blurRadius: 20)],
                ),
                child: Icon(Icons.apartment_rounded, color: imobOn(accent), size: 28),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('$total', style: imobText(34, weight: FontWeight.w900).copyWith(height: 1, letterSpacing: -1)),
                  const SizedBox(height: 4),
                  Text('imóveis no seu portfólio', style: imobText(12.5, color: context.imob.textSec)),
                ]),
              ),
              if (total > 0)
                Column(mainAxisSize: MainAxisSize.min, children: [
                  _Ring(value: available / total, color: const Color(0xFF10B981), label: '${(available / total * 100).round()}%'),
                  const SizedBox(height: 4),
                  Text('disponíveis', style: imobText(11, weight: FontWeight.w600, color: context.imob.textSec)),
                ]),
            ]),
          ),
          const SizedBox(height: 12),
          Row(children: [
            for (var i = 0; i < stats.length; i++) ...[
              if (i > 0) const SizedBox(width: 10),
              Expanded(
                child: _StatTile(
                  label: stats[i].label,
                  value: stats[i].value,
                  icon: stats[i].icon,
                  color: stats[i].color,
                  selected: status == stats[i].key,
                  onTap: () => onStatus(status == stats[i].key ? 'all' : stats[i].key),
                ),
              ),
            ],
          ]),
          const SizedBox(height: 16),
          // Segmentado: finalidade
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: context.imob.surface,
              borderRadius: BorderRadius.circular(context.imob.card(16)),
              border: Border.all(color: context.imob.border),
            ),
            child: Row(children: [
              for (final e in const {'all': 'Todos', ...kImobPurposes}.entries)
                Expanded(
                  child: GestureDetector(
                    onTap: () => onPurpose(e.key),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        color: purpose == e.key ? accent : Colors.transparent,
                        boxShadow: purpose == e.key ? [BoxShadow(color: accent.withValues(alpha: 0.35), blurRadius: 12)] : null,
                      ),
                      alignment: Alignment.center,
                      child: Text(e.value,
                          style: imobText(13.5,
                              weight: FontWeight.w800, color: purpose == e.key ? imobOn(accent) : context.imob.textSec)),
                    ),
                  ),
                ),
            ]),
          ),
          // Os cards acima já filtram por status; aqui só aparece o atalho para limpar.
          if (status != 'all' || showDragHint)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Row(children: [
                if (status != 'all')
                  GestureDetector(
                    onTap: () => onStatus('all'),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        color: accent.withValues(alpha: 0.18),
                        border: Border.all(color: accent),
                      ),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Text(kImobStatuses[status] ?? status,
                            style: imobText(12, weight: FontWeight.w800, color: accent)),
                        const SizedBox(width: 6),
                        Icon(Icons.close_rounded, size: 14, color: accent),
                      ]),
                    ),
                  ),
                const Spacer(),
                if (showDragHint)
                  Tooltip(
                    message: gridMode
                        ? 'Use o menu ••• › Mover para definir a ordem no site.'
                        : 'Arraste pelo ícone ≡ para definir a ordem no site.',
                    triggerMode: TooltipTriggerMode.tap,
                    showDuration: const Duration(seconds: 4),
                    child: Padding(
                      padding: EdgeInsets.all(8),
                      child: Icon(Icons.swap_vert_rounded, size: 20, color: context.imob.textSec),
                    ),
                  ),
              ]),
            ),
        ]),
      ),
    );
  }
}

class _Ring extends StatelessWidget {
  final double value;
  final Color color;
  final String label;
  const _Ring({required this.value, required this.color, required this.label});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 58,
        height: 58,
        child: Stack(alignment: Alignment.center, children: [
          SizedBox.expand(
            child: CircularProgressIndicator(
              value: value.clamp(0.0, 1.0),
              strokeWidth: 5,
              strokeCap: StrokeCap.round,
              backgroundColor: context.imob.text.withValues(alpha: 0.1),
              color: color,
            ),
          ),
          Column(mainAxisSize: MainAxisSize.min, children: [
            Text(label, style: imobText(12.5, weight: FontWeight.w900)),
          ]),
        ]),
      );
}

class _StatTile extends StatelessWidget {
  final String label;
  final int value;
  final IconData icon;
  final Color color;
  final bool selected;
  final VoidCallback onTap;
  const _StatTile({required this.label, required this.value, required this.icon, required this.color, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(context.imob.card(16)),
            color: selected ? color.withValues(alpha: 0.16) : context.imob.surface,
            border: Border.all(color: selected ? color : context.imob.border),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(height: 8),
            Text('$value', style: imobText(22, weight: FontWeight.w900).copyWith(height: 1)),
            const SizedBox(height: 3),
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: imobText(11, color: context.imob.textSec)),
          ]),
        ),
      );
}

class _PropertyCard extends StatelessWidget {
  final ImobProperty property;
  final Color accent;
  final int? dragIndex;
  final bool grid;
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;
  final VoidCallback onTap;
  final VoidCallback onFeatured;
  final VoidCallback onDelete;
  final VoidCallback onShare;
  final VoidCallback? onCopy;

  /// Compartilhar na Comunidade (só gestor); [inNetwork] muda o rótulo.
  final VoidCallback? onNetwork;
  final bool inNetwork;

  /// Aprovar ou recusar um imóvel pendente (só gestor).
  final ValueChanged<bool>? onApprove;

  const _PropertyCard({
    super.key,
    required this.property,
    required this.accent,
    required this.dragIndex,
    this.grid = false,
    this.onMoveUp,
    this.onMoveDown,
    required this.onTap,
    required this.onFeatured,
    required this.onDelete,
    required this.onShare,
    this.onNetwork,
    this.inNetwork = false,
    this.onApprove,
    required this.onCopy,
  });

  Widget _cover(ImobProperty p) => p.cover != null
      ? Image.network(
          p.cover!,
          fit: BoxFit.cover,
          cacheWidth: 900,
          filterQuality: FilterQuality.low,
          gaplessPlayback: true,
          errorBuilder: (_, _, _) => const _NoPhoto(),
        )
      : const _NoPhoto();

  @override
  Widget build(BuildContext context) {
    final p = property;
    final statusColor = switch (p.status) {
      'available' => const Color(0xFF10B981),
      'reserved' => const Color(0xFFF59E0B),
      'hidden' => context.imob.textSec,
      'sold' || 'rented' => const Color(0xFFA78BFA),
      _ => const Color(0xFFEF4444),
    };
    final specs = [
      if (p.areaM2 > 0) (Icons.square_foot_rounded, '${p.areaM2.toStringAsFixed(0)} m²'),
      if (p.bedrooms > 0) (Icons.bed_rounded, '${p.bedrooms}'),
      if (p.bathrooms > 0) (Icons.bathtub_outlined, '${p.bathrooms}'),
      if (p.parkingSpots > 0) (Icons.directions_car_rounded, '${p.parkingSpots}'),
    ];
    final closed = p.status == 'sold' || p.status == 'rented';

    return Container(
      margin: grid ? EdgeInsets.zero : const EdgeInsets.fromLTRB(16, 0, 16, 14),
      decoration: BoxDecoration(
        color: context.imob.surface,
        borderRadius: BorderRadius.circular(context.imob.card(22)),
        border: Border.all(color: p.featured ? const Color(0xFFFBBF24).withValues(alpha: 0.55) : context.imob.border),
        boxShadow: [
          BoxShadow(
            color: (p.featured ? const Color(0xFFFBBF24) : Colors.black).withValues(alpha: p.featured ? 0.12 : 0.35),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          // Foto com gradiente e selos
          AspectRatio(
            aspectRatio: 16 / 8.5,
            child: Stack(fit: StackFit.expand, children: [
              // Decodifica a foto no tamanho de exibição (não 2000px) e só aplica filtro quando fechado.
              if (closed)
                ColorFiltered(
                  colorFilter: const ColorFilter.matrix([0.6, 0.3, 0.1, 0, 0, 0.2, 0.7, 0.1, 0, 0, 0.2, 0.3, 0.5, 0, 0, 0, 0, 0, 1, 0]),
                  child: _cover(p),
                )
              else
                _cover(p),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: [0.35, 1],
                    colors: [Colors.transparent, Color(0xE6121826)],
                  ),
                ),
              ),
              Positioned(
                left: 12,
                top: 12,
                child: Row(children: [
                  _Pill(
                    color: statusColor,
                    dot: true,
                    label: kImobStatuses[p.status] ?? p.status,
                  ),
                  const SizedBox(width: 6),
                  _Pill(color: Colors.white, label: kImobPurposes[p.purpose] ?? '', subtle: true),
                  if (p.pendingApproval) ...[
                    const SizedBox(width: 6),
                    const _Pill(color: Color(0xFF60A5FA), dot: true, label: 'Em aprovação'),
                  ],
                ]),
              ),
              Positioned(
                right: 8,
                top: 8,
                child: Row(children: [
                  _RoundBtn(
                    tooltip: p.featured ? 'Remover destaque' : 'Destacar no site',
                    onTap: onFeatured,
                    child: Icon(p.featured ? Icons.star_rounded : Icons.star_outline_rounded,
                        size: 20, color: p.featured ? const Color(0xFFFBBF24) : Colors.white),
                  ),
                  const SizedBox(width: 6),
                  PopupMenuButton<String>(
                    color: context.imob.surfaceAlt,
                    padding: EdgeInsets.zero,
                    tooltip: 'Mais ações',
                    onSelected: (v) => switch (v) {
                      'edit' => onTap(),
                      'share' => onShare(),
                      'copy' => onCopy?.call(),
                      'network' => onNetwork?.call(),
                      'up' => onMoveUp?.call(),
                      'down' => onMoveDown?.call(),
                      'delete' => onDelete(),
                      'approve' => onApprove?.call(true),
                      'reject' => onApprove?.call(false),
                      _ => null,
                    },
                    itemBuilder: (_) => [
                      if (onApprove != null) const PopupMenuItem(value: 'approve', child: Text('Aprovar')),
                      if (onApprove != null) const PopupMenuItem(value: 'reject', child: Text('Recusar')),
                      const PopupMenuItem(value: 'edit', child: Text('Editar')),
                      const PopupMenuItem(value: 'share', child: Text('Enviar no WhatsApp')),
                      const PopupMenuItem(value: 'copy', child: Text('Copiar link')),
                      if (onNetwork != null)
                        PopupMenuItem(value: 'network', child: Text(inNetwork ? 'Comunidade ✓' : 'Compartilhar na Comunidade')),
                      if (onMoveUp != null) const PopupMenuItem(value: 'up', child: Text('Mover para antes')),
                      if (onMoveDown != null) const PopupMenuItem(value: 'down', child: Text('Mover para depois')),
                      const PopupMenuItem(value: 'delete', child: Text('Excluir')),
                    ],
                    child: const _RoundBtn(child: Icon(Icons.more_horiz_rounded, size: 20, color: Colors.white)),
                  ),
                ]),
              ),
              Positioned(
                left: 14,
                bottom: 10,
                right: 14,
                child: Text(
                  '${imobBrl(p.price)}${imobPricePeriod(p.purpose, p.seasonUnit)}',
                  // Sobre a foto escurecida: no claro o destaque é escurecido e não se lê, então vai branco.
                  style: imobText(24,
                          weight: FontWeight.w900,
                          color: Theme.of(context).brightness == Brightness.light ? Colors.white : accent)
                      .copyWith(
                    letterSpacing: -0.5,
                    shadows: const [Shadow(color: Colors.black54, blurRadius: 12)],
                  ),
                ),
              ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
            child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(p.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: imobText(15.5, weight: FontWeight.w800)),
                  if (p.location.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Row(children: [
                      Icon(Icons.place_rounded, size: 14, color: context.imob.textSec),
                      const SizedBox(width: 3),
                      Expanded(
                        child: Text(p.location, maxLines: 1, overflow: TextOverflow.ellipsis, style: imobText(12, color: context.imob.textSec)),
                      ),
                    ]),
                  ],
                  if (specs.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Wrap(spacing: 8, runSpacing: 6, children: [
                      for (final s in specs)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                          decoration: BoxDecoration(
                            color: context.imob.surfaceAlt,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            Icon(s.$1, size: 14, color: accent),
                            const SizedBox(width: 5),
                            Text(s.$2, style: imobText(12, weight: FontWeight.w700)),
                          ]),
                        ),
                    ]),
                  ],
                  if (p.leads30d + p.whatsapp30d > 0) ...[
                    const SizedBox(height: 8),
                    Row(children: [
                      const Icon(Icons.trending_up_rounded, size: 14, color: Color(0xFF10B981)),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          '30 dias: ${p.leads30d} ${p.leads30d == 1 ? 'contato' : 'contatos'} · ${p.whatsapp30d} no WhatsApp',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: imobText(11.5, color: context.imob.textSec),
                        ),
                      ),
                    ]),
                  ],
                ]),
              ),
              if (dragIndex != null)
                ReorderableDragStartListener(
                  index: dragIndex!,
                  child: Padding(
                    padding: EdgeInsets.all(10),
                    child: Icon(Icons.drag_indicator_rounded, color: context.imob.textSec),
                  ),
                ),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  final Color color;
  final String label;
  final bool dot;
  final bool subtle;
  const _Pill({required this.color, required this.label, this.dot = false, this.subtle = false});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withValues(alpha: subtle ? 0.25 : 0.6)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (dot) ...[
            Container(width: 7, height: 7, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
            const SizedBox(width: 6),
          ],
          Text(label, style: imobText(11, weight: FontWeight.w800, color: subtle ? Colors.white70 : color)),
        ]),
      );
}

class _RoundBtn extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final String? tooltip;
  const _RoundBtn({required this.child, this.onTap, this.tooltip});

  @override
  Widget build(BuildContext context) {
    final w = Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.55), shape: BoxShape.circle),
      child: Center(child: child),
    );
    if (onTap == null) return w;
    return Tooltip(message: tooltip ?? '', child: GestureDetector(onTap: onTap, child: w));
  }
}

class _NoPhoto extends StatelessWidget {
  const _NoPhoto();

  @override
  Widget build(BuildContext context) => Container(
        color: context.imob.surfaceAlt,
        child: Center(child: Icon(Icons.photo_outlined, color: context.imob.textSec)),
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
              textAlign: TextAlign.center, style: imobText(13, color: context.imob.textSec)),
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
