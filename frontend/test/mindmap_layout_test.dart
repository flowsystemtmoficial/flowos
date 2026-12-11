import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flow_os/features/dashboard/presentation/mindmap_layout.dart';

void main() {
  List<Map<String, dynamic>> makeNodes() => [
    {'id': 'root', 'isRoot': true, 'x': 0.0, 'y': 0.0},
    {'id': 'a', 'x': 0.0, 'y': 0.0},
    {'id': 'b', 'x': 0.0, 'y': 0.0},
    {'id': 'c', 'x': 0.0, 'y': 0.0},
    {'id': 'orphan', 'x': -100.0, 'y': -100.0},
  ];
  final edges = <Map<String, dynamic>>[
    {'from': 'root', 'to': 'a'},
    {'from': 'root', 'to': 'b'},
    {'from': 'a', 'to': 'c'},
  ];
  for (final mode in mindMapLayouts.keys.where((m) => m != 'logical')) {
    test('$mode separates large nodes and preserves unconnected ideas', () {
      final nodes = makeNodes();
      arrangeMindMap(nodes, edges, mode, sizeOf: (_) => const Size(400, 300));
      final boxes = nodes
          .take(4)
          .map(
            (n) => Rect.fromCenter(
              center: Offset(n['x'] as double, n['y'] as double),
              width: 400,
              height: 300,
            ),
          )
          .toList();
      for (var i = 0; i < boxes.length; i++) {
        for (var j = i + 1; j < boxes.length; j++) {
          expect(boxes[i].overlaps(boxes[j]), isFalse);
        }
      }
      expect(nodes.last['x'], -100.0);
      expect(nodes.last['y'], -100.0);
    });
    test('$mode leaves collapsed descendants in place', () {
      final nodes = makeNodes();
      nodes[1]['collapsed'] = true;
      nodes[3]['x'] = 123.0;
      arrangeMindMap(nodes, edges, mode, sizeOf: (_) => const Size(160, 56));
      expect(nodes[3]['x'], 123.0);
    });
  }
  test('empty maps and cycles terminate', () {
    arrangeMindMap([], [], 'circular', sizeOf: (_) => const Size(160, 56));
    final nodes = makeNodes();
    arrangeMindMap(
      nodes,
      [
        ...edges,
        {'from': 'c', 'to': 'root'},
      ],
      'circular',
      sizeOf: (_) => const Size(160, 56),
    );
    expect((nodes[3]['x'] as double).isFinite, isTrue);
  });
}
