import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/business.dart';
import '../data/business_layers.dart';
import '../data/imob_capability_contract.dart';
import '../data/imob_infra_layer_catalog.dart';
import '../data/imob_niche_io.dart';
import '../data/infra_connections.dart' show kLinkAttrKeys, linkAttrs, userAttrs;
import 'alinhamento_theme.dart';
import 'imob_ai_io_dialogs.dart';
import '../data/imob_screen_export.dart';
import 'imob_export_button.dart';
import 'aln_page_widgets.dart';
import 'business_data_dialog.dart';
import 'business_forms.dart' show BizAgentDialog, BizConnectionDialog, BizModuleDialog;
import 'business_widgets.dart' show brl;
import 'package:flow_os/features/imobgrowth/data/imobgrowth_repository.dart';
import 'infra_workspace_config.dart';
import 'triforce_imobgrowth_data_base.dart';
import 'triforce_imobgrowth_niche_common.dart';
import 'package:flow_os/core/widgets/flow_error_view.dart';

/// Cores das camadas (mesma ordem de `bizLayers`).
const _kLayerColors = {
  'dados': Color(0xFF38BDF8),
  'inteligencia': Color(0xFFA78BFA),
  'orquestracao': Color(0xFFF59E0B),
  'interface': Color(0xFF34D399),
  'governanca': Color(0xFFF472B6),
};

const _kStatusColors = {
  'planejado': Color(0xFF94A3B8),
  'ativo': Color(0xFF34D399),
  'pausado': Color(0xFFF59E0B),
  'descontinuado': Color(0xFFF87171),
};

/// Triforce › Operação › Infraestruturas de IA › ImobGrowth › Infraestrutura › `camada`
///
/// Uma camada da infraestrutura "Imob…": princípio, checklist com cobertura, plano da camada,
/// inventário de itens (fontes de dados, agentes, fluxos, canais, KPIs…) e módulos encaixados.
class TriforceImobGrowthInfraLayerScreen extends ConsumerStatefulWidget {
  final String layerId;
  const TriforceImobGrowthInfraLayerScreen({super.key, required this.layerId});

  @override
  ConsumerState<TriforceImobGrowthInfraLayerScreen> createState() => _LayerState();
}

class _LayerState extends ConsumerState<TriforceImobGrowthInfraLayerScreen> {
  /// Importação com os dados do último build: a janela do prompt pode ficar aberta enquanto a tela atualiza.
  VoidCallback _importNow = () {};

  bool _saving = false;

  BizLayerSpec get _spec => layerSpec(widget.layerId);
  Color get _color => _kLayerColors[widget.layerId] ?? kImobAccent;

