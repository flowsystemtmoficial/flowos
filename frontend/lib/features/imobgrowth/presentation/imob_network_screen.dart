import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:flow_os/features/imobgrowth/data/imob_network.dart';
import 'package:flow_os/features/imobgrowth/data/imobgrowth_repository.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_clients_screen.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_shell.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_image.dart';

String _percent(double v) => v == v.roundToDouble() ? '${v.toInt()}%' : '${v.toStringAsFixed(1).replaceAll('.', ',')}%';

/// Liga, ajusta ou desliga o compartilhamento de um imóvel na Comunidade.
Future<void> showImobShareDialog(BuildContext context, WidgetRef ref, ImobProperty property) async {
  final Map<String, double> shares;
  try {
    shares = await ref.read(imobMySharesProvider.future);
  } catch (e) {
    if (context.mounted) imobSnack(context, '$e'.replaceFirst('Exception: ', ''), error: true);
    return;
  }
  if (!context.mounted) return;
  final shared = shares.containsKey(property.id);
  final current = shares[property.id] ?? 0;
  final percent = TextEditingController(text: current > 0 ? _percent(current).replaceAll('%', '') : '');

  final action = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: context.imob.surface,
      title: Text('Comunidade', style: imobText(18, weight: FontWeight.w800)),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(
          'Outras imobiliárias da plataforma verão fotos, preço, bairro, cidade, descrição, seu CRECI e '
          'WhatsApp. Endereço e proprietário não aparecem. A parceria é combinada direto entre vocês.',
          style: imobText(13, color: context.imob.textSec),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: percent,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          style: imobText(14),
          decoration: imobInput(context, 'Parceria oferecida (opcional)', suffix: '%'),
        ),
      ]),
      actions: [
        if (shared) TextButton(onPressed: () => Navigator.pop(ctx, 'remove'), child: const Text('Deixar de compartilhar')),
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
        FilledButton(onPressed: () => Navigator.pop(ctx, 'share'), child: Text(shared ? 'Salvar' : 'Compartilhar')),
      ],
    ),
  );
  final value = percent.text.trim();
  if (action == null || !context.mounted) return;
  try {
    await ref
        .read(imobNetworkRepositoryProvider)
        .setShare(property.id, shared: action == 'share', commissionPercent: action == 'share' ? value : null);
    if (!context.mounted) return;
    ref.invalidate(imobMySharesProvider);
    imobSnack(context, action == 'share' ? 'Imóvel na Comunidade.' : 'Imóvel retirado da Comunidade.');
  } catch (e) {
    if (context.mounted) imobSnack(context, '$e'.replaceFirst('Exception: ', ''), error: true);
  }
}

/// Imóveis que outras imobiliárias compartilharam, e os que este cliente compartilha.
class ImobNetworkScreen extends ConsumerStatefulWidget {
  const ImobNetworkScreen({super.key});

  @override
  ConsumerState<ImobNetworkScreen> createState() => _ImobNetworkScreenState();
}

