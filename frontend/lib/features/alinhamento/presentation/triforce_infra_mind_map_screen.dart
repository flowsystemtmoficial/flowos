import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/convex_client.dart';
import '../../dashboard/presentation/flowos_mindmap_editor_screen.dart';
import '../../dashboard/presentation/mindmap_api.dart';
import '../data/business.dart';
import '../data/business_market.dart';
import '../data/company_map.dart';
import '../data/infra_competitors.dart';
import '../data/infra_mind_map_builder.dart';
import '../data/infra_products.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart' show AlnScaffold, AlnBottomNav;
import 'infra_competitors_screen.dart' show marketDetails;
import 'infra_workspace_config.dart';
import 'triforce_imobgrowth_niche_common.dart';

/// Triforce › Infraestruturas de IA › `<infra>` › Mapa Mental
///
/// Mapa mental estratégico da infraestrutura (camadas, inventário e módulos). É um mapa normal
/// do Triforce (`aln_mind_maps`), criado na primeira abertura a partir dos dados da infra e aberto
/// no mesmo editor dos Mapas Mentais. "Atualizar" regera o conteúdo com os dados atuais.
class TriforceInfraMindMapScreen extends ConsumerStatefulWidget {
  const TriforceInfraMindMapScreen({super.key});

  @override
  ConsumerState<TriforceInfraMindMapScreen> createState() => _State();
}

class _State extends ConsumerState<TriforceInfraMindMapScreen> {
  Future<Map<String, dynamic>>? _future;
  String? _futureInfraId;
  int _generation = 0;
  bool _refreshing = false;

  Map<String, dynamic> _asMap(Object? v) => Map<String, dynamic>.from(v as Map);
  String _idOf(Map m) => '${m['_id'] ?? m['id'] ?? ''}';

  Future<Map<String, dynamic>> _load(BizInfra infra, BusinessData data, InfraWorkspaceConfig cfg) async {
    final convex = ref.read(convexClientProvider);
    final source = infraMindMapSource(cfg);
    final list = await convex.query(MindMapApi.triforce.path('list'), {}) as List? ?? const [];
    for (final raw in list) {
      if (raw is! Map) continue;
      final d = raw['data'];
      if (d is Map && d['source'] == source) return _withProdutos(_asMap(raw), cfg);
    }
    final doc = buildInfraMindMap(infra: infra, data: data, cfg: cfg);
    final title = 'Mapa estratégico · ${cfg.label}';
    final created = await convex.mutation(MindMapApi.triforce.path('create'), {
      'title': title,
      'description': 'Infraestrutura ${cfg.label}: camadas, inventário e módulos.',
      'data': doc,
    });
    final map = created is Map ? _asMap(created) : <String, dynamic>{};
    if (mounted) ref.invalidate(infraProductsProvider);
    return {...map, 'title': map['title'] ?? title, 'data': doc};
  }

  /// Mapas criados antes do nó fixo "Produtos" ganham o nó (ou fixam o que já existe).
  Future<Map<String, dynamic>> _withProdutos(Map<String, dynamic> map, InfraWorkspaceConfig cfg) async {
    final doc = _asMap(map['data']);
    if (!ensureProdutosNode(doc, cfg)) return map;
    try {
      final updated = await ref.read(convexClientProvider).mutation(MindMapApi.triforce.path('update'), {
        'mapId': _idOf(map),
        'data': doc,
        'expectedRevision': map['revision'],
      });
      if (mounted) ref.invalidate(infraProductsProvider);
      return {...map, if (updated is Map) ..._asMap(updated), '_id': _idOf(map), 'data': doc};
    } catch (_) {
      return map; // Sem gravar agora: tenta de novo na próxima abertura.
    }
  }

  /// Links e concorrentes são vinculados à mão: copia para os nós de mesmo id no mapa regerado.
  void _keepLinks(Object? oldDoc, Map<String, dynamic> doc) {
    if (oldDoc is! Map || oldDoc['nodes'] is! List) return;
    final old = <Object?, Map>{
      for (final n in oldDoc['nodes'] as List)
        if (n is Map) n['id']: n,
    };
    for (final n in doc['nodes'] as List) {
      final previous = old[(n as Map)['id']];
      for (final key in const ['urls', 'competitors']) {
        final kept = previous?[key];
        if (kept is List && kept.isNotEmpty) n[key] = kept;
      }
    }
  }

