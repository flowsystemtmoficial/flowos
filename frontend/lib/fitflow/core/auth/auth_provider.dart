import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/auth/auth_service.dart' show authStateProvider, authTokenProvider, currentUserProvider;
import '../network/error_handler.dart';
import 'auth_service.dart';
import '../providers/providers.dart';

enum AuthStatus { uninitialized, authenticated, unauthenticated, loading }

/// Estado imutável da autenticação.
@immutable
class AuthState {
  final AuthStatus status;
  final Map<String, dynamic>? currentUser;
  final String? errorMessage;
  final bool isViewingAsStudent;

  const AuthState({
    this.status = AuthStatus.uninitialized,
    this.currentUser,
    this.errorMessage,
    this.isViewingAsStudent = false,
  });

  bool get isLoading =>
      status == AuthStatus.loading || status == AuthStatus.uninitialized;

  AuthState copyWith({
    AuthStatus? status,
    Map<String, dynamic>? currentUser,
    String? errorMessage,
    bool clearUser = false,
    bool clearError = false,
    bool? isViewingAsStudent,
  }) {
    return AuthState(
      status: status ?? this.status,
      currentUser: clearUser ? null : (currentUser ?? this.currentUser),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      isViewingAsStudent: isViewingAsStudent ?? this.isViewingAsStudent,
    );
  }
}

/// Notifier que gerencia o estado de autenticação.
class AuthNotifier extends Notifier<AuthState> {
  @override
  AuthState build() {
    // Escuta reativamente as credenciais unificadas globais do FlowOS
    final globalAuthenticated = ref.watch(authStateProvider);
    final globalToken = ref.watch(authTokenProvider);

    if (globalAuthenticated && globalToken != null && globalToken.isNotEmpty) {
      // Injeta reativamente o token no ConvexClient
      ref.read(convexClientProvider).setToken(globalToken);
      // Carrega os dados de perfil específicos da academia local (FitFlow) em background
      Future.microtask(checkAuth);
      return const AuthState(status: AuthStatus.loading);
    } else {
      // Se deslogou globalmente, desloga localmente também
      return const AuthState(status: AuthStatus.unauthenticated);
    }
  }

  AuthService get _authService => ref.read(authServiceProvider);
  AuthService get authService => _authService;

  Map<String, dynamic>? get currentUser => state.currentUser;
  bool get isViewingAsStudent => state.isViewingAsStudent;
  bool get isLoading => state.isLoading;
  String? get errorMessage => state.errorMessage;
  AuthStatus get status => state.status;

  void setViewingAsStudent(bool value) {
    debugPrint('AuthNotifier: setViewingAsStudent($value)');
    state = state.copyWith(isViewingAsStudent: value);
  }

  Future<void> checkAuth() async {
    debugPrint('AuthNotifier: checkAuth starting...');
    state = state.copyWith(
      status: AuthStatus.loading,
      isViewingAsStudent: false,
    );
    try {
      final user = await _authService.getCurrentUser();
      if (user != null) {
        state = state.copyWith(
          status: AuthStatus.authenticated,
          currentUser: user,
          clearError: true,
        );
        debugPrint('AuthNotifier: status -> authenticated');
      } else {
        state = state.copyWith(
          status: AuthStatus.unauthenticated,
          clearUser: true,
          clearError: true,
        );
        debugPrint('AuthNotifier: status -> unauthenticated');
      }
    } catch (e) {
      debugPrint('AuthNotifier: checkAuth error: $e');
      if (ErrorHandler.isNetworkError(e)) {
        final token = await _authService.getToken();
        final cachedUser = await _authService.getCachedUser();
        if (token != null && cachedUser != null) {
          debugPrint(
            'AuthNotifier: Network error but token and cached user exist. Keeping authenticated.',
          );
          state = state.copyWith(
            status: AuthStatus.authenticated,
            currentUser: cachedUser,
            errorMessage: ErrorHandler.getFriendlyMessage(e),
          );
        } else {
          state = state.copyWith(
            status: AuthStatus.unauthenticated,
            clearUser: true,
            errorMessage: ErrorHandler.getFriendlyMessage(e),
          );
        }
      } else {
        state = state.copyWith(
          status: AuthStatus.unauthenticated,
          clearUser: true,
          errorMessage: ErrorHandler.getFriendlyMessage(e),
        );
      }
    }
  }

