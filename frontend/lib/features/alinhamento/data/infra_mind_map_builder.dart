import 'dart:ui' show Size;

import '../../dashboard/presentation/mindmap_layout.dart' show arrangeMindMap;
import '../presentation/infra_workspace_config.dart';
import 'business.dart';
import 'business_layers.dart';

/// Marcador gravado em `data.source` do mapa para achar o mapa de uma infra (`infra:<key>`).
String infraMindMapSource(InfraWorkspaceConfig cfg) => 'infra:${cfg.key}';

const _layerColors = {
  'dados': '#38BDF8',
  'inteligencia': '#A78BFA',
  'orquestracao': '#F59E0B',
  'interface': '#34D399',
  'governanca': '#F472B6',
};

String _accentHex(InfraWorkspaceConfig cfg) {
  final v = cfg.accent.toARGB32() & 0xFFFFFF;
  return '#${v.toRadixString(16).padLeft(6, '0').toUpperCase()}';
}

String _statusIcon(String status) => switch (status) {
      'ativo' => '🟢',
      'pausado' => '🟡',
      'descontinuado' => '🔴',
      _ => '⚪',
    };

String _clip(String s, [int max = 90]) {
  final t = s.trim().replaceAll(RegExp(r'\s+'), ' ');
  return t.length <= max ? t : '${t.substring(0, max - 1)}…';
}

/// Monta o mapa mental estratégico de uma infraestrutura (raiz → camadas → tipos → itens, mais
/// módulos encaixados). Só ligações pai→filho, como o servidor exige (árvore, ids únicos).
Map<String, dynamic> buildInfraMindMap({
  required BizInfra infra,
  required BusinessData data,
  required InfraWorkspaceConfig cfg,
}) {
  final nodes = <Map<String, dynamic>>[];
  final edges = <Map<String, dynamic>>[];
  var seq = 0;
  String uid(String p) => '${p}_${seq++}';

  void add(String id, String parent, String text, String color,
      {bool bold = false, List<String>? bullets}) {
    nodes.add({
      'id': id,
      'text': text,
      'x': 0.0,
      'y': 0.0,
      'color': color,
      if (bold) 'bold': true,
      if (bullets != null && bullets.isNotEmpty) 'bullets': bullets,
    });
    edges.add({'from': parent, 'to': id});
  }

  final accent = _accentHex(cfg);
  final name = infra.name.isEmpty ? cfg.label : infra.name;
  nodes.add({
    'id': 'root',
    'text': name.trim().toLowerCase() == cfg.label.trim().toLowerCase() ? cfg.label : '${cfg.label}\n$name',
    'x': 0.0,
    'y': 0.0,
    'color': accent,
    'isRoot': true,
    'bold': true,
    if (infra.description.trim().isNotEmpty) 'bullets': [_clip(infra.description, 140)],
  });

  for (final spec in bizLayers) {
    final plan = infra.layers[spec.id] ?? const BizLayerPlan();
    final color = _layerColors[spec.id] ?? accent;
    final layerId = 'layer_${spec.id}';
    final status = bizLayerStatuses[plan.status] ?? plan.status;
    add(
      layerId,
      'root',
      '${spec.name} · ${spec.purpose}\n$status',
      color,
      bold: true,
      bullets: [
        spec.principle,
        if (plan.plan.trim().isNotEmpty) 'Plano: ${_clip(plan.plan, 140)}',
        if (plan.owner.trim().isNotEmpty) 'Responsável: ${plan.owner.trim()}',
      ],
    );

    final byType = <String, List<BizLayerItem>>{};
    for (final i in plan.items) {
      byType.putIfAbsent(i.type.isEmpty ? 'outros' : i.type, () => []).add(i);
    }
    for (final e in byType.entries) {
      final typeId = uid('type_${spec.id}');
      add(typeId, layerId, '${e.key} (${e.value.length})', color, bold: true);
      for (final i in e.value) {
        add(
          i.id.isNotEmpty && !nodes.any((n) => n['id'] == 'item_${i.id}') ? 'item_${i.id}' : uid('item'),
          typeId,
          '${_statusIcon(i.status)} ${_clip(i.name, 70)}',
          color,
          bullets: [if (i.description.trim().isNotEmpty) _clip(i.description, 120)],
        );
      }
    }

    // Módulos encaixados nesta camada.
    final conns = [for (final c in data.connectionsOf(infra.id)) if (c.layer == spec.id) c];
    if (conns.isNotEmpty) {
      final modId = uid('mods_${spec.id}');
      add(modId, layerId, '🧩 Módulos (${conns.length})', color, bold: true);
      for (final c in conns) {
        final mod = data.module(c.moduleId);
        final label = c.alias.isNotEmpty ? c.alias : (c.moduleName.isNotEmpty ? c.moduleName : (mod?.name ?? 'Módulo'));
        add(
          uid('mod'),
          modId,
          '${_statusIcon(c.status == 'ativo' || c.status == 'ativa' ? 'ativo' : '')} ${_clip(label, 70)}',
          color,
          bullets: [
            if (c.provider.isNotEmpty) 'Provedor: ${c.provider}',
            if (c.monthlyCost > 0) 'Custo/mês: R\$ ${c.monthlyCost.toStringAsFixed(2)}',
          ],
        );
      }
    }
  }

  arrangeMindMap(
    nodes,
    edges,
    'logical',
    sizeOf: (n) {
      final bullets = (n['bullets'] as List?)?.length ?? 0;
      final lines = '${n['text']}'.split('\n').length;
      return Size(220, 44.0 + lines * 16 + bullets * 18);
    },
  );

  // Tudo fechado por padrão: só a raiz e as camadas aparecem. Fecha depois do layout para que
  // os filhos já tenham posição quando o nó for aberto.
  final parents = {for (final e in edges) e['from']};
  for (final n in nodes) {
    if (n['isRoot'] != true && parents.contains(n['id'])) n['collapsed'] = true;
  }

  return {
    'nodes': nodes,
    'edges': edges,
    'tools': {
      'layout': 'logical',
      'business': {'infrastructureId': infra.id},
    },
    'folder': 'Infraestrutura & IA',
    'source': infraMindMapSource(cfg),
  };
}