class _ImobNetworkScreenState extends ConsumerState<ImobNetworkScreen> {
  String _purpose = 'all';
  String _city = '';
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final accent = imobAccent(ref);
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: ImobCentered(
          maxWidth: 1100,
          child: Column(children: [
            const ImobHeader(eyebrow: 'Parcerias', title: 'Comunidade'),
            TabBar(
              labelColor: accent,
              unselectedLabelColor: context.imob.textSec,
              indicatorColor: accent,
              tabs: const [Tab(text: 'Rede'), Tab(text: 'Meus compartilhados')],
            ),
            Expanded(child: TabBarView(children: [_network(accent), _mine(accent)])),
          ]),
        ),
      ),
    );
  }

  Widget _message(String text) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(text, textAlign: TextAlign.center, style: imobText(14, color: context.imob.textSec)),
        ),
      );

  Widget _network(Color accent) => ref.watch(imobNetworkProvider).when(
        loading: () => Center(child: CircularProgressIndicator(color: accent)),
        error: (e, _) => ImobError(e, onRetry: () => ref.invalidate(imobNetworkProvider)),
        data: (all) {
          final cities = {for (final p in all) if (p.city.isNotEmpty) p.city}.toList()..sort();
          final q = _query.trim().toLowerCase();
          final list = all
              .where((p) =>
                  (_purpose == 'all' || p.purpose == _purpose) &&
                  (_city.isEmpty || p.city == _city) &&
                  (q.isEmpty || [p.title, p.neighborhood, p.tenantName].any((v) => v.toLowerCase().contains(q))))
              .toList();
          return ListView(padding: const EdgeInsets.all(16), children: [
            Wrap(spacing: 10, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
              SizedBox(
                width: 280,
                child: TextFormField(
                  initialValue: _query,
                  style: imobText(14),
                  decoration: imobInput(context, 'Buscar imóvel, bairro ou imobiliária'),
                  onChanged: (v) => setState(() => _query = v),
                ),
              ),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'all', label: Text('Todos')),
                  ButtonSegment(value: 'sale', label: Text('Venda')),
                  ButtonSegment(value: 'rent', label: Text('Locação')),
                  ButtonSegment(value: 'season', label: Text('Temporada')),
                ],
                selected: {_purpose},
                onSelectionChanged: (s) => setState(() => _purpose = s.first),
              ),
              if (cities.length > 1)
                SizedBox(
                  width: 220,
                  child: DropdownButtonFormField<String>(
                    initialValue: cities.contains(_city) ? _city : '',
                    isExpanded: true,
                    dropdownColor: context.imob.surfaceAlt,
                    style: imobText(14, color: context.imob.text),
                    decoration: imobInput(context, 'Cidade'),
                    items: [
                      const DropdownMenuItem(value: '', child: Text('Todas')),
                      for (final c in cities) DropdownMenuItem(value: c, child: Text(c)),
                    ],
                    onChanged: (v) => setState(() => _city = v ?? ''),
                  ),
                ),
            ]),
            const SizedBox(height: 14),
            if (list.isEmpty)
              _message(all.isEmpty ? 'Ainda não há imóveis compartilhados por outras imobiliárias.' : 'Nenhum imóvel com esses filtros.'),
            LayoutBuilder(builder: (context, box) {
              final columns = box.maxWidth >= 900 ? 3 : (box.maxWidth >= 600 ? 2 : 1);
              final width = (box.maxWidth - 12 * (columns - 1)) / columns;
              return Wrap(spacing: 12, runSpacing: 12, children: [
                for (final p in list) SizedBox(width: width, child: _card(p, accent)),
              ]);
            }),
          ]);
        },
      );

  Widget _photo(String? url, double height) => url == null
      ? Container(height: height, color: context.imob.surfaceAlt, child: Icon(Icons.home_outlined, color: context.imob.textSec))
      : ImobImage(url,
          height: height,
          width: double.infinity,
          cacheWidth: 1000,
          fallback: Container(height: height, color: context.imob.surfaceAlt));

  String _price(ImobNetworkProperty p) => '${imobBrl(p.price)}${imobPricePeriod(p.purpose, p.seasonUnit)}';

  String _features(ImobNetworkProperty p) => [
        if (p.bedrooms > 0) '${p.bedrooms} quarto${p.bedrooms == 1 ? '' : 's'}',
        if (p.suites > 0) '${p.suites} suíte${p.suites == 1 ? '' : 's'}',
        if (p.bathrooms > 0) '${p.bathrooms} banheiro${p.bathrooms == 1 ? '' : 's'}',
        if (p.parkingSpots > 0) '${p.parkingSpots} vaga${p.parkingSpots == 1 ? '' : 's'}',
        if (p.areaM2 > 0) '${p.areaM2.round()} m²',
      ].join(' · ');

  void _talk(ImobNetworkProperty p) => imobOpenWhatsApp(
      p.whatsapp, 'Olá! Vi na Comunidade o imóvel "${p.title}" (${_price(p)}). Podemos fazer parceria?');

  Widget _card(ImobNetworkProperty p, Color accent) => Material(
        color: context.imob.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(context.imob.card(18)),
          side: BorderSide(color: context.imob.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _details(p),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _photo(p.photoUrls.firstOrNull, 170),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(_price(p), style: imobText(18, weight: FontWeight.w900)),
                const SizedBox(height: 2),
                Text(p.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: imobText(13.5, weight: FontWeight.w700)),
                Text(p.location, maxLines: 1, overflow: TextOverflow.ellipsis, style: imobText(12, color: context.imob.textSec)),
                const SizedBox(height: 6),
                Text(_features(p), maxLines: 1, overflow: TextOverflow.ellipsis, style: imobText(12, color: context.imob.textSec)),
                const SizedBox(height: 8),
                Text(
                  [p.tenantName, if (p.creci.isNotEmpty) 'CRECI ${p.creci}'].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: imobText(12, weight: FontWeight.w700),
                ),
                if (p.commissionPercent > 0)
                  Text('Parceria: ${_percent(p.commissionPercent)}',
                      style: imobText(12, weight: FontWeight.w700, color: context.imob.success)),
                if (p.whatsapp.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () => _talk(p),
                    icon: const Icon(Icons.chat_rounded, size: 18),
                    label: const Text('Chamar no WhatsApp'),
                  ),
                ],
              ]),
            ),
          ]),
        ),
      );

  void _details(ImobNetworkProperty p) => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: context.imob.surface,
        builder: (ctx) => DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.85,
          maxChildSize: 0.95,
          builder: (_, controller) => ListView(controller: controller, padding: const EdgeInsets.all(16), children: [
            if (p.photoUrls.isNotEmpty)
              SizedBox(
                height: 240,
                child: PageView(children: [
                  for (final url in p.photoUrls)
                    ClipRRect(borderRadius: BorderRadius.circular(14), child: _photo(url, 240)),
                ]),
              ),
            const SizedBox(height: 14),
            Text(_price(p), style: imobText(22, weight: FontWeight.w900)),
            Text(p.title, style: imobText(16, weight: FontWeight.w800)),
            Text(p.location, style: imobText(13, color: context.imob.textSec)),
            const SizedBox(height: 8),
            Text(_features(p), style: imobText(13)),
            if (p.description.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(p.description, style: imobText(13, color: context.imob.textSec)),
            ],
            const SizedBox(height: 16),
            if (p.whatsapp.isNotEmpty)
              FilledButton.icon(
                onPressed: () => _talk(p),
                icon: const Icon(Icons.chat_rounded, size: 18),
                label: Text('Falar com ${p.tenantName}'),
              ),
          ]),
        ),
      );

  Widget _mine(Color accent) {
    final sharesAsync = ref.watch(imobMySharesProvider);
    final properties = ref.watch(imobPropertiesProvider).valueOrNull ?? const <ImobProperty>[];
    final isManager = ref.watch(imobMyTenantProvider).valueOrNull?.isManager ?? false;
    return sharesAsync.when(
      loading: () => Center(child: CircularProgressIndicator(color: accent)),
      error: (e, _) => ImobError(e, onRetry: () => ref.invalidate(imobMySharesProvider)),
      data: (shares) {
        final mine = properties.where((p) => shares.containsKey(p.id)).toList();
        if (mine.isEmpty) {
          return _message('Nenhum imóvel compartilhado.\n'
              '${isManager ? 'Em Imóveis, abra o menu do imóvel e toque em "Compartilhar na Comunidade".' : 'O gestor escolhe o que compartilhar.'}');
        }
        return ListView(padding: const EdgeInsets.all(16), children: [
          for (final p in mine)
            Card(
              color: context.imob.surface,
              child: ListTile(
                title: Text(p.title, style: imobText(14, weight: FontWeight.w700)),
                subtitle: Text(
                  [
                    imobBrl(p.price),
                    if ((shares[p.id] ?? 0) > 0) 'parceria ${_percent(shares[p.id]!)}',
                    if (p.status != 'available') 'oculto na rede (não está disponível)',
                  ].join(' · '),
                  style: imobText(12, color: context.imob.textSec),
                ),
                trailing: isManager ? const Icon(Icons.edit_outlined) : null,
                onTap: isManager ? () => showImobShareDialog(context, ref, p) : null,
              ),
            ),
        ]);
      },
    );
  }
}
