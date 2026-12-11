import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/convex_client.dart';

typedef MemoryRow = Map<String, dynamic>;
typedef MemoryFilter = ({
  String search,
  String category,
  String scope,
  int offset,
});
const memoryCategories = {
  'contexto': 'Contexto',
  'regra_negocio': 'Regra de negócio',
  'decisao': 'Decisão',
  'preferencia': 'Preferência',
  'aprendizado': 'Aprendizado',
  'estrategia': 'Estratégia',
  'tecnico': 'Tecnologia',
};
const memoryScopes = {
  'geral': 'Geral',
  'business': 'Business',
  'financeiro': 'Financeiro',
  'metas': 'Metas',
  'execucao': 'Execução',
  'conhecimento': 'Segundo Cérebro',
  'bemestar': 'Bem-estar',
  'revisao': 'Revisão',
};
const memoryPriorities = {
  'critical': 'Crítica',
  'high': 'Alta',
  'normal': 'Normal',
  'low': 'Baixa',
};
final memoryRepositoryProvider = Provider(
  (ref) => MemoryRepository(ref.watch(convexClientProvider)),
);
final memoryEntriesProvider = FutureProvider.autoDispose
    .family<MemoryRow, MemoryFilter>(
      (ref, filter) => ref.watch(memoryRepositoryProvider).list(filter),
    );

class MemoryRepository {
  final ConvexClient client;
  MemoryRepository(this.client);
  Future<MemoryRow> list(MemoryFilter filter) async =>
      Map<String, dynamic>.from(
        await client.query('ai:triforceMemoryList', {
          'search': filter.search,
          'category': filter.category,
          'scope': filter.scope,
          'offset': filter.offset,
        }),
      );
  Future<void> save(MemoryRow row) async =>
      client.mutation('ai:triforceMemorySave', row);
  Future<void> remove(MemoryRow row) async => client.mutation(
    'ai:triforceMemoryDelete',
    {'id': row['id'], 'revision': row['revision']},
  );
}

String exportMemoryEntries(List<MemoryRow> entries) =>
    const JsonEncoder.withIndent('  ').convert(
      entries
          .map(
            (row) => {
              for (final key in [
                'title',
                'body',
                'category',
                'scope',
                'priority',
                'tags',
                'source',
                'pinned',
                'use_in_mentor',
                'created_at',
                'updated_at',
              ])
                key: row[key],
            },
          )
          .toList(),
    );
