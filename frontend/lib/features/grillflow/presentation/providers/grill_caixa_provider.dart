import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/models/caixa_model.dart';
import '../../../../core/network/convex_client.dart';

final grillCaixaProvider = AutoDisposeAsyncNotifierProvider<GrillCaixaNotifier, CaixaModel?>(
  GrillCaixaNotifier.new,
);

class GrillCaixaNotifier extends AutoDisposeAsyncNotifier<CaixaModel?> {
  Timer? _timer;

  @override
  Future<CaixaModel?> build() async {
    // Configura o polling (se ainda não existir)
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
      ref.invalidateSelf();
    } catch (e) {
      rethrow;
    }
  }
}
