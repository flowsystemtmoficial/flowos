import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../network/convex_client.dart';

enum AuthState { initial, authenticated, unauthenticated }

class AuthNotifier extends Notifier<AuthState> {
  @override
  AuthState build() {
    return AuthState.initial;
  }

  void login() {
    state = AuthState.authenticated;
  }

  void logout() {
    state = AuthState.unauthenticated;
  }
}

final authProvider = NotifierProvider<AuthNotifier, AuthState>(AuthNotifier.new);

final userContextProvider = FutureProvider<Map<String, dynamic>?>((ref) async {
  try {
    final convex = ref.read(convexClientProvider);
    final contextData = await convex.query("api:getUserContext", <String, dynamic>{});
    return contextData as Map<String, dynamic>?;
  } catch (e) {
    print("Erro ao buscar contexto do usuário: $e");
    return null;
  }
});