  void _snack(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: error ? const Color(0xFFB91C1C) : const Color(0xFF065F46),
    ));
  }

  /// Mantém um único item de memória automático: cria na primeira vez e atualiza no lugar depois.
  Future<void> _upsertAutoMemory(BizInfra infra, List<BizLayerItem> items, BizLayerItem memory) async {
    if (_saving) return;
    final idx = items.indexWhere((i) => i.type == 'memoria' && i.attrs[kImobAutoMemoryKey] == '1');
    if (idx >= 0 && items[idx].attrs['hash'] == memory.attrs['hash']) return;
    final next = [...items];
    if (idx >= 0) {
      next[idx] = BizLayerItem(
        id: items[idx].id,
        type: memory.type,
        name: memory.name,
        description: memory.description,
        owner: items[idx].owner,
        status: memory.status,
        attrs: {...memory.attrs, ...linkAttrs(items[idx].attrs)},
      );
    } else {
      next.add(memory);
    }
    await _saveItems(infra, next, '', quiet: true);
  }

  Future<void> _saveItems(BizInfra infra, List<BizLayerItem> items, String ok, {bool quiet = false}) async {
    setState(() => _saving = true);
    try {
      await ref.read(businessRepositoryProvider).saveInfraLayer(infra.id, widget.layerId, items: items);
      ref.invalidate(businessProvider);
      if (!quiet) _snack(ok);
    } catch (e) {
      _snack('$e'.replaceFirst('Exception: ', ''), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _editPlan(BizInfra infra, BizLayerPlan plan) async {
    final result = await showDialog<BizLayerPlan>(
      context: context,
      builder: (_) => _PlanDialog(spec: _spec, plan: plan, color: _color),
    );
    if (result == null) return;
    setState(() => _saving = true);
    try {
      await ref.read(businessRepositoryProvider).saveInfraLayer(infra.id, widget.layerId, plan: result);
      ref.invalidate(businessProvider);
      _snack('Plano da camada salvo.');
    } catch (e) {
      _snack('$e'.replaceFirst('Exception: ', ''), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _editItem(BizInfra infra, List<BizLayerItem> items, {BizLayerItem? item, String? presetType}) async {
    final result = await showDialog<BizLayerItem>(
      context: context,
      builder: (_) => _ItemDialog(layerId: widget.layerId, item: item, presetType: presetType, color: _color),
    );
    if (result == null) return;
    final next = [...items];
    final idx = item == null ? -1 : items.indexOf(item);
    if (idx >= 0) {
      next[idx] = result;
    } else {
      next.add(result);
    }
    await _saveItems(infra, next, item == null ? 'Item adicionado.' : 'Item atualizado.');
  }

  Future<void> _removeItem(BizInfra infra, List<BizLayerItem> items, BizLayerItem item) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kAlnSurface,
        title: Text('Excluir "${item.name}"?', style: alnText(15, weight: FontWeight.w800)),
        content: Text('O item sai do inventário desta camada.', style: alnText(13, color: kAlnTextSec)),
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
    await _saveItems(infra, [...items]..remove(item), 'Item excluído.');
  }

  Future<void> _addSuggestions(BizInfra infra, List<BizLayerItem> items) async {
    final existing = items.map((i) => i.name.trim().toLowerCase()).toSet();
    final toAdd = kImobDataSuggestions.where((s) => !existing.contains(s.name.toLowerCase())).toList();
    if (toAdd.isEmpty) return _snack('As sugestões já estão no inventário.');
    await _saveItems(infra, [...items, ...toAdd], '${toAdd.length} fonte(s) adicionada(s).');
  }

  void _promptLayer(BizLayerPlan plan) {
    final infraCtx = watchImobInfraContext(ref, fallbackName: InfraWorkspaceScope.of(context).label);
    final market = watchImobGrowthMarket(ref);
    final focus = market == null ? null : imobFocusNiche(market);
    final cfg = InfraWorkspaceScope.of(context);
    final existing = plan.items.map((i) => '- ${i.type}: ${i.name}').join('\n');
    showImobPrompt(
      context,
      title: 'Prompt de ${_spec.name} do ${cfg.label}',
      onImport: _saving ? null : () => _importNow(),
      prompt: buildImobLayerPrompt(
        layerId: widget.layerId,
        sector: cfg.sector,
        infraName: infraCtx.name,
        mechanism: infraCtx.mechanism,
        offer: infraCtx.offer,
        focusNiche: focus == null ? '' : '${focus.name}${focus.description.isEmpty ? '' : ' (${focus.description})'}',
        existing: existing,
      ),
    );
  }

  Future<void> _importLayer(BizInfra infra, BizLayerPlan plan) async {
    final result = await showImobImport<ImobLayerImport>(
      context,
      title: 'Importar camada ${_spec.name} da IA',
      parse: (t) => ImobLayerImport.parse(t, layerId: widget.layerId),
      counts: (v) => v.counts,
      allowReplace: plan.items.isNotEmpty || plan.plan.isNotEmpty,
    );
    if (result == null) return;
    final (nextPlan, nextItems) = result.$1.applyTo(plan, replace: result.$2);
    setState(() => _saving = true);
    try {
      await ref
          .read(businessRepositoryProvider)
          .saveInfraLayer(infra.id, widget.layerId, plan: nextPlan, items: nextItems);
      ref.invalidate(businessProvider);
      _snack('Camada ${_spec.name} importada.');
    } catch (e) {
      _snack('$e'.replaceFirst('Exception: ', ''), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _connectModule(BizInfra infra, BusinessData data, {BizConnection? connection}) async {
    // Qualquer módulo do banco pode ser encaixado nesta camada; o encaixe guarda a camada escolhida.
    final modules = data.modules;

    Future<void> createModule() =>
        showDialog<void>(context: context, builder: (_) => BizModuleDialog(presetLayer: widget.layerId));

    Future<void> connect(String moduleId) => showDialog<void>(
          context: context,
          builder: (_) => BizConnectionDialog(
            infra: infra,
            modules: modules,
            connection: connection,
            presetModuleId: moduleId.isEmpty ? null : moduleId,
            layer: widget.layerId,
          ),
        );

    if (connection != null) {
      await connect(connection.moduleId);
    } else {
      final connectedIds = data.connections.where((c) => c.infrastructureId == infra.id).map((c) => c.moduleId).toSet();
      final picked = await showDialog<String>(
        context: context,
        builder: (_) => _BankPickerDialog(
          layerId: widget.layerId,
          layerName: _spec.name,
          color: _color,
          modules: modules,
          connectedIds: connectedIds,
        ),
      );
      if (picked == null || !mounted) return;
      if (picked == _kCreateModule) {
        await createModule();
      } else {
        await connect(picked);
      }
    }
    ref.invalidate(businessProvider);
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(businessProvider);
    final spec = _spec;
    final isFront = widget.layerId == 'interface';
    final cfg = InfraWorkspaceScope.of(context);

    return AlnScaffold(
      navIndex: AlnBottomNav.infraIa,
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: Row(children: [
          Icon(Icons.layers_rounded, color: _color),
          const SizedBox(width: 10),
          Flexible(
            child: Text('${cfg.label} · ${spec.name}', style: alnText(18, weight: FontWeight.w800)),
          ),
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
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(businessProvider)),
        data: (data) {
          final infra = watchImobGrowthInfra(ref, data);
          if (infra == null) {
            return const ImobWorkspaceGate();
          }

          final plan = infra.layers[widget.layerId] ?? const BizLayerPlan();
          final items = plan.items;
          final types = layerItemTypes(widget.layerId);
          final connections = data.connections
              .where((c) => c.infrastructureId == infra.id && c.layer == widget.layerId)
              .toList();

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
            children: [
              _Header(spec: spec, color: _color, isFront: isFront, infraName: infra.name),
              const SizedBox(height: 14),
              _Checklist(
                spec: spec,
                types: types,
                items: items,
                color: _color,
                // Base viva de imóveis cobre "Histórico" (0) e "Memória do negócio" (2).
                liveCovered: cfg.hasImobApp &&
                        widget.layerId == 'dados' &&
                        (ref.watch(imobMarketSummaryProvider).valueOrNull?.total ?? 0) > 0
                    ? const {0, 2}
                    : const {},
              ),
              const SizedBox(height: 12),
              _PlanCard(plan: plan, color: _color, onEdit: _saving ? null : () => _editPlan(infra, plan)),
              if (cfg.hasImobApp && widget.layerId == 'interface') ...[
                const SizedBox(height: 12),
                _AppToSitesIntegration(infra: infra, data: data),
              ],
              if (kLayerItemTypes.containsKey(widget.layerId)) ...[
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerLeft,
                  child: ImobAiButtons(
                    onPrompt: () {
                      _importNow = () => _importLayer(infra, plan);
                      _promptLayer(plan);
                    },
                    trailing: ImobDocExportButton(
                      compact: true,
                      doc: imobLayerExport(infra, widget.layerId, plan, label: InfraWorkspaceScope.of(context).label),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 22),
              Row(children: [
                Expanded(
                  child: Text('INVENTÁRIO (${items.length})',
                      style: alnText(11.5, weight: FontWeight.w800, color: kAlnTextSec, spacing: 1.2)),
                ),
                if (cfg.hasImobApp && widget.layerId == 'dados')
                  TextButton.icon(
                    onPressed: _saving ? null : () => _addSuggestions(infra, items),
                    icon: const Icon(Icons.auto_awesome_rounded, size: 16),
                    label: Text('Sugestões do ${cfg.label}'),
                  ),
                const SizedBox(width: 6),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(foregroundColor: _color, side: BorderSide(color: _color)),
                  onPressed: _saving ? null : () => _connectModule(infra, data),
                  icon: const Icon(Icons.extension_rounded, size: 18),
                  label: const Text('Conectar módulo'),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: _color, foregroundColor: Colors.black),
                  onPressed: _saving ? null : () => _editItem(infra, items),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Adicionar'),
                ),
              ]),
              const SizedBox(height: 10),
              for (final type in types) ...[
                _TypeGroup(
                  type: type,
                  items: items.where((i) => i.type == type.id).toList(),
                  color: _color,
                  onAdd: _saving ? null : () => _editItem(infra, items, presetType: type.id),
                  onEdit: (item) => _editItem(infra, items, item: item),
                  onRemove: (item) => _removeItem(infra, items, item),
                ),
                const SizedBox(height: 10),
              ],
              // Itens de tipos que não estão mais no catálogo continuam visíveis.
              if (items.any((i) => layerItemType(widget.layerId, i.type) == null))
                _TypeGroup(
                  type: const LayerItemType('_outros', 'Outros', Icons.more_horiz_rounded, -1, []),
                  items: items.where((i) => layerItemType(widget.layerId, i.type) == null).toList(),
                  color: _color,
                  onAdd: null,
                  onEdit: (item) => _editItem(infra, items, item: item),
                  onRemove: (item) => _removeItem(infra, items, item),
                ),
              if (widget.layerId == 'inteligencia') ...[
                const SizedBox(height: 12),
                _BusinessAgents(infra: infra, data: data),
              ],
              if (widget.layerId == 'dados') ...[
                if (cfg.hasImobApp) ...[
                  const SizedBox(height: 12),
                  const ImobPropertyBase(),
                  const SizedBox(height: 12),
                  ImobMemorySummary(
                    onAutoSave: (memory) => _upsertAutoMemory(infra, items, memory),
                  ),
                ],
                const SizedBox(height: 12),
                _SyncedSources(infra: infra),
              ],
              const SizedBox(height: 22),
              Row(children: [
                Expanded(
                  child: Text('MÓDULOS ENCAIXADOS (${connections.length})',
                      style: alnText(11.5, weight: FontWeight.w800, color: kAlnTextSec, spacing: 1.2)),
                ),
                TextButton.icon(
                  onPressed: () => _connectModule(infra, data),
                  icon: const Icon(Icons.add_rounded, size: 16),
                  label: const Text('Adicionar módulo nesta camada'),
                ),
              ]),
              const SizedBox(height: 6),
              if (connections.isEmpty)
                const ImobEmptyHint('Nenhum módulo nesta camada ainda.')
              else
                for (final c in connections)
                  Card(
                    color: kAlnSurface,
                    margin: const EdgeInsets.only(bottom: 8),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: const BorderSide(color: kAlnBorder),
                    ),
                    child: ListTile(
                      onTap: () => _connectModule(infra, data, connection: c),
                      leading: Icon(Icons.extension_rounded, color: _color),
                      title: Text(c.alias.isNotEmpty ? c.alias : c.moduleName, style: alnText(13.5, weight: FontWeight.w700)),
                      subtitle: Text(
                        [c.moduleName, c.provider, c.status].where((s) => s.trim().isNotEmpty).join(' · '),
                        style: alnText(11.5, color: kAlnTextSec),
                      ),
                      trailing: c.monthlyCost > 0
                          ? Text('${brl(c.monthlyCost)}/mês', style: alnText(12, weight: FontWeight.w700))
                          : null,
                    ),
                  ),
            ],
          );
        },
      ),
    );
  }
}

const _kCreateModule = '__create__';

/// Escolhe, entre os módulos do Banco de Módulos desta camada, qual encaixar na infra.
class _BankPickerDialog extends StatelessWidget {
  final String layerId;
  final String layerName;
  final Color color;
  final List<BizModule> modules;
  final Set<String> connectedIds;
  const _BankPickerDialog({
    required this.layerId,
    required this.layerName,
    required this.color,
    required this.modules,
    required this.connectedIds,
  });

  @override
  Widget build(BuildContext context) {
    // Módulos desta camada primeiro; os demais seguem a ordem das camadas.
    int rank(BizModule m) => m.layer == layerId ? -1 : bizLayers.indexWhere((l) => l.id == m.layer);
    final available = modules.where((m) => m.isActive).toList()..sort((a, b) => rank(a).compareTo(rank(b)));
    return AlertDialog(
      backgroundColor: kAlnSurface,
      title: Text('Conectar módulo · $layerName', style: alnText(16, weight: FontWeight.w800)),
      content: SizedBox(
        width: 520,
        child: available.isEmpty
            ? Text(
                'O Banco de Módulos ainda não tem módulos ativos. '
                'Crie um agora; ele fica salvo no banco e já pode ser encaixado.',
                style: alnText(13, color: kAlnTextSec),
              )
            : ListView(
                shrinkWrap: true,
                children: [
                  for (final m in available)
                    Card(
                      color: kAlnSurfaceAlt,
                      margin: const EdgeInsets.only(bottom: 8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(color: connectedIds.contains(m.id) ? color : kAlnBorder),
                      ),
                      child: ListTile(
                        onTap: () => Navigator.pop(context, m.id),
                        leading: Icon(Icons.extension_rounded, color: color),
                        title: Text(m.name, style: alnText(13.5, weight: FontWeight.w700)),
                        subtitle: Text(
                          [
                            if (m.layer != layerId) 'Camada ${layerSpec(m.layer).name}',
                            if (m.provider.isNotEmpty && m.provider != 'A definir') m.provider,
                            if (m.deliverables.isNotEmpty) '${m.deliverables.length} entregável(is)',
                            if (m.totalToolCost > 0) '${brl(m.totalToolCost)}/mês',
                          ].join(' · '),
                          style: alnText(11.5, color: kAlnTextSec),
                        ),
                        trailing: connectedIds.contains(m.id)
                            ? Text('Já conectado', style: alnText(11, weight: FontWeight.w700, color: color))
                            : Icon(Icons.chevron_right_rounded, color: kAlnTextSec),
                      ),
                    ),
                ],
              ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        TextButton.icon(
          onPressed: () => Navigator.pop(context, _kCreateModule),
          icon: const Icon(Icons.add_rounded, size: 16),
          label: const Text('Novo módulo'),
        ),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  final BizLayerSpec spec;
  final Color color;
  final bool isFront;
  final String infraName;
  const _Header({required this.spec, required this.color, required this.isFront, required this.infraName});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Text('${spec.name.toUpperCase()} · ${spec.purpose}',
                  style: alnText(16, weight: FontWeight.w800)),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: isFront ? const Color(0xFF38BDF8) : const Color(0xFFA78BFA)),
              ),
              child: Text(isFront ? 'FRONT OFFICE' : 'BACK OFFICE',
                  style: alnText(10.5,
                      weight: FontWeight.w800, color: isFront ? const Color(0xFF38BDF8) : const Color(0xFFA78BFA))),
            ),
          ]),
          const SizedBox(height: 6),
          Text(spec.principle, style: alnText(13, weight: FontWeight.w700, color: color)),
          const SizedBox(height: 4),
          Text('Infraestrutura: $infraName', style: alnText(11.5, color: kAlnTextSec)),
        ]),
      );
}

class _Checklist extends StatelessWidget {
  final BizLayerSpec spec;
  final List<LayerItemType> types;
  final List<BizLayerItem> items;
  final Color color;
  final Set<int> liveCovered;
  const _Checklist({
    required this.spec,
    required this.types,
    required this.items,
    required this.color,
    this.liveCovered = const {},
  });

  @override
  Widget build(BuildContext context) {
    bool covered(int index) {
      if (liveCovered.contains(index)) return true;
      final typeIds = types.where((t) => t.checklistIndex == index).map((t) => t.id).toSet();
      return items.any((i) => typeIds.contains(i.type) && i.isActive);
    }

    final done = [for (var i = 0; i < spec.items.length; i++) covered(i)].where((c) => c).length;
    return ImobSection(
      title: 'Checklist da camada',
      subtitle: '$done de ${spec.items.length} cobertos por itens ativos',
      icon: Icons.fact_check_outlined,
      color: color,
      onEdit: null,
      child: Wrap(spacing: 8, runSpacing: 8, children: [
        for (var i = 0; i < spec.items.length; i++)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: covered(i) ? color.withValues(alpha: 0.12) : Colors.transparent,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: covered(i) ? color : kAlnBorder),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(covered(i) ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                  size: 14, color: covered(i) ? color : kAlnTextSec),
              const SizedBox(width: 6),
              Text(spec.items[i], style: alnText(12, weight: FontWeight.w600)),
            ]),
          ),
      ]),
    );
  }
}

