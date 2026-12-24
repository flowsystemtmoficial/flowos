/// Ligações entre as peças de uma infraestrutura (Mapa de Conexões): leitura, gravação e diagnóstico.
///
/// As ligações ficam nos `attrs` dos próprios itens das camadas, sem tabela nova:
/// - `liga`, `liga2`, `liga3`: ligações que saem do item, como lista JSON `[destino, rótulo, jornadas, ia]`;
/// - `recebe`: ligações que chegam de um módulo (módulo não tem `attrs`), `[origem, rótulo, jornadas, ia]`.
library;

import 'dart:convert';

import 'business.dart';
import 'business_layers.dart';
import 'imob_infra_layer_catalog.dart';

/// Prefixo do id de um módulo encaixado (`mod:<id da conexão>`).
const kModuleNodePrefix = 'mod:';

const _kOutKeys = ['liga', 'liga2', 'liga3'];
const _kInKey = 'recebe';

/// Chaves de `attrs` reservadas às ligações: não são campos do item.
const kLinkAttrKeys = {'liga', 'liga2', 'liga3', 'recebe'};

/// Limite do servidor por atributo (`servidor/src/business/layers.js`).
const _kAttrLimit = 1000;
const kLinkLabelMax = 40;
const kLinkJourneyMax = 60;

/// Atributos visíveis de um item (sem as ligações).
Map<String, String> userAttrs(Map<String, String> attrs) => {
      for (final e in attrs.entries)
        if (!kLinkAttrKeys.contains(e.key)) e.key: e.value,
    };

/// Só as ligações de um item, para preservá-las quando os outros atributos são regravados.
Map<String, String> linkAttrs(Map<String, String> attrs) => {
      for (final e in attrs.entries)
        if (kLinkAttrKeys.contains(e.key)) e.key: e.value,
    };

class InfraLink {
  final String from, to, label;

  /// Nomes das jornadas em que a ligação entra, separados por `|`.
  final String journey;

  /// Criada pela importação da IA (pode ser substituída numa nova importação).
  final bool ai;

  const InfraLink(this.from, this.to, {this.label = '', this.journey = '', this.ai = false});

  List<String> get journeys => [
        for (final j in journey.split('|'))
          if (j.trim().isNotEmpty) j.trim(),
      ];

  bool sameEnds(InfraLink o) => o.from == from && o.to == to;
}

String clipText(String s, int max) {
  final t = s.trim().replaceAll(RegExp(r'\s+'), ' ');
  return t.length <= max ? t : t.substring(0, max).trim();
}

/// Junta duas listas de jornadas sem repetir, respeitando o limite.
String mergeJourneys(String a, String b) {
  final out = <String>[];
  for (final j in '$a|$b'.split('|')) {
    final t = j.trim();
    if (t.isEmpty || out.any((o) => o.toLowerCase() == t.toLowerCase())) continue;
    if ([...out, t].join('|').length > kLinkJourneyMax) break;
    out.add(t);
  }
  return out.join('|');
}

List<InfraLink> _decode(String? raw, InfraLink Function(String other, String label, String journey, bool ai) make) {
  if (raw == null || raw.isEmpty) return const [];
  try {
    final list = jsonDecode(raw);
    if (list is! List) return const [];
    return [
      for (final e in list)
        if (e is List && e.isNotEmpty)
          make('${e[0]}', e.length > 1 ? '${e[1]}' : '', e.length > 2 ? '${e[2]}' : '', e.length > 3 && e[3] == 1),
    ];
  } on FormatException {
    return const [];
  }
}

List<InfraLink> _linksOf(BizLayerItem item) => [
      for (final key in _kOutKeys)
        ..._decode(item.attrs[key], (to, l, j, ai) => InfraLink(item.id, to, label: l, journey: j, ai: ai)),
      ..._decode(item.attrs[_kInKey], (from, l, j, ai) => InfraLink(from, item.id, label: l, journey: j, ai: ai)),
    ];

/// Distribui as ligações em blocos JSON de até [_kAttrLimit] caracteres.
List<String> _pack(List<List<Object>> rows, int maxChunks, String itemName) {
  final chunks = <String>[];
  var current = <List<Object>>[];
  for (final row in rows) {
    if (current.isNotEmpty && jsonEncode([...current, row]).length > _kAttrLimit) {
      chunks.add(jsonEncode(current));
      current = [];
    }
    current.add(row);
  }
  if (current.isNotEmpty) chunks.add(jsonEncode(current));
  if (chunks.length > maxChunks) {
    throw FormatException('O item "$itemName" passou do limite de ligações. Remova algumas antes de criar outras.');
  }
  return chunks;
}

