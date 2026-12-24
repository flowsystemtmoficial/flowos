import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:flow_os/features/imobgrowth/data/imobgrowth_repository.dart';
import '../data/business_layers.dart';
import 'alinhamento_theme.dart';
import 'business_widgets.dart' show brl;
import 'triforce_imobgrowth_niche_common.dart';
import 'package:flow_os/core/widgets/flow_error_view.dart';

const _kBlue = Color(0xFF38BDF8);

/// Intervalo da atualização automática da base e da memória.
const _kRefresh = Duration(seconds: 30);

const _statusLabels = {
  'available': 'Disponível',
  'reserved': 'Reservado',
  'sold': 'Vendido',
  'rented': 'Alugado',
  'hidden': 'Oculto',
};
const _purposeLabels = {'sale': 'Venda', 'rent': 'Aluguel'};
const _typeLabels = {
  'apartment': 'Apartamento',
  'house': 'Casa',
  'condo_house': 'Casa em condomínio',
  'land': 'Terreno',
  'commercial': 'Comercial',
  'farm': 'Sítio/Fazenda',
  'studio': 'Studio',
  'other': 'Outro',
};

String _fmtDate(String iso) {
  final d = DateTime.tryParse(iso)?.toLocal();
  if (d == null) return '';
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(d.day)}/${two(d.month)}/${d.year}';
}

/// Texto do resumo do mercado (também é o conteúdo salvo como memória).
String imobMarketSummaryText(ImobMarketSummary s) {
  final t = s.totals;
  final b = StringBuffer()
    ..writeln('Base de imóveis do ImobGrowth em ${_fmtDate(s.generatedAt)}.')
    ..writeln('${s.total} imóveis de ${t['tenants'] ?? 0} cliente(s); ${t['available'] ?? 0} disponíveis.')
    ..writeln('Parados há mais de 90 dias: ${t['stale'] ?? 0}. Sem foto: ${t['noPhoto'] ?? 0}. Sem preço: ${t['noPrice'] ?? 0}.');
  if (s.byPurpose.isNotEmpty) {
    b.writeln('Finalidade: ${s.byPurpose.entries.map((e) => '${_purposeLabels[e.key] ?? e.key} ${e.value}').join(', ')}.');
  }
  if (s.byType.isNotEmpty) {
    b.writeln('Tipos: ${s.byType.entries.map((e) => '${_typeLabels[e.key] ?? e.key} ${e.value}').join(', ')}.');
  }
  if (s.topNeighborhoods.isNotEmpty) {
    b.writeln('Bairros com mais oferta (disponíveis):');
    for (final h in s.topNeighborhoods) {
      final m2 = (h['avgPriceM2'] as num?)?.toDouble() ?? 0;
      b.writeln('- ${h['neighborhood']}${(h['city'] ?? '').toString().isEmpty ? '' : ' (${h['city']})'}, '
          '${_purposeLabels[h['purpose']] ?? h['purpose']}: ${h['n']} imóveis, '
          'preço médio ${brl((h['avgPrice'] as num?)?.toDouble() ?? 0)}'
          '${m2 > 0 ? ', ${brl(m2)}/m²' : ''}');
    }
  }
  return b.toString().trim();
}

/// Resumo do mercado calculado sobre a base viva. Atualiza sozinho e grava a memória automaticamente.
class ImobMemorySummary extends ConsumerStatefulWidget {
  /// Chamado quando o resumo mudou; o pai grava (ou atualiza) o item de memória automático.
  final Future<void> Function(BizLayerItem memory) onAutoSave;
  const ImobMemorySummary({super.key, required this.onAutoSave});

  @override
  ConsumerState<ImobMemorySummary> createState() => _MemoryState();
}

