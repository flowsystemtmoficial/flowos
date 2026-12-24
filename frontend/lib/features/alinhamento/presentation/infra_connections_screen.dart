import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/business.dart';
import '../data/business_layers.dart';
import '../data/imob_niche_io.dart';
import '../data/infra_connections.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart' show AlnScaffold, AlnBottomNav;
import 'imob_ai_io_dialogs.dart';
import 'infra_connections_views.dart';
import 'infra_workspace_config.dart';
import 'triforce_imobgrowth_niche_common.dart';
import 'package:flow_os/core/widgets/flow_error_view.dart';

/// Triforce › Infraestruturas de IA › `<infra>` › Infraestrutura › Mapa de Conexões
///
/// Como as camadas e os módulos se ligam: o ciclo com diagnóstico (Sistema) e peça a peça,
/// com jornadas animadas (Ligações).
class InfraConnectionsScreen extends ConsumerStatefulWidget {
  const InfraConnectionsScreen({super.key});

  @override
  ConsumerState<InfraConnectionsScreen> createState() => _State();
}

class _State extends ConsumerState<InfraConnectionsScreen> {
  bool _saving = false;

  /// Importação com os dados do último build: a janela do prompt pode ficar aberta enquanto a tela atualiza.
  VoidCallback _importNow = () {};

  void _snack(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: error ? const Color(0xFFB91C1C) : const Color(0xFF065F46),
    ));
  }

  /// Grava as ligações nos itens: só as camadas que mudaram são regravadas.
  Future<void> _save(BizInfra infra, List<InfraLink> links, {String ok = 'Ligações salvas.'}) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      // Monta tudo antes de gravar: se uma camada estourar o limite, nada é salvo pela metade.
      final changes = <String, List<BizLayerItem>>{};
      for (final spec in bizLayers) {
        final next = itemsWithLinks(infra.layers[spec.id]?.items ?? const [], links);
        if (next != null) changes[spec.id] = next;
      }
      for (final e in changes.entries) {
        await ref.read(businessRepositoryProvider).saveInfraLayer(infra.id, e.key, items: e.value);
      }
      _snack(ok);
    } on FormatException catch (e) {
      _snack(e.message, error: true);
    } catch (e) {
      _snack('$e'.replaceFirst('Exception: ', ''), error: true);
    } finally {
      ref.invalidate(businessProvider);
      if (mounted) setState(() => _saving = false);
    }
  }

  void _prompt(BizInfra infra, InfraGraph graph) {
    if (graph.nodes.length < 2) {
      _snack('Cadastre pelo menos duas peças nas camadas antes de gerar o prompt.', error: true);
      return;
    }
    final cfg = InfraWorkspaceScope.of(context);
    showImobPrompt(
      context,
      title: 'Prompt das conexões do ${cfg.label}',
      onImport: _saving ? null : () => _importNow(),
      prompt: buildImobConnectionsPrompt(
        infraName: infra.name.isEmpty ? cfg.label : infra.name,
        mechanism: infra.foundation.values['mechanism'] ?? '',
        offer: infra.foundation.values['offer_definition'] ?? '',
        graph: graph,
        sector: cfg.sector,
      ),
    );
  }

  Future<void> _import(BizInfra infra, InfraGraph graph) async {
    final codes = imobConnectionCodes(graph.nodes);
    final result = await showImobImport<ImobConnectionsImport>(
      context,
      title: 'Importar conexões da IA',
      parse: (t) => ImobConnectionsImport.parse(t, codes),
      counts: (v) => v.counts,
      allowReplace: graph.links.any((l) => l.ai),
    );
    if (result == null || !mounted) return;
    await _save(infra, result.$1.applyTo(graph.links, replace: result.$2), ok: 'Conexões importadas.');
  }

  @override
  Widget build(BuildContext context) {
    final cfg = InfraWorkspaceScope.of(context);
    final async = ref.watch(businessProvider);
    return DefaultTabController(
      length: 2,
      child: AlnScaffold(
        navIndex: AlnBottomNav.infraIa,
        backgroundColor: kAlnBackground,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          surfaceTintColor: Colors.transparent,
          title: Row(children: [
            Icon(Icons.schema_rounded, color: cfg.accent),
            const SizedBox(width: 10),
            Flexible(child: Text('${cfg.label} · Mapa de Conexões', style: alnText(18, weight: FontWeight.w800))),
            if (_saving) ...[
              const SizedBox(width: 12),
              const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
            ],
          ]),
          actions: [
            IconButton(
              tooltip: 'Atualizar',
              onPressed: () => ref.invalidate(businessProvider),
              icon: const Icon(Icons.refresh_rounded, color: kAlnTextSec),
            ),
          ],
          bottom: const TabBar(tabs: [Tab(text: 'Sistema'), Tab(text: 'Ligações')]),
        ),
        body: async.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(businessProvider)),
          data: (data) {
            final infra = watchImobGrowthInfra(ref, data);
            if (infra == null) return const ImobWorkspaceGate();
            final graph = InfraGraph.build(infra, data);
            _importNow = () => _import(infra, graph);
            void openLayer(String layer) => context.go('${cfg.basePath}/infraestrutura/$layer');
            return TabBarView(
              // Sem deslizar entre abas: o arraste é do mapa.
              physics: const NeverScrollableScrollPhysics(),
              children: [
                InfraSystemView(graph: graph, onOpenLayer: openLayer, onOpenModules: () => context.go('${cfg.basePath}/modulos')),
                InfraLinksView(
                  key: ValueKey(infra.id),
                  graph: graph,
                  saving: _saving,
                  onSave: (links) => _save(infra, links),
                  onPrompt: () => _prompt(infra, graph),
                  onOpenLayer: openLayer,
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