class _PlanCard extends StatelessWidget {
  final BizLayerPlan plan;
  final Color color;
  final VoidCallback? onEdit;
  const _PlanCard({required this.plan, required this.color, required this.onEdit});

  @override
  Widget build(BuildContext context) => ImobSection(
        title: 'Plano da camada',
        subtitle: 'Estágio: ${bizLayerStatuses[plan.status] ?? plan.status}',
        icon: Icons.flag_outlined,
        color: color,
        onEdit: onEdit,
        child: plan.plan.isEmpty && plan.owner.isEmpty && plan.evidence.isEmpty
            ? const ImobEmptyHint('Sem plano definido. Use "Editar" para descrever como esta camada será implantada.')
            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                ImobQa('Plano', plan.plan),
                ImobQa('Responsável', plan.owner),
                ImobQa('Evidência', plan.evidence),
              ]),
      );
}

class _TypeGroup extends StatefulWidget {
  final LayerItemType type;
  final List<BizLayerItem> items;
  final Color color;
  final VoidCallback? onAdd;
  final ValueChanged<BizLayerItem> onEdit;
  final ValueChanged<BizLayerItem> onRemove;
  const _TypeGroup({
    required this.type,
    required this.items,
    required this.color,
    required this.onAdd,
    required this.onEdit,
    required this.onRemove,
  });

