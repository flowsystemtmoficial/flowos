import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../network/convex_client.dart';
import 'auth_service.dart';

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
  // Assiste ao usuário atual para invalidar o cache na mudança de conta
  final currentUser = ref.watch(currentUserProvider);
  if (currentUser == null) {
    return null;
  }

  try {
    final convex = ref.watch(convexClientProvider);
    final contextData = await convex.query("api:getUserContext", <String, dynamic>{});
    final contextMap = contextData as Map<String, dynamic>?;

    if (contextMap != null) {
      final hasOrg = contextMap['organization'] != null;
      Future.microtask(() {
        ref.read(hasWorkspaceProvider.notifier).state = hasOrg;
      });
    }

    return contextMap;
  } catch (e) {
    print("Erro ao buscar contexto do usuário: $e");
    return null;
  }
});
