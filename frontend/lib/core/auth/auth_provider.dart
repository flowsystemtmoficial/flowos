import 'package:flutter_riverpod/flutter_riverpod.dart';
// import 'package:convex_flutter/convex_flutter.dart';

enum AuthState { initial, authenticated, unauthenticated }

/// Gerencia o estado primário da Autenticação via Clerk
class AuthNotifier extends Notifier<AuthState> {
  @override
  AuthState build() {
    return AuthState.initial;
  }

  // Simulação de login - A ser substituída pelas chamadas reais da API do Clerk
  void login() {
    state = AuthState.authenticated;
  }

  void logout() {
    state = AuthState.unauthenticated;
  }
}

final authProvider = NotifierProvider<AuthNotifier, AuthState>(AuthNotifier.new);

/// Simula o fornecimento do Token JWT do Clerk
final clerkTokenProvider = StateProvider<String?>((ref) => null);

/// Provider simulando a busca do Contexto (Organization/User) vindo do Convex
/// Se returnar nulo/sem organizationId, indicará que é preciso Onboarding
final userContextProvider = FutureProvider<Map<String, dynamic>?>((ref) async {
  // Simularemos aqui que a resposta diz que a pessoa não tem Organization
  await Future.delayed(const Duration(milliseconds: 500));
  return {
    "user": {"name": "Test User"},
    "organizationId": null, 
  };
});

/// Exemplo de Configuração do ConvexClient recebendo injeção do Token JWT do Clerk.
/// Dessa forma, todas as mutations e queries do app são assinadas.
/*
final convexClientProvider = Provider<ConvexClient>((ref) {
  const convexUrl = String.fromEnvironment('CONVEX_URL');
  
  final client = ConvexClient(convexUrl);
  
  // Aqui acoplamos a identidade do Clerk nativamente no cliente do Convex
  client.setAuth(() async {
    final currentToken = ref.read(clerkTokenProvider);
    return currentToken;
  });
  
  return client;
});
*/