  @override
  State<_TypeGroup> createState() => _TypeGroupState();
}

class _TypeGroupState extends State<_TypeGroup> {
  bool _open = true;

  @override
  Widget build(BuildContext context) {
    final type = widget.type;
    final items = widget.items;
    final color = widget.color;
    final onAdd = widget.onAdd;
    return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: kAlnSurface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: kAlnBorder),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => setState(() => _open = !_open),
                child: Row(children: [
                  Icon(type.icon, size: 18, color: color),
                  const SizedBox(width: 8),
                  Expanded(child: Text('${type.label} (${items.length})', style: alnText(13.5, weight: FontWeight.w800))),
                ]),
              ),
            ),
            if (onAdd != null)
              IconButton(
                tooltip: 'Adicionar ${type.label.toLowerCase()}',
                onPressed: onAdd,
                icon: Icon(Icons.add_circle_outline_rounded, size: 20, color: color),
              ),
            IconButton(
              tooltip: _open ? 'Recolher' : 'Expandir',
              onPressed: () => setState(() => _open = !_open),
              icon: Icon(_open ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded, size: 22, color: kAlnTextSec),
            ),
          ]),
          if (_open) ...[
            if (items.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: ImobEmptyHint('Nenhum item ainda.'),
              )
            else
              for (final item in items) _ItemTile(item: item, type: type, onEdit: widget.onEdit, onRemove: widget.onRemove),
          ],
        ]),
      );
  }
}

