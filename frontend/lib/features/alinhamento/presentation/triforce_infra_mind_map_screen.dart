import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/convex_client.dart';
import '../../dashboard/presentation/flowos_mindmap_editor_screen.dart';
import '../../dashboard/presentation/mindmap_api.dart';
import '../data/business.dart';
import '../data/infra_mind_map_builder.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart' show AlnScaffold, AlnBottomNav;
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
      if (d is Map && d['source'] == source) return _asMap(raw);
    }
    final doc = buildInfraMindMap(infra: infra, data: data, cfg: cfg);
    final title = 'Mapa estratégico · ${cfg.label}';
    final created = await convex.mutation(MindMapApi.triforce.path('create'), {
      'title': title,
      'description': 'Infraestrutura ${cfg.label}: camadas, inventário e módulos.',
      'data': doc,
    });
    final map = created is Map ? _asMap(created) : <String, dynamic>{};
    return {...map, 'title': map['title'] ?? title, 'data': doc};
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
      final updated = await convex.mutation(MindMapApi.triforce.path('update'), {
        'mapId': mapId,
        'data': doc,
        'expectedRevision': current['revision'],
      });
      final u = updated is Map ? _asMap(updated) : <String, dynamic>{};
      if (!mounted) return;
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