/// Regrava em [items] as ligações de [links]. Devolve null quando nada muda nesta camada.
List<BizLayerItem>? itemsWithLinks(List<BizLayerItem> items, List<InfraLink> links) {
  var changed = false;
  final next = <BizLayerItem>[];
  for (final item in items) {
    final out = [
      for (final l in links)
        if (l.from == item.id) <Object>[l.to, l.label, l.journey, l.ai ? 1 : 0],
    ];
    final incoming = [
      for (final l in links)
        if (l.to == item.id && l.from.startsWith(kModuleNodePrefix)) <Object>[l.from, l.label, l.journey, l.ai ? 1 : 0],
    ];
    final outChunks = _pack(out, _kOutKeys.length, item.name);
    final inChunks = _pack(incoming, 1, item.name);
    final mine = {
      for (var i = 0; i < outChunks.length; i++) _kOutKeys[i]: outChunks[i],
      if (inChunks.isNotEmpty) _kInKey: inChunks.first,
    };
    final old = linkAttrs(item.attrs);
    if (old.length == mine.length && mine.entries.every((e) => old[e.key] == e.value)) {
      next.add(item);
    } else {
      changed = true;
      next.add(item.copyWith(attrs: {...userAttrs(item.attrs), ...mine}));
    }
  }
  return changed ? next : null;
}

class InfraMapNode {
  final String id, layer, name, type, status;
  final bool isModule;
  final List<String> provides, needs;
  const InfraMapNode({
    required this.id,
    required this.layer,
    required this.name,
    required this.status,
    this.type = '',
    this.isModule = false,
    this.provides = const [],
    this.needs = const [],
  });

  bool get isActive => status == 'ativo';
}

/// `viva`: tem algo ativo. `planejada`: só tem coisa parada ou planejada. `vazia`: nada.
enum LayerState { viva, planejada, vazia }

class LayerHealth {
  final int items, activeItems, modules, activeModules, covered, checklist;
  const LayerHealth({
    required this.items,
    required this.activeItems,
    required this.modules,
    required this.activeModules,
    required this.covered,
    required this.checklist,
  });

  LayerState get state => activeItems + activeModules > 0
      ? LayerState.viva
      : items + modules > 0
          ? LayerState.planejada
          : LayerState.vazia;
}

enum FlowState { ok, parcial, rompido }

/// O ciclo da infraestrutura: (origem, destino, verbo).
const kInfraCycle = <(String, String, String)>[
  ('dados', 'inteligencia', 'alimenta'),
  ('inteligencia', 'orquestracao', 'decide'),
  ('orquestracao', 'interface', 'entrega'),
  ('interface', 'dados', 'aprende'),
];

class Bottleneck {
  final String layer, title, action;
  const Bottleneck(this.layer, this.title, this.action);
}

class InfraGraph {
  final List<InfraMapNode> nodes;

  /// Ligações cadastradas (manuais e da IA) entre nós que existem.
  final List<InfraLink> links;

  /// Deduzidas: um módulo entrega (`provides`) o que o outro precisa (`needs`).
  final List<InfraLink> autoLinks;
  final Map<String, LayerHealth> health;

  InfraGraph._(this.nodes, this.links, this.autoLinks, this.health)
      : _byId = {for (final n in nodes) n.id: n};

  final Map<String, InfraMapNode> _byId;

  InfraMapNode? node(String id) => _byId[id];

  factory InfraGraph.build(BizInfra infra, BusinessData data) {
    final nodes = <InfraMapNode>[];
    final raw = <InfraLink>[];
    final health = <String, LayerHealth>{};
    final connections = data.connections.where((c) => c.infrastructureId == infra.id).toList();

    for (final spec in bizLayers) {
      final plan = infra.layers[spec.id] ?? const BizLayerPlan();
      final items = plan.items.where((i) => i.status != 'descontinuado').toList();
      for (final i in items) {
        nodes.add(InfraMapNode(id: i.id, layer: spec.id, name: i.name, type: i.type, status: i.status));
        raw.addAll(_linksOf(i));
      }
      final mods = connections.where((c) => c.layer == spec.id).toList();
      var activeMods = 0;
      for (final c in mods) {
        final module = data.module(c.moduleId);
        final active = c.status == 'ativo' || c.status == 'ativa';
        if (active) activeMods++;
        final name = c.alias.isNotEmpty ? c.alias : (c.moduleName.isNotEmpty ? c.moduleName : (module?.name ?? 'Módulo'));
        nodes.add(InfraMapNode(
          id: '$kModuleNodePrefix${c.id}',
          layer: spec.id,
          name: name,
          status: active ? 'ativo' : 'planejado',
          isModule: true,
          provides: c.provides.isNotEmpty ? c.provides : (module?.provides ?? const []),
          needs: c.needs.isNotEmpty ? c.needs : (module?.needs ?? const []),
        ));
      }
      health[spec.id] = LayerHealth(
        items: items.length,
        activeItems: items.where((i) => i.isActive).length,
        modules: mods.length,
        activeModules: activeMods,
        covered: _covered(spec.id, items),
        checklist: spec.items.length,
      );
    }

    final ids = {for (final n in nodes) n.id};
    final links = <InfraLink>[];
    for (final l in raw) {
      if (l.from != l.to && ids.contains(l.from) && ids.contains(l.to) && !links.any(l.sameEnds)) links.add(l);
    }

    final auto = <InfraLink>[];
    for (final a in nodes.where((n) => n.isModule)) {
      final gives = {for (final p in a.provides) p.trim().toLowerCase(): p.trim()};
      for (final b in nodes.where((n) => n.isModule && n.id != a.id)) {
        final need = b.needs.where((n) => gives.containsKey(n.trim().toLowerCase())).firstOrNull;
        if (need == null) continue;
        final link = InfraLink(a.id, b.id, label: clipText(need, kLinkLabelMax));
        if (!links.any(link.sameEnds)) auto.add(link);
      }
    }
    return InfraGraph._(nodes, links, auto, health);
  }

