import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../grill_theme.dart';
import '../../core/offline/grill_connectivity_service.dart';
import '../../core/offline/grill_offline_providers.dart';
import '../../core/offline/grill_sync_engine.dart';

class GrillOfflineBanner extends ConsumerWidget {
  const GrillOfflineBanner({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(grillOfflineOrgBootstrapProvider);
    final onlineAsync = ref.watch(grillIsOnlineProvider);
    final pendingAsync = ref.watch(grillPendingSyncCountProvider);
    final isOnline = onlineAsync.maybeWhen(data: (v) => v, orElse: () => true);
    final pending = pendingAsync.maybeWhen(data: (v) => v, orElse: () => 0);

    if (isOnline && pending == 0) return const SizedBox.shrink();

    final primary = grillPrimary(context);
    final message = isOnline
        ? 'Sincronizando $pending operação(ões) pendente(s)...'
        : 'Modo offline — alterações serão sincronizadas quando a internet voltar'
            '${pending > 0 ? ' ($pending pendente${pending == 1 ? '' : 's'})' : ''}';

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
