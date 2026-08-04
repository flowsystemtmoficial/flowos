import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../network/convex_client.dart';

/// Serviço para integração entre o Firebase Auth e o Convex
class AuthService {
  final ConvexClient _convex;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  AuthService(this._convex);

  void dispose() {}
  
  /// Realiza o login com o Google
  Future<void> signInWithGoogle() async {
    // Para Web/Desktop, o signInWithProvider funciona muito bem de forma nativa e sem necessidade de ID client extra:
    // Para mobile nativo pode usar signInWithProvider ou signInWithCredential via google_sign_in.
    // Vamos usar a forma universal recomendada pelo firebase_auth atualizado:
    
    try {
      GoogleAuthProvider googleProvider = GoogleAuthProvider();
      googleProvider.addScope('email');
      
      await _auth.signInWithProvider(googleProvider);
    } catch (e) {
      print("Erro ao logar com Google: $e");
      rethrow;
    }
  }

  /// Realiza o logout no Firebase Auth (Convex reflete o estado automaticamente)
  Future<void> logout() async {
    await _auth.signOut();
  }
}

/// Injeta o serviço do Auth->Convex Sync
final authServiceProvider = Provider<AuthService>((ref) {
  final convex = ref.read(convexClientProvider);
  final service = AuthService(convex);
  ref.onDispose(() => service.dispose());
  return service;
});

/// Provider que controla a máquina de estados de Autenticação da UI
final authStateProvider = StateNotifierProvider<AuthNotifier, bool>((ref) {
  final notifier = AuthNotifier(ref);
  
  // Registra o callback de unauthorized no cliente Convex
  final convex = ref.read(convexClientProvider);
  convex.onUnauthorized = () {
    notifier.logout();
  };
  
  return notifier;
});

// Providers de negócio
final hasWorkspaceProvider = StateProvider<bool>((ref) => false);
final needsPasswordChangeProvider = StateProvider<bool>((ref) => false);

class AuthNotifier extends StateNotifier<bool> {
  final Ref ref;
  
  AuthNotifier(this.ref) : super(false) {
    // Inicializa o Listener de authState do Firebase para gerenciar a interface global
    FirebaseAuth.instance.authStateChanges().listen((User? user) async {
      _syncToken(user);
    });

    // NOVIDADE: Escuta mudanças na URL do banco e força nova sincronia do token
    ref.listen(convexUrlProvider, (prev, next) {
      if (prev != next) {
        print('[AuthNotifier] URL do Banco mudou. Re-sincronizando token...');
        _syncToken(FirebaseAuth.instance.currentUser);
      }
    });
  }

  Future<void> _syncToken(User? user) async {
    final currentConvexUrl = ref.read(convexUrlProvider);
    print('[AuthNotifier] Sincronizando token para o banco: $currentConvexUrl');
    
    if (user != null) {
      // Força a renovação do token para garantir que seja válido para o banco atual
      final token = await user.getIdToken(true);
      if (token != null) {
        print('[AuthNotifier] Token obtido do Firebase. Enviando para o Convex...');
        // IMPORTANTE: Pegamos a instância ATUAL do cliente após a mudança da URL
        final convex = ref.read(convexClientProvider);
        convex.setAuth(token);
        
        // Pequeno delay para garantir que o setAuth seja processado internamente
        await Future.delayed(const Duration(milliseconds: 300));
      }
      
      final convex = ref.read(convexClientProvider);
      await _checkAndSetWorkspace(convex);
      state = true;
    } else {
      print('[AuthNotifier] Nenhum usuário logado no Firebase.');
      final convex = ref.read(convexClientProvider);
      convex.setAuth('');
      ref.read(hasWorkspaceProvider.notifier).state = false;
      state = false;
    }
  }

  Future<void> _checkAndSetWorkspace(dynamic convex) async {
    try {
      final contextData = await convex.query("api:getUserContext", <String, dynamic>{});
      if (contextData != null) {
        if (contextData['organization'] != null) {
          ref.read(hasWorkspaceProvider.notifier).state = true;
        } else {
          ref.read(hasWorkspaceProvider.notifier).state = false;
        }

        if (contextData['user']?['needsPasswordChange'] == true) {
          ref.read(needsPasswordChangeProvider.notifier).state = true;
        } else {
          ref.read(needsPasswordChangeProvider.notifier).state = false;
        }
      } else {
        ref.read(hasWorkspaceProvider.notifier).state = false;
        ref.read(needsPasswordChangeProvider.notifier).state = false;
      }
    } catch (e) {
      print("Erro ao checar workspace no Convex: $e");
      ref.read(hasWorkspaceProvider.notifier).state = false;
      ref.read(needsPasswordChangeProvider.notifier).state = false;
    }
  }

  Future<void> logout() async {
    await ref.read(authServiceProvider).logout();
    ref.read(hasWorkspaceProvider.notifier).state = false;
    state = false;
  }
}