  Future<Map<String, dynamic>?> checkLoginStatus({
    required String email,
    String? subdomain,
  }) async {
    state = state.copyWith(clearError: true);
    try {
      return await _authService.checkLoginStatus(
        email: email,
        subdomain: subdomain,
      );
    } catch (e) {
      debugPrint('AuthNotifier: checkLoginStatus error: $e');
      state = state.copyWith(errorMessage: ErrorHandler.getFriendlyMessage(e));
      return null;
    }
  }

  Future<String> login({
    required String email,
    required String password,
    String? subdomain,
  }) async {
    state = state.copyWith(
      status: AuthStatus.loading,
      clearError: true,
      isViewingAsStudent: false,
    );
    try {
      final res = await _authService.login(
        email: email,
        password: password,
        subdomain: subdomain,
      );
      if (res == 'needs_second_factor') {
        state = state.copyWith(status: AuthStatus.unauthenticated); // stop loading
        return 'needs_second_factor';
      }
      
      await checkAuth();
      return state.status == AuthStatus.authenticated ? 'success' : 'error';
    } catch (e) {
      debugPrint('AuthNotifier: Login error: $e');
      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        errorMessage: ErrorHandler.getFriendlyMessage(e),
      );
      return 'error';
    }
  }

  Future<bool> completeSecondFactor(String code) async {
    state = state.copyWith(status: AuthStatus.loading, clearError: true);
    try {
      await _authService.completeSecondFactor(code);
      await checkAuth();
      return state.status == AuthStatus.authenticated;
    } catch (e) {
      debugPrint('AuthNotifier: Complete 2FA error: $e');
      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        errorMessage: ErrorHandler.getFriendlyMessage(e),
      );
      return false;
    }
  }

  Future<bool> loginWithGoogle({
    String? subdomain,
  }) async {
    state = state.copyWith(
      status: AuthStatus.loading,
      clearError: true,
      isViewingAsStudent: false,
    );
    try {
      await _authService.loginWithGoogle(
        subdomain: subdomain,
      );
      await checkAuth();
      return state.status == AuthStatus.authenticated;
    } on MultipleAccountsException {
      state = state.copyWith(status: AuthStatus.unauthenticated);
      rethrow;
    } catch (e) {
      debugPrint('AuthNotifier: Google Login error: $e');
      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        errorMessage: ErrorHandler.getFriendlyMessage(e),
      );
      return false;
    }
  }

  Future<bool> syncGoogleSession(String subdomain) async {
    state = state.copyWith(status: AuthStatus.loading, clearError: true);
    try {
      await _authService.syncGoogleSession(subdomain);
      await checkAuth();
      return state.status == AuthStatus.authenticated;
    } catch (e) {
      debugPrint('AuthNotifier: Sync Google Session error: $e');
      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        errorMessage: ErrorHandler.getFriendlyMessage(e),
      );
      return false;
    }
  }

  Future<bool> sendPasswordResetCode(String email) async {
    state = state.copyWith(status: AuthStatus.loading, clearError: true);
    try {
      await _authService.sendPasswordResetCode(email: email);
      state = state.copyWith(status: AuthStatus.unauthenticated); // just stop loading
      return true;
    } catch (e) {
      debugPrint('AuthNotifier: Send password reset code error: $e');
      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        errorMessage: ErrorHandler.getFriendlyMessage(e),
      );
      return false;
    }
  }

  Future<bool> completePasswordReset({
    required String code,
    required String newPassword,
  }) async {
    state = state.copyWith(status: AuthStatus.loading, clearError: true);
    try {
      await _authService.completePasswordReset(code: code, newPassword: newPassword);
      await checkAuth();
      return state.status == AuthStatus.authenticated;
    } catch (e) {
      debugPrint('AuthNotifier: Complete password reset error: $e');
      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        errorMessage: ErrorHandler.getFriendlyMessage(e),
      );
      return false;
    }
  }

  Future<void> logout() async {
    state = state.copyWith(
      status: AuthStatus.loading,
      isViewingAsStudent: false,
    );
    await ref.read(authStateProvider.notifier).logout();
    state = state.copyWith(
      status: AuthStatus.unauthenticated,
      clearUser: true,
    );
  }

  Future<bool> register({
    required String name,
    required String phone,
    required String email,
    String? birthDate,
    required String password,
    String? ctCode,
    String? subdomain,
    String? categoryId,
    List<String>? categoryIds,
    String? planId,
    String? whatsapp,
    List<String>? modalities,
    bool? isInstructor,
  }) async {
    state = state.copyWith(
      status: AuthStatus.loading,
      clearError: true,
      isViewingAsStudent: false,
    );
    try {
      final token = await _authService.register(
        name: name,
        phone: phone,
        email: email,
        birthDate: birthDate,
        password: password,
        ctCode: ctCode,
        subdomain: subdomain,
        categoryId: categoryId,
        categoryIds: categoryIds,
        planId: planId,
        whatsapp: whatsapp,
        modalities: modalities,
        isInstructor: isInstructor,
      );
      
      // Sincroniza o login no sistema global
      await ref.read(authStateProvider.notifier).loginWithToken(
        token,
        email.toLowerCase().trim(),
        'fitflow_user',
        'fitflow',
      );

      await checkAuth();
      return state.status == AuthStatus.authenticated;
    } catch (e) {
      debugPrint('AuthNotifier: Register error: $e');
      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        errorMessage: ErrorHandler.getFriendlyMessage(e),
      );
      return false;
    }
  }

  Future<bool> registerCtOwner({
    required String name,
    required String phone,
    required String email,
    required String password,
    required String ctName,
    required String subdomain,
  }) async {
    state = state.copyWith(
      status: AuthStatus.loading,
      clearError: true,
      isViewingAsStudent: false,
    );
    try {
      final token = await _authService.registerCtOwner(
        name: name,
        phone: phone,
        email: email,
        password: password,
        ctName: ctName,
        subdomain: subdomain,
      );

      // Sincroniza o login no sistema global
      await ref.read(authStateProvider.notifier).loginWithToken(
        token,
        email.toLowerCase().trim(),
        'fitflow_admin',
        'fitflow',
      );

      await checkAuth();
      return state.status == AuthStatus.authenticated;
    } catch (e) {
      debugPrint('AuthNotifier: RegisterCtOwner error: $e');
      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        errorMessage: ErrorHandler.getFriendlyMessage(e),
      );
      return false;
    }
  }

  Future<bool> completeStudentOnboarding({
    required String birthDate,
    required String planId,
    required List<String> categoryIds,
  }) async {
    state = state.copyWith(status: AuthStatus.loading, clearError: true);
    try {
      await _authService.completeStudentOnboarding(
        birthDate: birthDate,
        planId: planId,
        categoryIds: categoryIds,
      );
      await checkAuth();
      return true;
    } catch (e) {
      debugPrint('AuthNotifier: completeStudentOnboarding error: $e');
      state = state.copyWith(
        status: AuthStatus.authenticated,
        errorMessage: ErrorHandler.getFriendlyMessage(e),
      );
      return false;
    }
  }

  Future<bool> completeStudentOnboardingBypass() async {
    state = state.copyWith(status: AuthStatus.loading, clearError: true);
    try {
      await _authService.completeStudentOnboardingBypass();
      await checkAuth();
      return true;
    } catch (e) {
      debugPrint('AuthNotifier: completeStudentOnboardingBypass error: $e');
      state = state.copyWith(
        status: AuthStatus.authenticated,
        errorMessage: ErrorHandler.getFriendlyMessage(e),
      );
      return false;
    }
  }

  Future<void> deleteAccount() async {
    state = state.copyWith(
      status: AuthStatus.loading,
      isViewingAsStudent: false,
    );
    try {
      await _authService.deleteAccount();
      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        clearUser: true,
      );
    } catch (e) {
      debugPrint('AuthNotifier: Delete account error: $e');
      state = state.copyWith(
        status: AuthStatus.authenticated,
        errorMessage: ErrorHandler.getFriendlyMessage(e),
      );
      rethrow;
    }
  }
}

/// Provider global do estado de autenticação.
final authNotifierProvider =
    NotifierProvider<AuthNotifier, AuthState>(AuthNotifier.new);
