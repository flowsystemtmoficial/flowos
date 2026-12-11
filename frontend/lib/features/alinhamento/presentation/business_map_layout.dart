import 'package:flutter/material.dart';

const bizNodeSize = Size(244, 172);
const bizMapColors = [
  Color(0xFF5EDCE3),
  Color(0xFFFF8B79),
  Color(0xFFFFD176),
  Color(0xFF8BAAFF),
  Color(0xFF6AE2B1),
];

int bizStageLane(String id) => switch (id) {
  'quente' ||
  'agendamento' ||
  'call' ||
  'proposta' ||
  'fechamento' ||
  'followup' => 1,
  'morno' || 'conteudo' => 2,
  'frio' || 'nutricao' => 3,
  'ganho' => 4,
  _ => 0,
};

class BizMapLayout {
  final Map<String, Offset> positions;
  final Size size;
  final Offset origin;
  const BizMapLayout(this.positions, this.size, [this.origin = Offset.zero]);

  Offset worldPosition(String id) => positions[id]! - origin;

  factory BizMapLayout.fromPositions(Map<String, Offset> worldPositions) {
    var minX = 0.0, minY = 0.0;
    for (final point in worldPositions.values) {
      if (point.dx < minX) minX = point.dx;
      if (point.dy < minY) minY = point.dy;
    }
    final origin = Offset(minX < 0 ? 80 - minX : 0, minY < 0 ? 80 - minY : 0);
    final positions = {
      for (final entry in worldPositions.entries)
        entry.key: entry.value + origin,
    };
    var width = 600.0, height = 400.0;
    for (final point in positions.values) {
      if (point.dx + 320 > width) width = point.dx + 320;
      if (point.dy + 260 > height) height = point.dy + 260;
    }
    return BizMapLayout(positions, Size(width, height), origin);
  }

  factory BizMapLayout.fromStages(List<Map<String, dynamic>> stages) {
    // The lead template uses distinct lanes so feedback loops stay legible.
    const template = {
      'aquisicao': Offset(40, 430),
      'triagem': Offset(350, 430),
      'crm': Offset(660, 430),
      'quente': Offset(1020, 110),
      'agendamento': Offset(1340, 110),
      'call': Offset(1660, 110),
      'proposta': Offset(1980, 110),
      'fechamento': Offset(2300, 110),
      'ganho': Offset(2620, 110),
      'followup': Offset(2300, 430),
      'morno': Offset(1020, 590),
      'conteudo': Offset(1340, 590),
      'frio': Offset(1020, 940),
      'nutricao': Offset(1340, 940),
    };
    final isLeadMap =
        stages.any((s) => s['id'] == 'crm') &&
        stages.any((s) => s['id'] == 'aquisicao');
    final positions = <String, Offset>{};
    if (isLeadMap) {
      for (final stage in stages) {
        final id = stage['id'].toString();
        if (template.containsKey(id)) positions[id] = template[id]!;
      }
    }
    final incoming = <String>{};
    for (final stage in stages) {
      for (final edge in stage['transitions'] as List? ?? []) {
        incoming.add(edge['to'].toString());
      }
    }
    final roots = stages.where((s) => !incoming.contains(s['id'])).toList();
    final queue = <(String, int)>[
      for (final s in roots) (s['id'].toString(), 0),
    ];
    final seen = <String>{};
    final rows = <int, int>{};
    void place(String id, int depth) {
      if (positions.containsKey(id)) return;
      final row = rows[depth] ?? 0;
      positions[id] = Offset(
        40 + depth * 330.0,
        (isLeadMap ? 1280 : 100) + row * 260.0,
      );
      rows[depth] = row + 1;
    }

    while (queue.isNotEmpty) {
      final (id, depth) = queue.removeAt(0);
      if (!seen.add(id)) continue;
      place(id, depth);
      final matches = stages.where((s) => s['id'] == id);
      if (matches.isEmpty) continue;
      for (final edge in matches.first['transitions'] as List? ?? []) {
        queue.add((edge['to'].toString(), depth + 1));
      }
    }
    for (final stage in stages) {
      place(stage['id'].toString(), 0);
      final saved = stage['position'];
      if (saved is Map && saved['x'] is num && saved['y'] is num) {
        final x = (saved['x'] as num).toDouble();
        final y = (saved['y'] as num).toDouble();
        if (x.isFinite && y.isFinite) {
          positions[stage['id'].toString()] = Offset(
            x.clamp(-10000, 10000),
            y.clamp(-10000, 10000),
          );
        }
      }
    }
    return BizMapLayout.fromPositions(positions);
  }
}