class _ItemTile extends StatelessWidget {
  final BizLayerItem item;
  final LayerItemType type;
  final ValueChanged<BizLayerItem> onEdit;
  final ValueChanged<BizLayerItem> onRemove;
  const _ItemTile({required this.item, required this.type, required this.onEdit, required this.onRemove});

  @override
  Widget build(BuildContext context) {
    final statusColor = _kStatusColors[item.status] ?? kAlnTextSec;
    final labels = {for (final f in type.fields) f.key: f.label};
    final attrs = userAttrs(item.attrs).entries.where((e) => e.value.trim().isNotEmpty).take(4).toList();

    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => onEdit(item),
      child: Container(
        margin: const EdgeInsets.only(top: 8),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: const Color(0xFF0B0D13),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: kAlnBorder),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(item.name, style: alnText(13.5, weight: FontWeight.w700))),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: statusColor.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(bizLayerItemStatuses[item.status] ?? item.status,
                  style: alnText(10.5, weight: FontWeight.w700, color: statusColor)),
            ),
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert_rounded, size: 18, color: kAlnTextSec),
              onSelected: (v) => v == 'edit' ? onEdit(item) : onRemove(item),
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'edit', child: Text('Editar')),
                PopupMenuItem(value: 'remove', child: Text('Excluir')),
              ],
            ),
          ]),
          if (item.description.isNotEmpty)
            Text(item.description, maxLines: 2, overflow: TextOverflow.ellipsis, style: alnText(12, color: kAlnTextSec)),
          if (attrs.isNotEmpty || item.owner.isNotEmpty) ...[
            const SizedBox(height: 6),
            Wrap(spacing: 12, runSpacing: 4, children: [
              if (item.owner.isNotEmpty) _Attr('Responsável', item.owner),
              for (final e in attrs) _Attr(labels[e.key] ?? e.key, e.value),
            ]),
          ],
        ]),
      ),
    );
  }
}

class _Attr extends StatelessWidget {
  final String label;
  final String value;
  const _Attr(this.label, this.value);

  @override
  Widget build(BuildContext context) => ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 320),
        child: Text.rich(
          TextSpan(children: [
            TextSpan(text: '$label: ', style: alnText(11.5, color: kAlnTextSec)),
            TextSpan(text: value, style: alnText(11.5, weight: FontWeight.w600)),
          ]),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      );
}

class _BusinessAgents extends ConsumerWidget {
  final BizInfra infra;
  final BusinessData data;
  const _BusinessAgents({required this.infra, required this.data});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final moduleIds = data.connections.where((c) => c.infrastructureId == infra.id).map((c) => c.moduleId).toSet();
    final agents = data.agents.where((a) => moduleIds.contains(a.moduleId)).toList();
    Future<void> open([BizAgent? agent]) async {
      await showDialog<void>(context: context, builder: (_) => BizAgentDialog(agent: agent));
      ref.invalidate(businessProvider);
    }

