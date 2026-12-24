import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

import '../../../core/network/convex_client.dart';
import '../data/business_market.dart';
import '../data/company_map.dart';
import '../data/imob_market_map.dart';
import '../data/infra_competitors.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';
import 'imob_ai_io_dialogs.dart';
import '../data/imob_screen_export.dart';
import 'imob_export_button.dart';
import 'infra_competitor_detail.dart';
import 'infra_image_clipboard.dart';
import 'infra_workspace_config.dart';
import 'triforce_imobgrowth_niche_common.dart';
import 'package:flow_os/core/widgets/flow_error_view.dart';

const _kGood = Color(0xFF34D399);
const _kBad = Color(0xFFF87171);
const _kAmber = Color(0xFFF59E0B);

/// `details` de um mercado, que chega como mapa ou como texto JSON.
Map<String, dynamic> marketDetails(CompanyRow market) {
  final raw = market['details'];
  if (raw is String) {
    try {
      return companyRow(jsonDecode(raw));
    } on FormatException {
      return {};
    }
  }
  return companyRow(raw);
}

/// Triforce › Operação › Infraestruturas de IA › (infra) › Concorrentes.
///
/// Mapeamento completo dos concorrentes: preenchido por IA (prompt + importação) e à mão,
/// com prints dos sites e matriz de funcionalidades. Fica no `details` do mercado da infra.
class InfraCompetitorsScreen extends ConsumerStatefulWidget {
  const InfraCompetitorsScreen({super.key});

  @override
  ConsumerState<InfraCompetitorsScreen> createState() => _CompetitorsState();
}

class _CompetitorsState extends ConsumerState<InfraCompetitorsScreen> {
  String? _selected;
  /// Filtro dos cards: null = todos, true = mapeados, false = pendentes.
  bool? _filter;
  int _pending = 0;
  Future<void> _queue = Future.value();
  late final void Function() _stopPaste;

  bool get _busy => _pending > 0;

  @override
  void initState() {
    super.initState();
    _stopPaste = listenPastedImages((images) {
      // Só com a ficha aberta e sem diálogo por cima.
      final name = _selected;
      if (!mounted || name == null || !(ModalRoute.of(context)?.isCurrent ?? false)) return;
      _addImages(name, images);
    });
  }

  @override
  void dispose() {
    _stopPaste();
    super.dispose();
  }

