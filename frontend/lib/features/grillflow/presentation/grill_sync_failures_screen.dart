import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/offline/grill_sync_engine.dart';
import 'grill_theme.dart';
import 'providers/grill_sync_failures_provider.dart';
import 'widgets/grill_page_scaffold.dart';

class GrillSyncFailuresScreen extends ConsumerWidget {
  const GrillSyncFailuresScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(grillSyncFailuresProvider);
    final primary = grillPrimary(context);
    final engine = ref.watch(grillSyncEngineProvider).valueOrNull;

    return GrillPageScaffold(
      appBar: AppBar(
        title: const Text('Falhas de sincronização'),
        backgroundColor: Colors.transparent,
      ),
      body: async.when(
        loading: () => Center(child: CircularProgressIndicator(color: primary)),
        error: (e, _) => Center(child: Text('Erro: $e', style: const TextStyle(color: Colors.white))),
        data: (data) => ValueListenableBuilder<String?>(
          valueListenable: engine?.lastError ?? ValueNotifier(null),
          builder: (context, lastError, _) {
            if (data.failed.isEmpty && data.pending.isEmpty) {
              return const Center(
                child: Text(
                  'Tudo foi enviado.',
                  style: TextStyle(color: Colors.white70, fontSize: 16),
                ),
              );
            }
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (data.failed.isNotEmpty) ...[
                  _title('Recusadas pelo servidor', primary),
                  for (final row in data.failed)
                    _card(context, ref, row, data.comandaNumbers,
                        error: grillOutboxError(row), canRetry: true, canDiscard: true),
                ],
                if (data.pending.isNotEmpty) ...[
                  _title('Ainda não enviadas', primary),
                  if (lastError != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        'Motivo: $lastError',
                        style: const TextStyle(color: Colors.orangeAccent, fontSize: 13),
                      ),
                    ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () => engine?.syncNow(),
                      icon: const Icon(Icons.sync, size: 18),
                      label: const Text('Tentar enviar agora'),
                    ),
                  ),
                  // Só dá para descartar quando o envio está falhando; senão está a caminho.
                  for (final row in data.pending)
                    _card(context, ref, row, data.comandaNumbers,
                        canRetry: false, canDiscard: lastError != null),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _title(String text, Color color) => Padding(
        padding: const EdgeInsets.only(top: 4, bottom: 8),
        child: Text(text, style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 15)),
      );

  Widget _card(
    BuildContext context,
    WidgetRef ref,
    Map<String, dynamic> row,
    Map<String, int> comandaNumbers, {
    String? error,
    required bool canRetry,
    required bool canDiscard,
  }) {
    final detail = grillOutboxDetail(row, comandaNumbers);
    final id = row['client_mutation_id'] as String;
    final createdAt = DateTime.tryParse('${row['created_at']}');

    return Card(
      color: const Color(0xFF1F2833),
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              [
                grillOutboxAction(row),
                if (createdAt != null) _formatDate(createdAt),
              ].join(' · '),
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
            ),
            if (detail.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(detail, style: const TextStyle(color: Colors.white70, fontSize: 13)),
            ],
            if (error != null) ...[
              const SizedBox(height: 4),
              Text(error, style: const TextStyle(color: Colors.redAccent, fontSize: 13)),
            ],
            if (canRetry || canDiscard) ...[
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (canDiscard)
                    TextButton(
                      onPressed: () async {
                        final ok = await _confirm(
                          context,
                          'Descartar operação?',
                          'Ela não será enviada. Confirme com o caixa se o pedido precisa ser refeito.',
                          'Descartar',
                        );
                        if (!ok) return;
                        final db = await ref.read(grillLocalDatabaseProvider.future);
                        await db.discardOutbox(id);
                        ref.invalidate(grillSyncFailuresProvider);
                      },
                      child: const Text('Descartar', style: TextStyle(color: Colors.white70)),
                    ),
                  if (canRetry) ...[
                    const SizedBox(width: 8),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(backgroundColor: grillPrimary(context)),
                      onPressed: () async {
                        final ok = await _confirm(
                          context,
                          'Reenviar operação?',
                          'Confira antes se a mesa ou comanda ainda é do mesmo cliente '
                              'e se isso já não foi refeito.',
                          'Reenviar',
                        );
                        if (!ok) return;
                        final db = await ref.read(grillLocalDatabaseProvider.future);
                        final engine = await ref.read(grillSyncEngineProvider.future);
                        await db.retryOutbox(id);
                        ref.invalidate(grillSyncFailuresProvider);
                        await engine?.syncNow();
                      },
                      child: const Text('Reenviar', style: TextStyle(color: Colors.white)),
                    ),
                  ],
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  static String _formatDate(DateTime d) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.day)}/${two(d.month)} ${two(d.hour)}:${two(d.minute)}';
  }

  static Future<bool> _confirm(
    BuildContext context,
    String title,
    String message,
    String action,
  ) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF1F2833),
        title: Text(title, style: const TextStyle(color: Colors.white)),
        content: Text(message, style: const TextStyle(color: Colors.white70)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Voltar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(action),
          ),
        ],
      ),
    );
    return result ?? false;
  }
}