  /// Quantos itens do checklist da camada o inventário cobre (cada tipo cobre um).
  static int _covered(String layerId, List<BizLayerItem> items) {
    final used = {for (final i in items) i.type};
    return {
      for (final t in layerItemTypes(layerId))
        if (used.contains(t.id)) t.checklistIndex,
    }.length;
  }

  List<InfraLink> get allLinks => [...links, ...autoLinks];

  int linksBetween(String a, String b) => allLinks.where((l) {
        final from = _byId[l.from]?.layer, to = _byId[l.to]?.layer;
        return (from == a && to == b) || (from == b && to == a);
      }).length;

  int linksOfLayer(String layer) =>
      allLinks.where((l) => (_byId[l.from]?.layer == layer) != (_byId[l.to]?.layer == layer)).length;

  FlowState flow(String a, String b) {
    final ha = health[a]!.state, hb = health[b]!.state;
    if (ha == LayerState.vazia || hb == LayerState.vazia) return FlowState.rompido;
    return ha == LayerState.viva && hb == LayerState.viva && linksBetween(a, b) > 0 ? FlowState.ok : FlowState.parcial;
  }

  /// O primeiro ponto que trava o ciclo: camada parada (Dados → Interface, depois Governança)
  /// e, com todas vivas, a primeira passagem sem ligação.
  Bottleneck? get bottleneck {
    for (final spec in bizLayers) {
      switch (health[spec.id]!.state) {
        case LayerState.vazia:
          return Bottleneck(spec.id, '${spec.name} está vazia', 'Cadastre o primeiro item. ${spec.principle}');
        case LayerState.planejada:
          return Bottleneck(spec.id, '${spec.name} sem nada ativo', 'Ative um item ou módulo desta camada. ${spec.principle}');
        case LayerState.viva:
          break;
      }
    }
    for (final (a, b, verb) in kInfraCycle) {
      if (linksBetween(a, b) == 0) {
        return Bottleneck(a, 'Falta ligar ${layerSpec(a).name} a ${layerSpec(b).name}',
            'Na aba Ligações, mostre o que $verb o quê.');
      }
    }
    return null;
  }

  /// Itens ativos que não se ligam a nada.
  List<InfraMapNode> get loose {
    final used = {for (final l in allLinks) ...[l.from, l.to]};
    return [
      for (final n in nodes)
        if (n.isActive && !used.contains(n.id)) n,
    ];
  }

  /// (módulo, necessidade) que nenhum módulo encaixado entrega.
  List<(InfraMapNode, String)> get unmetNeeds {
    final gives = {
      for (final n in nodes)
        for (final p in n.provides) p.trim().toLowerCase(),
    };
    return [
      for (final n in nodes)
        for (final need in n.needs)
          if (need.trim().isNotEmpty && !gives.contains(need.trim().toLowerCase())) (n, need.trim()),
    ];
  }

  List<String> get journeys {
    final out = <String>[];
    for (final l in links) {
      for (final j in l.journeys) {
        if (!out.any((o) => o.toLowerCase() == j.toLowerCase())) out.add(j);
      }
    }
    return out;
  }

  /// Passos de uma jornada em ordem: sai primeiro quem não depende de outro passo.
  List<InfraLink> journeySteps(String name) {
    final pending = [
      for (final l in links)
        if (l.journeys.any((j) => j.toLowerCase() == name.toLowerCase())) l,
    ];
    final out = <InfraLink>[];
    while (pending.isNotEmpty) {
      final reached = {for (final l in out) l.to};
      var next = pending.indexWhere((l) => reached.contains(l.from));
      if (next < 0) next = pending.indexWhere((l) => !pending.any((o) => o.to == l.from));
      out.add(pending.removeAt(next < 0 ? 0 : next));
    }
    return out;
  }

  /// Ligações no caminho antes e depois de [id].
  Set<InfraLink> pathOf(String id) {
    final all = allLinks;
    final out = <InfraLink>{};
    void walk(bool forward) {
      final seen = {id};
      final queue = [id];
      for (var i = 0; i < queue.length; i++) {
        for (final l in all) {
          if ((forward ? l.from : l.to) != queue[i]) continue;
          out.add(l);
          final other = forward ? l.to : l.from;
          if (seen.add(other)) queue.add(other);
        }
      }
    }

    walk(true);
    walk(false);
    return out;
  }
}