    return ImobSection(
      title: 'Agentes de Negócio ligados a esta infra',
      subtitle: 'Agentes cujo módulo está encaixado na infraestrutura',
      icon: Icons.psychology_rounded,
      color: const Color(0xFFA78BFA),
      onEdit: () => open(),
      child: agents.isEmpty
          ? const ImobEmptyHint(
              'Nenhum agente de Negócio ligado a um módulo desta infra. Use "Editar" para criar um e escolha um módulo '
              'encaixado aqui, ou cadastre o agente direto no inventário acima (tipo Agente).',
            )
          : Column(children: [
              for (final a in agents)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  onTap: () => open(a),
                  leading: const Icon(Icons.smart_toy_outlined, color: Color(0xFFA78BFA)),
                  title: Text(a.name, style: alnText(13.5, weight: FontWeight.w700)),
                  subtitle: Text(
                    [a.roleDescription, a.moduleName, a.status].where((s) => s.trim().isNotEmpty).join(' · '),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: alnText(11.5, color: kAlnTextSec),
                  ),
                ),
            ]),
    );
  }
}

/// Integração real ImobApp → Imob Sites: números lidos da base viva (todos os corretores somados).
class _AppToSitesIntegration extends ConsumerStatefulWidget {
  final BizInfra infra;
  final BusinessData data;
  const _AppToSitesIntegration({required this.infra, required this.data});

  @override
  ConsumerState<_AppToSitesIntegration> createState() => _AppToSitesIntegrationState();
}

class _AppToSitesIntegrationState extends ConsumerState<_AppToSitesIntegration> {
  static const _ok = Color(0xFF34D399);
  static const _warn = Color(0xFFF59E0B);
  static const _bad = Color(0xFFF87171);

  bool _testing = false;
  ImobCatalogTest? _test;
  String? _testError;

  Future<void> _runTest() async {
    setState(() {
      _testing = true;
      _testError = null;
    });
    try {
      final r = await ref.read(imobGrowthRepositoryProvider).adminTestCatalog();
      if (mounted) setState(() => _test = r);
    } catch (_) {
      if (mounted) setState(() => _testError = 'Não foi possível executar o teste.');
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  (String, Color) _contractText(ContractLink l) => switch (l.state) {
        ContractState.linked => (
            '${l.providers.map((m) => m.name).join(', ')} → ${l.consumers.map((m) => m.name).join(', ')}',
            _ok,
          ),
        ContractState.missingProvider => (
            '${l.consumers.map((m) => m.name).join(', ')} precisa disto, mas nenhum módulo conectado entrega',
            _bad,
          ),
        ContractState.noConsumer => (
            '${l.providers.map((m) => m.name).join(', ')} entrega, mas nenhum módulo conectado usa',
            _warn,
          ),
        ContractState.idle => ('Nenhum módulo conectado nesta infra usa esta capacidade', kAlnTextSec),
      };

  Widget _contract() {
    final links = resolveContracts(widget.data, widget.infra.id).where((l) => l.state != ContractState.idle).toList();
    if (links.isEmpty) {
      return const ImobEmptyHint('Conecte o ImobApp e o Imob Sites nesta infra para ver o contrato de dados.');
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (final l in links)
        Builder(builder: (_) {
          final (text, color) = _contractText(l);
          return Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(l.state == ContractState.linked ? Icons.check_circle_rounded : Icons.error_outline_rounded,
                  size: 15, color: color),
              const SizedBox(width: 6),
              Expanded(
                child: Text('${l.capability.label}: $text', style: alnText(12, color: color)),
              ),
            ]),
          );
        }),
    ]);
  }

  Widget _testResult() {
    if (_testing) return const Padding(padding: EdgeInsets.only(top: 8), child: LinearProgressIndicator());
    final err = _testError;
    if (err != null) return Text(err, style: alnText(12, color: _bad));
    final t = _test;
    if (t == null) return const SizedBox.shrink();
    return Row(children: [
      Icon(t.ok ? Icons.check_circle_rounded : Icons.cancel_rounded, size: 16, color: t.ok ? _ok : _bad),
      const SizedBox(width: 6),
      Expanded(
        child: Text(
          t.ok
              ? 'Catálogo OK: o site de "${t.slug}" serve ${t.served} de ${t.expected} imóveis (${t.ms} ms).'
              : 'Falhou: ${t.reason}',
          style: alnText(12, color: t.ok ? _ok : _bad),
        ),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(imobIntegrationStatusProvider);
    return ImobSection(
      title: 'Integração: ImobApp → Imob Sites',
      subtitle: 'Imóveis cadastrados no app que o site já exibe (todos os corretores)',
      icon: Icons.sync_alt_rounded,
      color: _ok,
      onEdit: () => ref.invalidate(imobIntegrationStatusProvider),
      child: async.when(
        loading: () => const Padding(padding: EdgeInsets.all(8), child: LinearProgressIndicator()),
        error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(imobIntegrationStatusProvider), compact: true),
        data: (s) {
          if (s.inApp == 0) return const ImobEmptyHint('Nenhum imóvel cadastrado no ImobApp ainda.');
          final alerts = <String>[
            if (s.blockedBySite > 0) '${s.blockedBySite} imóvel(is) de corretor com site desligado ou inativo',
            if (s.noPhoto > 0) '${s.noPhoto} sem foto',
            if (s.noPrice > 0) '${s.noPrice} sem preço (aparece como "Consulte")',
          ];
          Widget stat(String label, int n, Color c) => Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: c.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: c.withValues(alpha: 0.4)),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('$n', style: alnText(18, weight: FontWeight.w800, color: c)),
                  Text(label, style: alnText(11, color: kAlnTextSec)),
                ]),
              );
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(spacing: 8, runSpacing: 8, children: [
              stat('no app', s.inApp, kAlnTextSec),
              stat('no site', s.onSite, _ok),
              stat('ocultos', s.hidden, kAlnTextSec),
              stat('corretores com site', s.tenantsWithSite, _ok),
              stat('leads (30 dias)', s.leads30d, const Color(0xFF38BDF8)),
              stat('cliques WhatsApp (30 dias)', s.whatsapp30d, const Color(0xFF38BDF8)),
            ]),
            if (alerts.isNotEmpty) ...[
              const SizedBox(height: 10),
              for (final a in alerts)
                Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Row(children: [
                    const Icon(Icons.warning_amber_rounded, size: 15, color: _warn),
                    const SizedBox(width: 6),
                    Expanded(child: Text(a, style: alnText(12, color: _warn))),
                  ]),
                ),
            ],
            const SizedBox(height: 12),
            Text('CONTRATO DE DADOS', style: alnText(10.5, weight: FontWeight.w800, color: kAlnTextSec, spacing: 1.2)),
            const SizedBox(height: 6),
            _contract(),
            const SizedBox(height: 8),
            Row(children: [
              OutlinedButton.icon(
                onPressed: _testing ? null : _runTest,
                icon: const Icon(Icons.science_outlined, size: 16),
                label: const Text('Testar integração'),
              ),
              const SizedBox(width: 12),
              Expanded(child: _testResult()),
            ]),
          ]);
        },
      ),
    );
  }
}