  Future<void> _refresh(BizInfra infra, BusinessData data, InfraWorkspaceConfig cfg, Map<String, dynamic> map) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kAlnSurface,
        title: Text('Atualizar o mapa?', style: alnText(15, weight: FontWeight.w800)),
        content: Text(
          'O conteúdo será regerado a partir da infraestrutura. Edições feitas no mapa serão '
          'substituídas (a versão atual fica no histórico de versões do mapa).',
          style: alnText(13, color: kAlnTextSec),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Atualizar')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _refreshing = true);
    try {
      final convex = ref.read(convexClientProvider);
      final mapId = _idOf(map);
      final current = _asMap(await convex.query(MindMapApi.triforce.path('get'), {'mapId': mapId}));
      final doc = buildInfraMindMap(infra: infra, data: data, cfg: cfg);
      keepProdutosBranch(current['data'], doc);
      _keepLinks(current['data'], doc);
      final updated = await convex.mutation(MindMapApi.triforce.path('update'), {
        'mapId': mapId,
        'data': doc,
        'expectedRevision': current['revision'],
      });
      final u = updated is Map ? _asMap(updated) : <String, dynamic>{};
      if (!mounted) return;
      ref.invalidate(infraProductsProvider);
      setState(() {
        _generation++;
        _future = Future.value({...current, ...u, '_id': mapId, 'data': doc});
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('$e'.replaceFirst('Exception: ', '')),
        backgroundColor: const Color(0xFFB91C1C),
      ));
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cfg = InfraWorkspaceScope.of(context);
    final ws = ref.watch(imobGrowthWorkspaceProvider);
    final async = ref.watch(businessProvider);
    final data = async.valueOrNull;
    final infra = (ws.valueOrNull == null || data == null) ? null : watchImobGrowthInfra(ref, data);

    if (infra == null || data == null) {
      return Scaffold(
        backgroundColor: kAlnBackground,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          title: Text('Mapa Mental · ${cfg.label}', style: alnText(16, weight: FontWeight.w800)),
        ),
        body: const ImobWorkspaceGate(),
      );
    }

    if (_futureInfraId != infra.id) {
      _futureInfraId = infra.id;
      _future = _load(infra, data, cfg);
    }

    final market = companyRows(ref.watch(businessMarketsProvider).valueOrNull?['markets'])
        .where((m) => '${m['id']}' == ws.valueOrNull?.marketId)
        .firstOrNull;

    return FutureBuilder<Map<String, dynamic>>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return Scaffold(
            backgroundColor: kAlnBackground,
            body: const Center(child: CircularProgressIndicator()),
          );
        }
        if (snap.hasError || snap.data == null) {
          return Scaffold(
            backgroundColor: kAlnBackground,
            appBar: AppBar(backgroundColor: Colors.transparent),
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(
                    'Não foi possível abrir o mapa.\n${'${snap.error}'.replaceFirst('Exception: ', '')}',
                    textAlign: TextAlign.center,
                    style: alnText(13, color: kAlnTextSec),
                  ),
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: cfg.accent),
                    onPressed: () => setState(() => _future = _load(infra, data, cfg)),
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: const Text('Tentar de novo'),
                  ),
                ]),
              ),
            ),
          );
        }
        final map = snap.data!;
        return AlnScaffold(
          navIndex: AlnBottomNav.infraIa,
          mostrarAssistente: false,
          backgroundColor: kAlnBackground,
          body: Stack(children: [
          FlowOSMindMapEditorScreen(
            key: ValueKey('infra-mm-${infra.id}-$_generation'),
            mapId: _idOf(map),
            initialMap: map,
            api: MindMapApi.triforce,
            competitors: market == null
                ? null
                : CompetitorMap.fromDetails(marketDetails(market)).concorrentes,
          ),
          Positioned(
            left: 16,
            bottom: 16,
            child: FloatingActionButton.extended(
              heroTag: 'infra-mm-refresh',
              backgroundColor: cfg.accent,
              foregroundColor: Colors.white,
              onPressed: _refreshing ? null : () => _refresh(infra, data, cfg, map),
              icon: _refreshing
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.sync_rounded),
              label: const Text('Atualizar a partir da infraestrutura'),
            ),
          ),
          ]),
        );
      },
    );
  }
}