class _MemoryState extends ConsumerState<ImobMemorySummary> {
  Timer? _timer;
  String? _lastHash;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(_kRefresh, (_) {
      if (mounted && ModalRoute.of(context)?.isCurrent != false) ref.invalidate(imobMarketSummaryProvider);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _autoSave(ImobMarketSummary s) {
    var body = imobMarketSummaryText(s);
    // O servidor aceita até 8000 caracteres em 'conteudo'.
    if (body.length > 8000) body = '${body.substring(0, 7990)}\n…';
    // O hash ignora a primeira linha (data), para só gravar quando os números mudam.
    final hash = body.split('\n').skip(1).join('\n');
    if (hash == _lastHash) return;
    _lastHash = hash;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      widget.onAutoSave(BizLayerItem(
        type: 'memoria',
        name: 'Base de imóveis (automático)',
        description: 'Atualizado automaticamente a cada mudança na base de imóveis.',
        status: 'ativo',
        attrs: {
          'origem': 'Resumo do mercado',
          'conteudo': body,
          'evidencia': 'Base viva de imóveis (ig_properties), ${s.total} registros em ${_fmtDate(s.generatedAt)}',
          'onde': 'Triforce › ImobGrowth › Dados',
          kImobAutoMemoryKey: '1',
          'hash': hash.hashCode.toString(),
        },
      ));
    });
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(imobMarketSummaryProvider);
    final s = async.valueOrNull;
    if (s != null && s.total > 0) _autoSave(s);
    return ImobSection(
      title: 'Memória do mercado',
      subtitle: s == null
          ? 'Resumo calculado sobre todos os imóveis da base'
          : 'Atualiza sozinho a cada 30 s · salvo automaticamente na memória · ${_fmtDate(s.generatedAt)}',
      icon: Icons.psychology_alt_outlined,
      color: _kBlue,
      onEdit: () => ref.invalidate(imobMarketSummaryProvider),
      child: s == null
          ? (async.hasError
              ? FlowErrorView(error: async.error!, onRetry: () => ref.invalidate(imobMarketSummaryProvider), compact: true)
              : const Padding(padding: EdgeInsets.all(8), child: LinearProgressIndicator()))
          : s.total == 0
              ? const ImobEmptyHint('Ainda não há imóveis cadastrados pelos clientes.')
              : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    _Stat('Imóveis', '${s.total}'),
                    _Stat('Disponíveis', '${s.totals['available'] ?? 0}'),
                    _Stat('Clientes', '${s.totals['tenants'] ?? 0}'),
                    _Stat('Parados +90d', '${s.totals['stale'] ?? 0}'),
                    _Stat('Sem foto', '${s.totals['noPhoto'] ?? 0}'),
                    _Stat('Sem preço', '${s.totals['noPrice'] ?? 0}'),
                  ]),
                  const SizedBox(height: 12),
                  if (s.topNeighborhoods.isNotEmpty) ...[
                    Text('Bairros com mais oferta', style: alnText(12.5, weight: FontWeight.w800)),
                    const SizedBox(height: 6),
                    for (final h in s.topNeighborhoods.take(6))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(
                          '${h['neighborhood']} · ${_purposeLabels[h['purpose']] ?? h['purpose']} · ${h['n']} imóveis · '
                          'médio ${brl((h['avgPrice'] as num?)?.toDouble() ?? 0)}',
                          style: alnText(12, color: kAlnTextSec),
                        ),
                      ),
                  ],
                ]),
    );
  }
}

/// Chave que marca o item de memória mantido automaticamente (um só, atualizado no lugar).
const kImobAutoMemoryKey = 'auto';

class _Stat extends StatelessWidget {
  final String label, value;
  const _Stat(this.label, this.value);

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFF0B0D13),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: kAlnBorder),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text(value, style: alnText(16, weight: FontWeight.w800, color: _kBlue)),
          Text(label, style: alnText(11, color: kAlnTextSec)),
        ]),
      );
}

/// Todos os imóveis de todos os clientes, com filtros e paginação.
class ImobPropertyBase extends ConsumerStatefulWidget {
  const ImobPropertyBase({super.key});

  @override
  ConsumerState<ImobPropertyBase> createState() => _BaseState();
}

class _BaseState extends ConsumerState<ImobPropertyBase> {
  static const _page = 50;
  final _search = TextEditingController();
  String? _tenant, _status, _purpose, _type;
  List<ImobPropertyRow> _items = [];
  int _total = 0;
  bool _loading = true;
  String? _error;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(_kRefresh, (_) {
      if (mounted && !_loading && ModalRoute.of(context)?.isCurrent != false) _load(silent: true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _search.dispose();
    super.dispose();
  }

  /// [silent]: atualização automática; recarrega o que já está na tela sem piscar.
  Future<void> _load({bool more = false, bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final page = await ref.read(imobGrowthRepositoryProvider).adminListAllProperties(
            tenantSlug: _tenant,
            status: _status,
            purpose: _purpose,
            propertyType: _type,
            search: _search.text,
            limit: silent ? _items.length.clamp(_page, 500) : _page,
            offset: more ? _items.length : 0,
          );
      if (!mounted) return;
      setState(() {
        _items = more ? [..._items, ...page.items] : page.items;
        _total = page.total;
      });
    } catch (e) {
      if (mounted && !silent) setState(() => _error = '$e'.replaceFirst('Exception: ', ''));
    } finally {
      if (mounted && !silent) setState(() => _loading = false);
    }
  }

  Widget _drop(String label, String? value, Map<String, String> options, ValueChanged<String?> onChanged) =>
      SizedBox(
        width: 170,
        child: DropdownButtonFormField<String?>(
          initialValue: value,
          isExpanded: true,
          decoration: InputDecoration(labelText: label, isDense: true),
          items: [
            const DropdownMenuItem(value: null, child: Text('Todos')),
            for (final e in options.entries) DropdownMenuItem(value: e.key, child: Text(e.value, overflow: TextOverflow.ellipsis)),
          ],
          onChanged: (v) {
            onChanged(v);
            _load();
          },
        ),
      );

  @override
  Widget build(BuildContext context) {
    final tenants = ref.watch(imobAdminTenantsProvider).valueOrNull ?? const <ImobTenant>[];
    return ImobSection(
      title: 'Base de imóveis ($_total)',
      subtitle: 'Todos os imóveis cadastrados pelos clientes do ImobGrowth',
      icon: Icons.apartment_rounded,
      color: _kBlue,
      onEdit: _loading ? null : _load,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
          SizedBox(
            width: 220,
            child: TextField(
              controller: _search,
              decoration: const InputDecoration(labelText: 'Buscar', isDense: true, prefixIcon: Icon(Icons.search, size: 18)),
              onSubmitted: (_) => _load(),
            ),
          ),
          _drop('Cliente', _tenant, {for (final t in tenants) t.slug: t.name}, (v) => _tenant = v),
          _drop('Status', _status, _statusLabels, (v) => _status = v),
          _drop('Finalidade', _purpose, _purposeLabels, (v) => _purpose = v),
          _drop('Tipo', _type, _typeLabels, (v) => _type = v),
        ]),
        const SizedBox(height: 10),
        if (_error != null) FlowErrorView(error: _error!, onRetry: _load, compact: true),
        if (_items.isEmpty && !_loading && _error == null) const ImobEmptyHint('Nenhum imóvel encontrado.'),
        for (final r in _items) _Row(row: r),
        if (_loading) const Padding(padding: EdgeInsets.all(8), child: LinearProgressIndicator()),
        if (!_loading && _items.length < _total)
          TextButton(onPressed: () => _load(more: true), child: Text('Carregar mais (${_total - _items.length})')),
      ]),
    );
  }
}

