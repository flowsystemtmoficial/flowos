import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/storage/secure_storage_service.dart';
import '../../../data/models/user_session.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../../data/repositories/demo_auth_repository.dart';

final secureStorageProvider = Provider<SecureStorageService>(
  (ref) => SecureStorageService(),
);

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => DemoAuthRepository(ref.watch(secureStorageProvider)),
);

enum AuthStatus {
  checking,
  authenticated,
  unauthenticated,
}

class AuthState {
  const AuthState({
    required this.status,
    this.session,
    this.isSubmitting = false,
    this.errorMessage,
  });

  final AuthStatus status;
  final UserSession? session;
  final bool isSubmitting;
  final String? errorMessage;

  AuthState copyWith({
    AuthStatus? status,
    UserSession? session,
    bool? isSubmitting,
    String? errorMessage,
    bool clearError = false,
  }) {
    return AuthState(
      status: status ?? this.status,
      session: session ?? this.session,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class AuthNotifier extends StateNotifier<AuthState> {
  AuthNotifier(this._repository)
      : super(const AuthState(status: AuthStatus.checking));

  final AuthRepository _repository;

  Future<void> checkSession() async {
    state = state.copyWith(status: AuthStatus.checking, clearError: true);
    try {
      final session = await _repository.restoreSession();
      if (session != null) {
        state = AuthState(
          status: AuthStatus.authenticated,
          session: session,
        );
      } else {
        state = const AuthState(status: AuthStatus.unauthenticated);
      }
    } catch (_) {
      state = const AuthState(status: AuthStatus.unauthenticated);
    }
  }

  Future<bool> login({
    required String username,
    required String password,
  }) async {
    state = state.copyWith(isSubmitting: true, clearError: true);
    try {
      final session = await _repository.login(
        username: username,
        password: password,
      );
      state = AuthState(
        status: AuthStatus.authenticated,
        session: session,
      );
      return true;
    } on AppException catch (error) {
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: error.message,
      );
      return false;
    } catch (_) {
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: 'Não foi possível entrar no momento. Tente novamente.',
      );
      return false;
    }
  }

  Future<bool> loginDemo() async {
    state = state.copyWith(isSubmitting: true, clearError: true);
    try {
      final session = await _repository.loginDemo();
      state = AuthState(
        status: AuthStatus.authenticated,
        session: session,
      );
      return true;
    } catch (_) {
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: 'Falha ao iniciar sessão de demonstração.',
      );
      return false;
    }
  }

  Future<void> logout() async {
    await _repository.logout();
    state = const AuthState(status: AuthStatus.unauthenticated);
  }
}

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>(
  (ref) => AuthNotifier(ref.watch(authRepositoryProvider)),
);