  void _snack(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: error ? const Color(0xFFB91C1C) : const Color(0xFF065F46),
    ));
  }

  static String _message(Object e) => '$e'.replaceFirst('Exception: ', '');

  static String _today() {
    final d = DateTime.now();
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  }

  /// Aplica [change] sobre a versão mais recente do mapa e salva. As gravações entram em fila
  /// para uma não sobrescrever a outra (cada uma precisa da `revision` deixada pela anterior).
  Future<bool> _mutate(CompetitorMap Function(CompetitorMap) change, {String? ok}) {
    final done = Completer<bool>();
    setState(() => _pending++);
    _queue = _queue.then((_) async {
      var saved = false;
      try {
        await _apply(change);
        saved = true;
        if (ok != null) _snack(ok);
      } catch (e) {
        _snack(_message(e), error: true);
      } finally {
        if (mounted) setState(() => _pending--);
        done.complete(saved);
      }
    });
    return done.future;
  }

  Future<void> _apply(CompetitorMap Function(CompetitorMap) change) async {
    for (var attempt = 0;; attempt++) {
      final ws = await ref.read(imobGrowthWorkspaceProvider.future);
      final data = await ref.read(businessMarketsProvider.future);
      final market = companyRows(data['markets']).where((m) => '${m['id']}' == ws.marketId).firstOrNull;
      if (market == null) throw Exception('Mercado da infra não encontrado. Recarregue a página.');
      final details = marketDetails(market);
      final next = change(CompetitorMap.fromDetails(details)).copyWith(atualizadoEm: _today());
      try {
        await ref.read(marketRepositoryProvider).save({
          'id': market['id'],
          'revision': market['revision'] ?? 0,
          'name': market['name'],
          'status': market['status'] ?? 'ativo',
          'details': {...details, ...next.toDetailsFields()},
        });
      } catch (e) {
        // Outra sessão gravou antes: relê e aplica a mesma mudança de novo, uma vez.
        if (attempt > 0 || !'$e'.contains('mudou')) rethrow;
        ref.invalidate(businessMarketsProvider);
        continue;
      }
      ref.invalidate(businessMarketsProvider);
      await ref.read(businessMarketsProvider.future);
      return;
    }
  }

  Future<bool> _updateCompetitor(String name, Competitor Function(Competitor) change) => _mutate((map) => map.copyWith(
        concorrentes: [
          for (final c in map.concorrentes) c.nome.toLowerCase() == name.toLowerCase() ? change(c) : c,
        ],
      ));

  Future<void> _addImages(String name, List<(Uint8List, String)> images) async {
    final client = ref.read(convexClientProvider);
    final ids = <CompetitorImage>[];
    setState(() => _pending++);
    try {
      for (final (bytes, mime) in images) {
        if (bytes.isEmpty) continue;
        final response = await http.post(
          Uri.parse('${client.url}/api/convex_upload'),
          headers: {'Content-Type': mime},
          body: bytes,
        );
        final id = response.statusCode == 200 ? '${jsonDecode(response.body)['storageId'] ?? ''}' : '';
        if (id.isEmpty) throw Exception('Falha ao enviar a imagem (HTTP ${response.statusCode}).');
        ids.add(CompetitorImage(id: id));
      }
    } catch (e) {
      _snack(_message(e), error: true);
    } finally {
      if (mounted) setState(() => _pending--);
    }
    if (ids.isEmpty || !mounted) return;
    await _updateCompetitor(name, (c) => c.copyWith(images: [...c.images, ...ids]));
  }

  Future<void> _pickImages(String name) async {
    final files = await ImagePicker().pickMultiImage();
    if (files.isEmpty || !mounted) return;
    final images = <(Uint8List, String)>[];
    for (final file in files) {
      final ext = file.name.split('.').last.toLowerCase();
      final mime = switch (ext) { 'png' => 'image/png', 'webp' => 'image/webp', 'gif' => 'image/gif', _ => 'image/jpeg' };
      images.add((await file.readAsBytes(), mime));
    }
    if (mounted) await _addImages(name, images);
  }

  Future<void> _add(CompetitorMap map) async {
    final r = await showImobFieldsDialog(context, title: 'Novo concorrente', fields: const [
      ('Nome', '', false),
      ('Site', '', false),
    ]);
    if (r == null || r[0].isEmpty || !mounted) return;
    if (map.byName(r[0]) != null) {
      setState(() => _selected = map.byName(r[0])!.nome);
      _snack('Esse concorrente já estava cadastrado.');
      return;
    }
    final saved = await _mutate((m) => m.copyWith(concorrentes: [...m.concorrentes, Competitor(nome: r[0], site: r[1])]));
    if (saved && mounted) setState(() => _selected = r[0]);
  }

  Future<void> _showPrompt(CompetitorMap map) {
    final cfg = InfraWorkspaceScope.of(context);
    return showImobPrompt(
      context,
      title: 'Prompt do mapeamento de concorrentes',
      onImport: _busy ? null : _import,
      prompt: buildCompetitorsPrompt(
        infraName: cfg.label,
        sector: cfg.sector,
        known: [for (final c in map.concorrentes) c.nome],
      ),
    );
  }

  Future<void> _import() async {
    final result = await showImobImport<CompetitorMap>(
      context,
      title: 'Importar concorrentes da IA',
      parse: CompetitorMap.fromAiText,
      counts: (m) => m.counts,
    );
    if (result == null || !mounted) return;
    final (incoming, replace) = result;
    await _mutate((m) => m.merge(incoming, replace: replace), ok: 'Concorrentes importados.');
  }

  Future<void> _addFeature() async {
    final r = await showImobFieldsDialog(context, title: 'Funcionalidades para comparar', fields: const [
      ('Uma por linha', '', true),
    ]);
    if (r == null || !mounted) return;
    final names = imobLines(r[0]);
    if (names.isEmpty) return;
    await _mutate((m) => m.merge(CompetitorMap(funcionalidades: [for (final n in names) CompetitorFeature(nome: n)])));
  }

  static String _nextState(String current) {
    final keys = kFeatureStates.keys.toList();
    return keys[(keys.indexOf(current) + 1) % keys.length];
  }

  void _cycleOurs(String feature) => _mutate((m) => m.copyWith(funcionalidades: [
        for (final f in m.funcionalidades)
          f.nome == feature ? CompetitorFeature(nome: f.nome, nos: _nextState(f.nos)) : f,
      ]));

  void _cycleTheirs(String competitor, String feature) => _updateCompetitor(competitor, (c) {
        final key = feature.toLowerCase();
        return c.copyWith(funcionalidades: {...c.funcionalidades, key: _nextState(c.funcionalidades[key] ?? '')});
      });

  void _removeFeature(String feature) => _mutate((m) => m.copyWith(
        funcionalidades: [for (final f in m.funcionalidades) if (f.nome != feature) f],
      ));

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(businessMarketsProvider);
    final market = watchImobGrowthMarket(ref);
    final cfg = InfraWorkspaceScope.of(context);
    final client = ref.watch(convexClientProvider);
    final map = market == null ? const CompetitorMap() : CompetitorMap.fromDetails(marketDetails(market));
    final current = _selected == null ? null : map.byName(_selected!);

    return PopScope(
      canPop: current == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _selected = null);
      },
      child: AlnScaffold(
        navIndex: AlnBottomNav.infraIa,
        backgroundColor: kAlnBackground,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          surfaceTintColor: Colors.transparent,
          leading: current == null
              ? null
              : IconButton(
                  tooltip: 'Voltar à lista',
                  icon: const Icon(Icons.arrow_back_rounded),
                  onPressed: () => setState(() => _selected = null),
                ),
          title: Row(children: [
            Icon(Icons.groups_2_rounded, color: cfg.accent),
            const SizedBox(width: 10),
            Flexible(
              child: Text('${cfg.label} · ${current?.nome ?? 'Concorrentes'}',
                  overflow: TextOverflow.ellipsis, style: alnText(18, weight: FontWeight.w800)),
            ),
            if (_busy) ...[
              const SizedBox(width: 12),
              const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
            ],
          ]),
        ),
        body: async.when(
          skipLoadingOnRefresh: true,
          skipLoadingOnReload: true,
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(businessMarketsProvider)),
          data: (data) {
            if (market == null) return const ImobWorkspaceGate();
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1120),
                  child: current != null
                      ? CompetitorDetail(
                          key: ValueKey(current.nome),
                          competitor: current,
                          imageUrl: (id) => '${client.url}/uploads/$id',
                          busy: _busy,
                          otherNames: {
                            for (final c in map.concorrentes)
                              if (c.nome != current.nome) c.nome.toLowerCase(),
                          },
                          onChanged: (change) async {
                            final next = change(current);
                            final saved = await _updateCompetitor(current.nome, change);
                            if (saved && mounted && next.nome != current.nome) setState(() => _selected = next.nome);
                          },
                          onAddImages: () => _pickImages(current.nome),
                          onDelete: () async {
                            final name = current.nome;
                            setState(() => _selected = null);
                            await _mutate(
                              (m) => m.copyWith(concorrentes: [for (final c in m.concorrentes) if (c.nome != name) c]),
                              ok: '$name removido.',
                            );
                          },
                        )
                      : _overview(map, ImobMarketMap.fromDetails(marketDetails(market)).players, client.url),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _overview(CompetitorMap map, List<ImobPlayer> players, String baseUrl) {
    final missing = players.where((p) => map.byName(p.nome) == null).length;
    final total = map.concorrentes.length;
    final mapped = map.concorrentes.where((c) => c.mapeado).length;
    final visible = [for (final c in map.concorrentes) if (_filter == null || c.mapeado == _filter) c];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Wrap(spacing: 10, runSpacing: 10, children: [
        FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: kImobAiColor, foregroundColor: Colors.black),
          onPressed: () => _showPrompt(map),
          icon: const Icon(Icons.auto_awesome_rounded, size: 18),
          label: const Text('Gerar prompt de IA'),
        ),
        ImobDocExportButton(compact: true, doc: imobCompetitorsExport(map, label: InfraWorkspaceScope.of(context).label)),
        OutlinedButton.icon(
          onPressed: _busy ? null : () => _add(map),
          icon: const Icon(Icons.add_rounded, size: 18),
          label: const Text('Adicionar concorrente'),
        ),
        if (missing > 0)
          OutlinedButton.icon(
            onPressed: _busy
                ? null
                : () => _mutate((m) => m.mergePlayers(players), ok: 'Players do Mercado adicionados.'),
            icon: const Icon(Icons.public_rounded, size: 18),
            label: Text('Trazer do Mercado ($missing)'),
          ),
      ]),
      const SizedBox(height: 8),
      Text(
        map.concorrentes.isEmpty
            ? 'Nenhum concorrente mapeado ainda.'
            : '$mapped de $total ${mapped == 1 ? 'mapeado' : 'mapeados'}${map.atualizadoEm.isEmpty ? '' : ' · atualizado em ${map.atualizadoEm}'}',
        style: alnText(12.5, color: kAlnTextSec),
      ),
      if (total > 0) ...[
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final (value, label) in [
            (null, 'Todos ($total)'),
            (false, 'Pendentes (${total - mapped})'),
            (true, 'Mapeados ($mapped)'),
          ])
            ChoiceChip(
              label: Text(label),
              selected: _filter == value,
              onSelected: (_) => setState(() => _filter = value),
            ),
        ]),
      ],
      const SizedBox(height: 16),
      if (total > 0 && visible.isEmpty)
        Text(_filter == true ? 'Nenhum concorrente mapeado.' : 'Nenhum concorrente pendente.',
            style: alnText(13, color: kAlnTextSec)),
      LayoutBuilder(builder: (context, c) {
        final columns = c.maxWidth >= 900 ? 3 : (c.maxWidth >= 580 ? 2 : 1);
        final width = (c.maxWidth - (columns - 1) * 12) / columns;
        return Wrap(spacing: 12, runSpacing: 12, children: [
          for (final competitor in visible)
            SizedBox(width: width, child: _card(competitor, baseUrl)),
        ]);
      }),
      if (map.concorrentes.isNotEmpty) ...[
        const SizedBox(height: 32),
        Row(children: [
          Expanded(child: Text('Matriz de funcionalidades', style: alnText(17, weight: FontWeight.w800))),
          TextButton.icon(
            onPressed: _busy ? null : _addFeature,
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Funcionalidade'),
          ),
        ]),
        const SizedBox(height: 4),
        Text('Toque numa célula para alternar entre ?, sim, parcial e não.', style: alnText(12, color: kAlnTextSec)),
        const SizedBox(height: 12),
        if (map.funcionalidades.isEmpty)
          Text('Adicione funcionalidades ou importe o mapeamento da IA.', style: alnText(13, color: kAlnTextSec))
        else
          _matrix(map),
      ],
    ]);
  }

  Widget _card(Competitor c, String baseUrl) {
    final price = c.menorPreco;
    return Material(
      color: kAlnSurface,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => setState(() => _selected = c.nome),
        child: Container(
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: kAlnBorder)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (c.images.isNotEmpty)
              Image.network(
                '$baseUrl/uploads/${c.images.first.id}',
                height: 130,
                fit: BoxFit.cover,
                alignment: Alignment.topCenter,
                errorBuilder: (_, _, _) => const SizedBox(height: 130, child: Icon(Icons.broken_image_outlined)),
              ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(c.nome, style: alnText(16, weight: FontWeight.w800)),
                if (c.tipo.isNotEmpty)
                  Text(c.tipo.toUpperCase(),
                      style: alnText(9.5, weight: FontWeight.w800, color: kImobAccent, spacing: 1)),
                if (c.site.isNotEmpty)
                  Text(c.site, maxLines: 1, overflow: TextOverflow.ellipsis, style: alnText(11.5, color: kAlnTextSec)),
                if (price.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text('A partir de $price', style: alnText(12.5, weight: FontWeight.w700, color: _kGood)),
                  ),
                if (c.brecha.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(c.brecha, maxLines: 3, overflow: TextOverflow.ellipsis, style: alnText(12.5)),
                  ),
              ]),
            ),
            // InkWell próprio: marcar não abre a ficha, mesmo enquanto está desativado.
            InkWell(
              onTap: () {
                if (!_busy) _updateCompetitor(c.nome, (x) => x.copyWith(mapeado: !c.mapeado));
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Row(children: [
                  Icon(c.mapeado ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded,
                      size: 20, color: c.mapeado ? _kGood : kAlnTextSec),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text('Concorrente Mapeado',
                        style: alnText(12.5, weight: FontWeight.w700, color: c.mapeado ? _kGood : kAlnTextSec)),
                  ),
                ]),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _matrix(CompetitorMap map) {
    Widget cell(String state, VoidCallback onTap) => InkWell(
          onTap: _busy ? null : onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Text(
              kFeatureStates[state] ?? '?',
              textAlign: TextAlign.center,
              style: alnText(12.5,
                  weight: FontWeight.w800,
                  color: switch (state) { 'sim' => _kGood, 'parcial' => _kAmber, 'nao' => _kBad, _ => kAlnTextSec }),
            ),
          ),
        );
    Widget head(String text, {Color color = Colors.white}) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Text(text, textAlign: TextAlign.center, style: alnText(12, weight: FontWeight.w800, color: color)),
        );

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Table(
        defaultColumnWidth: const IntrinsicColumnWidth(),
        defaultVerticalAlignment: TableCellVerticalAlignment.middle,
        border: TableBorder.all(color: kAlnBorder),
        children: [
          TableRow(children: [
            head('Funcionalidade'),
            head('Nós', color: kImobAccent),
            for (final c in map.concorrentes) head(c.nome),
          ]),
          for (final f in map.funcionalidades)
            TableRow(children: [
              Padding(
                padding: const EdgeInsets.only(left: 14),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  ConstrainedBox(constraints: const BoxConstraints(maxWidth: 260), child: Text(f.nome, style: alnText(12.5))),
                  IconButton(
                    tooltip: 'Remover funcionalidade',
                    iconSize: 14,
                    color: kAlnTextSec,
                    onPressed: _busy ? null : () => _removeFeature(f.nome),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ]),
              ),
              cell(f.nos, () => _cycleOurs(f.nome)),
              for (final c in map.concorrentes)
                cell(c.funcionalidades[f.nome.toLowerCase()] ?? '', () => _cycleTheirs(c.nome, f.nome)),
            ]),
        ],
      ),
    );
  }
}