class _Row extends StatelessWidget {
  final ImobPropertyRow row;
  const _Row({required this.row});

  @override
  Widget build(BuildContext context) {
    final p = row.property;
    final cover = p.cover;
    final meta = [
      _purposeLabels[p.purpose] ?? p.purpose,
      _typeLabels[p.propertyType] ?? p.propertyType,
      if (p.areaM2 > 0) '${p.areaM2.toStringAsFixed(0)} m²',
      if (p.bedrooms > 0) '${p.bedrooms} quartos',
    ].join(' · ');
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => showDialog<void>(context: context, builder: (_) => _Detail(row: row)),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: const Color(0xFF0B0D13),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: kAlnBorder),
        ),
        child: Row(children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              width: 56,
              height: 56,
              child: cover == null
                  ? const ColoredBox(color: Color(0xFF1B1F2A), child: Icon(Icons.image_not_supported_outlined, size: 20))
                  : Image.network(cover, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const ColoredBox(color: Color(0xFF1B1F2A))),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: alnText(13.5, weight: FontWeight.w700)),
              Text('${row.tenantName} · ${p.location.isEmpty ? 'Sem localização' : p.location}',
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: alnText(11.5, color: kAlnTextSec)),
              Text(meta, maxLines: 1, overflow: TextOverflow.ellipsis, style: alnText(11.5, color: kAlnTextSec)),
            ]),
          ),
          const SizedBox(width: 8),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(p.price > 0 ? brl(p.price) : 'Sem preço', style: alnText(13, weight: FontWeight.w800, color: _kBlue)),
            Text(_statusLabels[p.status] ?? p.status, style: alnText(11, color: kAlnTextSec)),
            if (row.leadCount > 0) Text('${row.leadCount} lead(s)', style: alnText(11, color: kAlnTextSec)),
          ]),
        ]),
      ),
    );
  }
}

class _Detail extends StatelessWidget {
  final ImobPropertyRow row;
  const _Detail({required this.row});

  @override
  Widget build(BuildContext context) {
    final p = row.property;
    String v(Object? x) => (x == null || '$x'.isEmpty || '$x' == '0') ? '—' : '$x';
    return AlertDialog(
      backgroundColor: kAlnSurface,
      title: Text(p.title, style: alnText(16, weight: FontWeight.w800)),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            ImobQa('Cliente', row.tenantName),
            ImobQa('Status', _statusLabels[p.status] ?? p.status),
            ImobQa('Finalidade', _purposeLabels[p.purpose] ?? p.purpose),
            ImobQa('Tipo', _typeLabels[p.propertyType] ?? p.propertyType),
            ImobQa('Preço', p.price > 0 ? brl(p.price) : '—'),
            ImobQa('Condomínio / IPTU', '${p.condoFee > 0 ? brl(p.condoFee) : '—'} / ${p.iptu > 0 ? brl(p.iptu) : '—'}'),
            ImobQa('Área', p.areaM2 > 0 ? '${p.areaM2.toStringAsFixed(0)} m²' : '—'),
            ImobQa('Quartos / suítes / banheiros / vagas',
                '${v(p.bedrooms)} / ${v(p.suites)} / ${v(p.bathrooms)} / ${v(p.parkingSpots)}'),
            ImobQa('Endereço', [p.address, p.neighborhood, p.city, p.state].whereType<String>().where((e) => e.isNotEmpty).join(', ')),
            ImobQa('Fotos', '${p.photoUrls.length}'),
            ImobQa('Leads', '${row.leadCount}'),
            ImobQa('Descrição', p.description ?? ''),
          ]),
        ),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Fechar'))],
    );
  }
}
