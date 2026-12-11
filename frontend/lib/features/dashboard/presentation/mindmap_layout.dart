import 'dart:math' as math;
import 'package:flutter/material.dart';

const mindMapLayouts = {
  'logical': 'Lógico',
  'circular': 'Circular',
  'sets': 'Conjuntos',
  'organization': 'Organograma',
  'timeline': 'Linha do tempo',
  'table': 'Tabela',
};

void arrangeMindMap(
  List<Map<String, dynamic>> nodes,
  List<Map<String, dynamic>> edges,
  String mode, {
  required Size Function(Map<String, dynamic>) sizeOf,
}) {
  if (nodes.isEmpty) return;
  final root = nodes.firstWhere(
    (n) => n['isRoot'] == true,
    orElse: () => nodes.first,
  );
  final byId = {for (final node in nodes) node['id']: node};
  final children = <String, List<String>>{};
  for (final edge in edges) {
    children
        .putIfAbsent(edge['from'] as String, () => [])
        .add(edge['to'] as String);
  }
  final levels = <List<Map<String, dynamic>>>[];
  final visited = <String>{};
  void visit(String id, int depth) {
    final node = byId[id];
    if (node == null || !visited.add(id)) return;
    if (levels.length <= depth) levels.add([]);
    levels[depth].add(node);
    if (node['collapsed'] == true) return;
    for (final child in children[id] ?? <String>[]) {
      visit(child, depth + 1);
    }
  }

  visit(root['id'] as String, 0);
  final width =
      nodes.map(sizeOf).fold<double>(160, (v, s) => math.max(v, s.width)) + 80;
  final height =
      nodes.map(sizeOf).fold<double>(56, (v, s) => math.max(v, s.height)) + 80;
  void place(Map<String, dynamic> node, double x, double y) {
    node['x'] = x;
    node['y'] = y;
  }

  if (mode == 'circular') {
    place(root, 0, 0);
    double radius = 0;
    for (var depth = 1; depth < levels.length; depth++) {
      final row = levels[depth];
      radius = math.max(
        radius + math.max(width, height),
        row.length * math.max(width, height) / (2 * math.pi),
      );
      for (var i = 0; i < row.length; i++) {
        final angle = 2 * math.pi * i / row.length - math.pi / 2;
        place(row[i], radius * math.cos(angle), radius * math.sin(angle));
      }
    }
    return;
  }
  if (mode == 'sets') {
    place(root, 0, 0);
    if (root['collapsed'] == true) return;
    final seen = <String>{root['id'] as String};
    double cursor = width;
    for (final branchId in children[root['id']] ?? <String>[]) {
      final branch = <Map<String, dynamic>>[];
      void collect(String id) {
        final node = byId[id];
        if (node == null || !seen.add(id)) return;
        branch.add(node);
        if (node['collapsed'] != true) {
          for (final child in children[id] ?? <String>[]) {
            collect(child);
          }
        }
      }

      collect(branchId);
      final columns = math.max(1, math.sqrt(branch.length).ceil());
      for (var i = 0; i < branch.length; i++) {
        place(
          branch[i],
          cursor + (i % columns) * width,
          (i ~/ columns) * height,
        );
      }
      cursor += (columns + 1) * width;
    }
    return;
  }
  if (mode == 'timeline') {
    var index = 0;
    for (final row in levels) {
      for (final node in row) {
        place(node, index++ * width, 0);
      }
    }
    return;
  }
  for (var depth = 0; depth < levels.length; depth++) {
    final row = levels[depth];
    for (var i = 0; i < row.length; i++) {
      if (mode == 'organization') {
        place(row[i], (i - (row.length - 1) / 2) * width, depth * height);
      } else {
        place(row[i], depth * width, i * height);
      }
    }
  }
}