class _SyncedSources extends StatelessWidget {
  final BizInfra infra;
  const _SyncedSources({required this.infra});

  @override
  Widget build(BuildContext context) => ImobSection(
        title: 'Fontes sincronizadas',
        subtitle: 'Dados de produto puxados automaticamente para esta infra',
        icon: Icons.cloud_sync_outlined,
        color: const Color(0xFF38BDF8),
        onEdit: () => showDialog<void>(
          context: context,
          builder: (_) => BusinessDataDialog(infrastructureId: infra.id, name: infra.name),
        ),
        child: ImobEmptyHint(
          infra.dataSources.isEmpty
              ? 'Nenhuma fonte sincronizada. Use "Editar" para conectar.'
              : '${infra.dataSources.length} fonte(s) conectada(s). Use "Editar" para ver e sincronizar.',
        ),
      );
}

class _PlanDialog extends StatefulWidget {
  final BizLayerSpec spec;
  final BizLayerPlan plan;
  final Color color;
  const _PlanDialog({required this.spec, required this.plan, required this.color});

  @override
  State<_PlanDialog> createState() => _PlanDialogState();
}

class _PlanDialogState extends State<_PlanDialog> {
  late String _status = widget.plan.status;
  late final _plan = TextEditingController(text: widget.plan.plan);
  late final _owner = TextEditingController(text: widget.plan.owner);
  late final _evidence = TextEditingController(text: widget.plan.evidence);
  String? _error;

  @override
  void dispose() {
    _plan.dispose();
    _owner.dispose();
    _evidence.dispose();
    super.dispose();
  }

  void _submit() {
    final plan = _plan.text.trim(), owner = _owner.text.trim(), evidence = _evidence.text.trim();
    if (_status != 'pendente' && plan.isEmpty) {
      return setState(() => _error = 'Descreva o plano para sair de "Pendente".');
    }
    if (_status == 'validada' && (owner.isEmpty || evidence.isEmpty)) {
      return setState(() => _error = 'Para validar, informe responsável e evidência.');
    }
    Navigator.pop(
      context,
      BizLayerPlan(status: _status, plan: plan, owner: owner, evidence: evidence, items: widget.plan.items),
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        backgroundColor: kAlnSurface,
        title: Text('Plano · ${widget.spec.name}', style: alnText(16, weight: FontWeight.w800)),
        content: SizedBox(
          width: 520,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              DropdownButtonFormField<String>(
                initialValue: _status,
                decoration: const InputDecoration(labelText: 'Estágio'),
                items: [
                  for (final e in bizLayerStatuses.entries) DropdownMenuItem(value: e.key, child: Text(e.value)),
                ],
                onChanged: (v) => setState(() => _status = v ?? _status),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _plan,
                minLines: 3,
                maxLines: 6,
                maxLength: 4000,
                decoration: const InputDecoration(labelText: 'Plano', alignLabelWithHint: true),
              ),
              TextField(
                controller: _owner,
                maxLength: 160,
                decoration: const InputDecoration(labelText: 'Responsável'),
              ),
              TextField(
                controller: _evidence,
                minLines: 2,
                maxLines: 4,
                maxLength: 4000,
                decoration: const InputDecoration(labelText: 'Evidência', alignLabelWithHint: true),
              ),
              if (_error != null) Text(_error!, style: alnText(12, color: Colors.redAccent)),
            ]),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: widget.color, foregroundColor: Colors.black),
            onPressed: _submit,
            child: const Text('Salvar'),
          ),
        ],
      );
}

