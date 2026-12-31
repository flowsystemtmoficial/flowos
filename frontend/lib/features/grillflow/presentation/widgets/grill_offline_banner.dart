import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../grill_theme.dart';
import '../../core/offline/grill_connectivity_service.dart';
import '../../core/offline/grill_offline_providers.dart';
import '../../core/offline/grill_sync_engine.dart';
import '../providers/grill_sync_failures_provider.dart';

class GrillOfflineBanner extends ConsumerWidget {
  const GrillOfflineBanner({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final failures = ref.watch(grillSyncFailuresProvider).valueOrNull ?? const GrillSyncFailures();
    final engine = ref.watch(grillSyncEngineProvider).valueOrNull;
    return ValueListenableBuilder<bool>(
      valueListenable: engine?.lastSyncFailed ?? ValueNotifier(false),
      builder: (context, syncFailed, _) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (failures.failed.isNotEmpty) _RejectedNotice(failures: failures),
          // Fila parada: tocar no aviso mostra o que está preso e o motivo.
          GestureDetector(
            onTap: syncFailed && failures.pending.isNotEmpty
                ? () => context.push('/grillflow/sync-conflicts')
                : null,
            child: _buildStatus(context, ref, syncFailed),
          ),
        ],
      ),
    );
  }

  Widget _buildStatus(BuildContext context, WidgetRef ref, bool syncFailed) {
    ref.watch(grillOfflineOrgBootstrapProvider);
    final onlineAsync = ref.watch(grillIsOnlineProvider);
    final pendingAsync = ref.watch(grillPendingSyncCountProvider);
    final isOnline = !syncFailed && onlineAsync.maybeWhen(data: (v) => v, orElse: () => true);
    final pending = pendingAsync.maybeWhen(data: (v) => v, orElse: () => 0);

    if (isOnline && pending == 0) return const SizedBox.shrink();

    final primary = grillPrimary(context);
    final message = isOnline
        ? 'Sincronizando $pending operação(ões) pendente(s)...'
        : pending > 0
            ? '$pending sem enviar: ainda não chegou à cozinha, avise de boca. Toque para ver.'
            : 'Sem conexão com o servidor. O que for lançado não chega à cozinha até voltar.';

    if (compact) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        color: isOnline ? const Color(0xFF1A2744) : const Color(0xFF3D2200),
        child: Row(
          children: [
            Icon(
              isOnline ? Icons.sync : Icons.cloud_off,
              size: 16,
              color: isOnline ? Colors.lightBlueAccent : Colors.orangeAccent,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                message,
                style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 12),
              ),
            ),
          ],
        ),
      );
    }

    return ColoredBox(
      color: isOnline ? const Color(0xFF1A2744) : const Color(0xFF3D2200),
      child: SafeArea(
        bottom: false,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: (isOnline ? Colors.lightBlueAccent : Colors.orangeAccent)
                    .withValues(alpha: 0.5),
              ),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                isOnline ? Icons.sync : Icons.cloud_off,
                color: isOnline ? Colors.lightBlueAccent : Colors.orangeAccent,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isOnline ? 'Sincronização' : 'Sem conexão',
                      style: TextStyle(
                        color: primary,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      message,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.85),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Operações que o servidor recusou e que ninguém reenviou nem descartou.
class _RejectedNotice extends StatelessWidget {
  const _RejectedNotice({required this.failures});

  final GrillSyncFailures failures;

  String _describe(Map<String, dynamic> row) => [
        grillOutboxAction(row),
        grillOutboxDetail(row, failures.comandaNumbers),
        grillOutboxError(row),
      ].where((part) => part.isNotEmpty).join(' · ');

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: const Color(0xFF5C1414),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'O servidor recusou. Confira com o caixa:',
            style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 120),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final row in failures.failed)
                    Text(_describe(row), style: const TextStyle(color: Colors.white, fontSize: 12)),
                ],
              ),
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () => context.push('/grillflow/sync-conflicts'),
              child: const Text('Ver e resolver', style: TextStyle(color: Colors.white)),
            ),
          ),
        ],
      ),
    );
  }
}
