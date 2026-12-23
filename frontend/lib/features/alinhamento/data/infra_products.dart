import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/auth_service.dart';
import '../../../core/network/convex_client.dart';
import 'infra_mind_map_builder.dart' show findProdutosNode;

/// Produto escrito no mapa mental de uma infra (Produtos → categoria → produto).
class InfraProduct {
  final String id;
  final String name;
  const InfraProduct(this.id, this.name);
}

class InfraProductCategory {
  final String id;
  final String name;
  final List<InfraProduct> products;
  const InfraProductCategory(this.id, this.name, this.products);
}

/// Categorias e produtos de um mapa (`data`). Níveis abaixo do produto ficam só no mapa.
List<InfraProductCategory> infraProductsFromMap(Map data) {
  final nodes = [for (final n in data['nodes'] as List? ?? const []) if (n is Map) n];
  final edges = [for (final e in data['edges'] as List? ?? const []) if (e is Map) e];
  final root = findProdutosNode(nodes, edges);
  if (root == null) return const [];
  final byId = {for (final n in nodes) n['id']: n};

  List<(String, String)> childrenOf(Object? id) => [
        for (final e in edges)
          if (e['from'] == id && byId[e['to']] != null)
            ('${e['to']}', '${byId[e['to']]!['text'] ?? ''}'.trim().split('\n').first.trim()),
      ].where((c) => c.$2.isNotEmpty).toList();

  return [
    for (final (id, name) in childrenOf(root['id']))
      InfraProductCategory(id, name, [for (final (pid, pname) in childrenOf(id)) InfraProduct(pid, pname)]),
  ];
}

/// Produtos de cada infra, por `key`, lidos dos mapas mentais de infraestrutura.
final infraProductsProvider = FutureProvider<Map<String, List<InfraProductCategory>>>((ref) async {
  final token = ref.watch(authTokenProvider);
  if (token == null || token.isEmpty) return const {};
  final list = await ref.read(convexClientProvider).query('aln_mind_maps:list', {'search': 'infra:'}) as List? ?? const [];
  final result = <String, List<InfraProductCategory>>{};
  for (final map in list) {
    if (map is! Map || map['data'] is! Map) continue;
    final data = map['data'] as Map;
    final source = '${data['source'] ?? ''}';
    if (!source.startsWith('infra:')) continue;
    // A lista vem do mais recente para o mais antigo: vale o primeiro mapa de cada infra.
    result.putIfAbsent(source.substring(6), () => infraProductsFromMap(data));
  }
  return result;
});
