import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/models/caixa_model.dart';
import '../../../../core/network/convex_client.dart';
import 'grill_pdv_provider.dart';

final grillCaixaProvider = AutoDisposeAsyncNotifierProvider<GrillCaixaNotifier, CaixaModel?>(
  GrillCaixaNotifier.new,
);

class GrillCaixaNotifier extends AutoDisposeAsyncNotifier<CaixaModel?> {
  Timer? _timer;

  @override
  Future<CaixaModel?> build() async {
    final orgSlug = await ref.watch(grillOrgSlugProvider.future);
    if (orgSlug == null) return null;

    _timer ??= Timer.periodic(const Duration(seconds: 5), (_) {
      ref.invalidateSelf();
    });

    ref.onDispose(() {
      _timer?.cancel();
    });

    return _fetchCaixaStatus();
  }

  Future<CaixaModel?> _fetchCaixaStatus() async {
    try {
      final convex = ref.read(convexClientProvider);
      final result = await convex.query('grill:getCaixa', <String, dynamic>{});
      if (result != null) {
        return CaixaModel.fromJson(result as Map<String, dynamic>);
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  Future<void> abrirCaixa(String openedBy, double initialBalance) async {
    try {
      final convex = ref.read(convexClientProvider);
      await convex.mutation('grill:abrirCaixa', {
        'openedBy': openedBy,
        'initialBalance': initialBalance,
      });
      ref.invalidate(grillCaixaHistoryProvider);
      ref.invalidateSelf();
    } catch (e) {
      rethrow;
    }
  }

  Future<void> fecharCaixa(String caixaId) async {
    try {
      final convex = ref.read(convexClientProvider);
      await convex.mutation('grill:fecharCaixa', {
        'id': caixaId,
      });
      ref.invalidate(grillCaixaHistoryProvider);
      ref.invalidateSelf();
    } catch (e) {
      rethrow;
    }
  }

  Future<void> sangria(double amount, {String? description}) async {
    final convex = ref.read(convexClientProvider);
    await convex.mutation('grill:caixa:sangria', {
      'amount': amount,
      if (description != null) 'description': description,
    });
    ref.invalidateSelf();
  }

  Future<void> suprimento(double amount, {String? description}) async {
    final convex = ref.read(convexClientProvider);
    await convex.mutation('grill:caixa:suprimento', {
      'amount': amount,
      if (description != null) 'description': description,
    });
    ref.invalidateSelf();
  }
}

final grillCaixaMovementsProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final convex = ref.read(convexClientProvider);
  final result = await convex.query('grill:caixa:movements', <String, dynamic>{});
  return (result as List<dynamic>? ?? []).cast<Map<String, dynamic>>();
});

final grillCaixaHistoryProvider = FutureProvider<List<CaixaModel>>((ref) async {
  final convex = ref.read(convexClientProvider);
  final result = await convex.query('grill:caixa:history', <String, dynamic>{});
  return (result as List<dynamic>? ?? [])
      .map((row) => CaixaModel.fromJson(Map<String, dynamic>.from(row as Map)))
      .toList();
});
