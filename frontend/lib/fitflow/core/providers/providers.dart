import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/network/convex_client.dart' show convexUrlProvider;
import '../../../core/auth/auth_service.dart' show authTokenProvider;
import '../network/convex_client.dart';
import '../auth/auth_service.dart';
import '../repositories/member_repository.dart';

/// Provider do cliente HTTP do Convex.
final convexClientProvider = Provider<ConvexClient>((ref) {
  final baseUrl = ref.watch(convexUrlProvider);
  final client = ConvexClient(baseUrl: baseUrl);
  final token = ref.watch(authTokenProvider);
  client.setToken(token);
  return client;
});

/// Provider do serviço de autenticação.
final authServiceProvider = Provider<AuthService>((ref) {
  return AuthService(client: ref.watch(convexClientProvider));
});

/// Provider do repositório de membros.
final memberRepositoryProvider = Provider<MemberRepository>((ref) {
  return MemberRepository(client: ref.watch(convexClientProvider));
});


class ModalityIndexNotifier extends StateNotifier<int> {
  ModalityIndexNotifier() : super(0) {
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    state = prefs.getInt('modality_index') ?? 0;
  }

  Future<void> setIndex(int index) async {
    state = index;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('modality_index', index);
  }
}

/// Provider global para controlar a modalidade selecionada no dashboard
/// 0: Geral, 1: Artes Marciais, 2: Musculação
final modalityIndexProvider = StateNotifierProvider<ModalityIndexNotifier, int>((ref) {
  return ModalityIndexNotifier();
});
