import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'grill_theme.dart';
import '../core/offline/grill_offline_providers.dart';
import '../core/offline/grill_sync_engine.dart';
import 'widgets/grill_page_scaffold.dart';
import 'providers/grill_pdv_provider.dart';

final grillOpenConflictsProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final orgSlug = await ref.watch(grillOrgSlugProvider.future);
  if (orgSlug == null) return [];
  final db = await ref.watch(grillLocalDatabaseProvider.future);
  return db.openConflicts(orgSlug);
});

class GrillSyncConflictsScreen extends ConsumerWidget {
  const GrillSyncConflictsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final conflictsAsync = ref.watch(grillOpenConflictsProvider);
    final primary = grillPrimary(context);

    return GrillPageScaffold(
      appBar: AppBar(
        title: const Text('Conflitos de sync'),
        backgroundColor: Colors.transparent,
      ),
      body: conflictsAsync.when(
        loading: () => Center(child: CircularProgressIndicator(color: primary)),
        error: (e, _) => Center(child: Text('Erro: $e', style: const TextStyle(color: Colors.white))),
        data: (conflicts) {
          if (conflicts.isEmpty) {
            return const Center(
              child: Text(
                'Nenhum conflito pendente.',
                style: TextStyle(color: Colors.white70, fontSize: 16),
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: conflicts.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final c = conflicts[index];
              final entityType = c['entity_type'] as String? ?? 'mesa';
              final entityId = c['entity_id'] as String? ?? '';
              final local = jsonDecode(c['local_json'] as String? ?? '{}') as Map<String, dynamic>;
              final server = jsonDecode(c['server_json'] as String? ?? '{}') as Map<String, dynamic>;

              return Card(
                color: const Color(0xFF1F2833),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '$entityType $entityId alterado em outro aparelho',
                        style: TextStyle(color: primary, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      Text('Local: ${local.toString()}', style: const TextStyle(color: Colors.white70, fontSize: 12)),
                      Text('Servidor: ${server.toString()}', style: const TextStyle(color: Colors.white70, fontSize: 12)),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () async {
                                final db = await ref.read(grillLocalDatabaseProvider.future);
                                await db.resolveConflict(c['id'] as int, useServer: true);
                                ref.invalidate(grillOpenConflictsProvider);
                                ref.invalidate(grillPdvProvider);
                              },
                              child: const Text('Usar servidor'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(backgroundColor: primary),
                              onPressed: () async {
                                final db = await ref.read(grillLocalDatabaseProvider.future);
                                await db.resolveConflict(c['id'] as int, useServer: false);
                                ref.invalidate(grillOpenConflictsProvider);
                              },
                              child: const Text('Manter local', style: TextStyle(color: Colors.white)),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
