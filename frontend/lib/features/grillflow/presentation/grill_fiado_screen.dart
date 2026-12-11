import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/config/app_config.dart';
import '../../../core/widgets/flow_header.dart';
import '../../../core/network/convex_client.dart';
import '../core/offline/grill_connectivity_service.dart';
import '../core/offline/grill_offline_providers.dart';
import '../core/offline/grill_sync_engine.dart';
import 'providers/grill_pdv_provider.dart';

const _kTextSec = Color(0xFFC5C6C7);

final grillFiadoProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  ref.watch(grillOfflineOrgBootstrapProvider);
  final orgSlug = await ref.read(grillOrgSlugProvider.future);
  if (orgSlug == null) return [];
  final db = await ref.read(grillLocalDatabaseProvider.future);
  final isOnline = ref.read(grillIsOnlineProvider).maybeWhen(data: (v) => v, orElse: () => true);
  if (!isOnline) {
    final cached = await db.getCache(orgSlug, 'fiado');
    return (cached as List<dynamic>? ?? []).cast<Map<String, dynamic>>();
  }
  try {
    final convex = ref.read(convexClientProvider);
    final result = await convex.query('grill:accountsReceivable:list', <String, dynamic>{});
    final list = (result as List<dynamic>? ?? []).cast<Map<String, dynamic>>();
    await db.setCache(orgSlug, 'fiado', list);
    return list;
  } catch (_) {
    final cached = await db.getCache(orgSlug, 'fiado');
    return (cached as List<dynamic>? ?? []).cast<Map<String, dynamic>>();
  }
});

class GrillFiadoScreen extends ConsumerWidget {
  const GrillFiadoScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fiadoAsync = ref.watch(grillFiadoProvider);
    final currency = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');
    final primary = ref.watch(appConfigProvider).primaryColor;

    return Scaffold(
      backgroundColor: const Color(0xFF0B0C10),
      appBar: FlowHeader(
        title: 'Contas a Receber (Fiado)',
        icon: Icons.account_balance_outlined,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white70),
          onPressed: () => context.pop(),
        ),
      ),
      body: fiadoAsync.when(
        data: (items) {
          if (items.isEmpty) {
            return const Center(child: Text('Nenhuma conta em aberto', style: TextStyle(color: _kTextSec)));
          }
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: items.length,
            itemBuilder: (_, i) {
              final item = items[i];
              final amount = (item['amount'] as num?)?.toDouble() ?? 0;
              final paid = (item['amountPaid'] as num?)?.toDouble() ?? 0;
              final remaining = amount - paid;
              return Card(
                color: const Color(0xFF1F2833),
                child: ListTile(
                  title: Text(item['customerName']?.toString() ?? 'Cliente', style: const TextStyle(color: Colors.white)),
                  subtitle: Text('Pendente: ${currency.format(remaining)}', style: const TextStyle(color: _kTextSec)),
                  trailing: ElevatedButton(
                    onPressed: () async {
                      final convex = ref.read(convexClientProvider);
                      await convex.mutation('grill:accountsReceivable:pay', {
                        'id': item['_id'] ?? item['id'],
                        'amount': remaining,
                      });
                      ref.invalidate(grillFiadoProvider);
                    },
                    style: ElevatedButton.styleFrom(backgroundColor: primary),
                    child: const Text('Quitar'),
                  ),
                ),
              );
            },
          );
        },
        loading: () => Center(child: CircularProgressIndicator(color: primary)),
        error: (e, _) => Center(child: Text('$e')),
      ),
    );
  }
}
