import 'package:flutter_test/flutter_test.dart';
import 'package:flow_os/features/alinhamento/data/business.dart';
import 'package:flow_os/features/alinhamento/data/infra_mind_map_builder.dart';
import 'package:flow_os/features/alinhamento/presentation/infra_workspace_config.dart';

void main() {
  const cfg = InfraWorkspaceConfig.growthRestaurante;

  BizInfra infra(Map<String, dynamic> layers) => BizInfra.fromJson({
        'id': 'infra-1',
        'name': 'Growth Restaurante',
        'layers': layers,
      });

  void expectValidTree(Map<String, dynamic> doc) {
    final nodes = (doc['nodes'] as List).cast<Map<String, dynamic>>();
    final edges = (doc['edges'] as List).cast<Map<String, dynamic>>();
    final ids = nodes.map((n) => n['id']).toList();
    expect(ids.toSet().length, ids.length, reason: 'ids únicos');
    final parents = <Object?, Object?>{};
    for (final e in edges) {
      expect(ids, contains(e['from']));
      expect(ids, contains(e['to']));
      expect(parents.containsKey(e['to']), isFalse, reason: 'um pai por nó');
      parents[e['to']] = e['from'];
    }
    expect(nodes.where((n) => n['isRoot'] == true).length, 1);
  }

  test('infra vazia gera raiz + 5 camadas + Produtos', () {
    final doc = buildInfraMindMap(infra: infra({}), data: const BusinessData([], [], []), cfg: cfg);
    expectValidTree(doc);
    expect((doc['nodes'] as List).length, 7);
    expect(doc['source'], 'infra:growth-restaurante');
    expect(((doc['tools'] as Map)['business'] as Map)['infrastructureId'], 'infra-1');
  });

  test('itens do inventário e módulos entram no mapa, com ids únicos', () {
    final i = infra({
      'dados': {
        'status': 'definida',
        'plan': 'Conectar iFood',
        'items': [
          {'id': 'a', 'type': 'fonte', 'name': 'iFood', 'status': 'ativo'},
          {'id': 'a', 'type': 'fonte', 'name': 'iFood (dup)'},
          {'type': 'kpi', 'name': 'Ticket médio'},
        ],
      },
    });
    final data = BusinessData([i], const [], [
      BizConnection.fromJson({'infrastructure_id': 'infra-1', 'module_id': 'm1', 'layer': 'dados', 'module_name': 'CRM'}),
    ]);
    final doc = buildInfraMindMap(infra: i, data: data, cfg: cfg);
    expectValidTree(doc);
    final texts = (doc['nodes'] as List).map((n) => '${(n as Map)['text']}').join('\n');
    expect(texts, contains('iFood'));
    expect(texts, contains('Ticket médio'));
    expect(texts, contains('CRM'));
  });
}