class _ItemDialog extends StatefulWidget {
  final String layerId;
  final BizLayerItem? item;
  final String? presetType;
  final Color color;
  const _ItemDialog({required this.layerId, required this.item, required this.presetType, required this.color});

  @override
  State<_ItemDialog> createState() => _ItemDialogState();
}

class _ItemDialogState extends State<_ItemDialog> {
  late final _types = layerItemTypes(widget.layerId);
  late String _typeId = widget.item?.type ?? widget.presetType ?? _types.first.id;
  late String _status = widget.item?.status ?? 'planejado';
  late final _name = TextEditingController(text: widget.item?.name);
  late final _owner = TextEditingController(text: widget.item?.owner);
  late final _description = TextEditingController(text: widget.item?.description);
  final Map<String, TextEditingController> _attrCtrls = {};
  late final Map<String, String> _attrValues = {...?widget.item?.attrs};
  String? _error;

  LayerItemType? get _type => layerItemType(widget.layerId, _typeId);

  TextEditingController _ctrl(String key) =>
      _attrCtrls.putIfAbsent(key, () => TextEditingController(text: _attrValues[key]));

  @override
  void dispose() {
    _name.dispose();
    _owner.dispose();
    _description.dispose();
    for (final c in _attrCtrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _submit() {
    final name = _name.text.trim();
    if (name.isEmpty) return setState(() => _error = 'Informe o nome.');
    final attrs = <String, String>{..._attrValues};
    for (final e in _attrCtrls.entries) {
      attrs[e.key] = e.value.text.trim();
    }
    // Mantém só os campos do tipo atual (ou todos, se o tipo saiu do catálogo) e as ligações do mapa.
    final allowed = _type?.fields.map((f) => f.key).toSet();
    if (allowed != null) attrs.removeWhere((k, _) => !allowed.contains(k) && !kLinkAttrKeys.contains(k));
    attrs.removeWhere((_, v) => v.trim().isEmpty);

    final base = widget.item ?? BizLayerItem(type: _typeId, name: name);
    Navigator.pop(
      context,
      BizLayerItem(
        id: base.id,
        type: _typeId,
        name: name,
        description: _description.text.trim(),
        owner: _owner.text.trim(),
        status: _status,
        attrs: attrs,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final type = _type;
    return AlertDialog(
      backgroundColor: kAlnSurface,
      title: Text(widget.item == null ? 'Novo item' : 'Editar item', style: alnText(16, weight: FontWeight.w800)),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (widget.item == null)
              DropdownButtonFormField<String>(
                initialValue: _typeId,
                decoration: const InputDecoration(labelText: 'Tipo'),
                items: [
                  for (final t in _types)
                    DropdownMenuItem(
                      value: t.id,
                      child: Row(children: [
                        Icon(t.icon, size: 16, color: widget.color),
                        const SizedBox(width: 8),
                        Text(t.label),
                      ]),
                    ),
                ],
                onChanged: (v) => setState(() => _typeId = v ?? _typeId),
              )
            else
              Text('Tipo: ${type?.label ?? _typeId}', style: alnText(12, color: kAlnTextSec)),
            const SizedBox(height: 10),
            TextField(controller: _name, maxLength: 160, decoration: const InputDecoration(labelText: 'Nome')),
            Row(children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _status,
                  decoration: const InputDecoration(labelText: 'Status'),
                  items: [
                    for (final e in bizLayerItemStatuses.entries) DropdownMenuItem(value: e.key, child: Text(e.value)),
                  ],
                  onChanged: (v) => setState(() => _status = v ?? _status),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(controller: _owner, decoration: const InputDecoration(labelText: 'Responsável')),
              ),
            ]),
            const SizedBox(height: 10),
            for (final f in type?.fields ?? const <LayerItemField>[]) ...[
              if (f.options.isNotEmpty)
                DropdownButtonFormField<String>(
                  initialValue: f.options.contains(_attrValues[f.key]) ? _attrValues[f.key] : null,
                  decoration: InputDecoration(labelText: f.label),
                  items: [for (final o in f.options) DropdownMenuItem(value: o, child: Text(o))],
                  onChanged: (v) => setState(() {
                    _attrValues[f.key] = v ?? '';
                    _attrCtrls.remove(f.key)?.dispose();
                  }),
                )
              else
                TextField(
                  controller: _ctrl(f.key),
                  minLines: f.multiline ? 2 : 1,
                  maxLines: f.multiline ? 6 : 1,
                  maxLength: 1000,
                  decoration: InputDecoration(
                    labelText: f.label,
                    hintText: f.hint.isEmpty ? null : f.hint,
                    alignLabelWithHint: f.multiline,
                    counterText: '',
                  ),
                ),
              const SizedBox(height: 8),
            ],
            TextField(
              controller: _description,
              minLines: 2,
              maxLines: 5,
              maxLength: 2000,
              decoration: const InputDecoration(labelText: 'Observações', alignLabelWithHint: true),
            ),
            if (_error != null) Text(_error!, style: alnText(12, color: Colors.redAccent)),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: widget.color, foregroundColor: Colors.black),
          onPressed: _submit,
          child: const Text('Salvar'),
        ),
      ],
    );
  }
}
