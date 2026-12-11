import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/network/convex_client.dart';
import '../../core/offline/grill_connectivity_service.dart';
import '../../core/offline/grill_offline_providers.dart';
import '../../core/offline/grill_sync_engine.dart';
import 'grill_pdv_provider.dart';

class StrategicData {
  final double totalRevenue;
  final double ticketMedio;
  final int customersServed;
  final List<double> salesByHour; // Array de 24 posições
  final double categoryCarnes;
  final double categoryBebidas;
  final double categoryExtras;

  const StrategicData({
    required this.totalRevenue,
    required this.ticketMedio,
    required this.customersServed,
    required this.salesByHour,
    required this.categoryCarnes,
    required this.categoryBebidas,
    required this.categoryExtras,
  });

  factory StrategicData.fromMap(Map<String, dynamic> map) {
    return StrategicData(
      totalRevenue: (map['totalRevenue'] as num?)?.toDouble() ?? 0.0,
      ticketMedio: (map['ticketMedio'] as num?)?.toDouble() ?? 0.0,
      customersServed: (map['customersServed'] as num?)?.toInt() ?? 0,
      salesByHour: (map['salesByHour'] as List<dynamic>?)
              ?.map((e) => (e as num).toDouble())
              .toList() ??
          List.filled(24, 0.0),
      categoryCarnes: (map['categories']?['carnes'] as num?)?.toDouble() ?? 0.0,
      categoryBebidas: (map['categories']?['bebidas'] as num?)?.toDouble() ?? 0.0,
      categoryExtras: (map['categories']?['extras'] as num?)?.toDouble() ?? 0.0,
    );
  }

  factory StrategicData.empty() {
    return StrategicData(
      totalRevenue: 0.0,
      ticketMedio: 0.0,
      customersServed: 0,
      salesByHour: List.filled(24, 0.0),
      categoryCarnes: 0.0,
      categoryBebidas: 0.0,
      categoryExtras: 0.0,
    );
  }
}

class GrillReportsNotifier extends AutoDisposeAsyncNotifier<StrategicData> {
  @override
  Future<StrategicData> build() async {
    ref.watch(grillOfflineOrgBootstrapProvider);
    final orgSlug = await ref.read(grillOrgSlugProvider.future);
    if (orgSlug == null) return StrategicData.empty();

    final db = await ref.read(grillLocalDatabaseProvider.future);
    final isOnline = ref.read(grillIsOnlineProvider).maybeWhen(data: (v) => v, orElse: () => true);

    if (!isOnline) {
      final cached = await db.getCache(orgSlug, 'reports');
      if (cached is Map && cached['data'] != null) {
        return StrategicData.fromMap(Map<String, dynamic>.from(cached['data'] as Map));
      }
      return StrategicData.empty();
    }

    final convex = ref.read(convexClientProvider);
    try {
      final result = await convex.query('grill:getStrategicData', <String, dynamic>{
        'organizationSlug': orgSlug,
      });
      if (result == null) return StrategicData.empty();
      await db.setCache(orgSlug, 'reports', {
        'data': result,
        'cachedAt': DateTime.now().toIso8601String(),
      });
      return StrategicData.fromMap(result as Map<String, dynamic>);
    } catch (e) {
      final cached = await db.getCache(orgSlug, 'reports');
      if (cached is Map && cached['data'] != null) {
        return StrategicData.fromMap(Map<String, dynamic>.from(cached['data'] as Map));
      }
      return StrategicData.empty();
    }
  }

  Future<void> refresh() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() => build());
  }
}

final grillReportsProvider =
    AutoDisposeAsyncNotifierProvider<GrillReportsNotifier, StrategicData>(
  () => GrillReportsNotifier(),
);
