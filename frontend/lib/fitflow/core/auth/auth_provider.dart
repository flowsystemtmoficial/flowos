import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/auth/auth_service.dart' show authStateProvider, authTokenProvider, currentUserProvider;
import '../../../core/auth/auth_provider.dart' show userContextProvider;
import '../../../core/widgets/admin_avatar_button.dart' show profileUpdateProvider;
import '../network/error_handler.dart';
import 'auth_service.dart';
import '../analytics/fitflow_client_tracker.dart';
import 'fitflow_session_bootstrap.dart';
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
  bool _restoreInFlight = false;
  bool _establishingSession = false;

  @override
  AuthState build() {
    ref.listen(authStateProvider, (previous, next) {
      if (!next) {
        state = const AuthState(status: AuthStatus.unauthenticated);
        return;
      }
      if (_establishingSession) return;
      if (state.status == AuthStatus.authenticated && state.currentUser != null) {
        return;
      }
      final token = ref.read(authTokenProvider);
      if (token != null && token.isNotEmpty) {
        ref.read(convexClientProvider).setToken(token);
        unawaited(restoreSessionIfNeeded());
      }
    });

    ref.listen(authTokenProvider, (previous, next) {
      unawaited(_handleGlobalTokenChange(next));
    }, fireImmediately: true);

    final globalToken = ref.read(authTokenProvider);
    final cachedBootstrap = ref.read(fitflowCachedUserBootstrapProvider);

    if (globalToken != null && globalToken.isNotEmpty) {
      ref.read(convexClientProvider).setToken(globalToken);
      if (cachedBootstrap != null) {
        Future.microtask(() => _refreshCurrentUser());
        return AuthState(
          status: AuthStatus.authenticated,
          currentUser: cachedBootstrap,
        );
      }
      Future.microtask(restoreSessionIfNeeded);
      if (state.status == AuthStatus.authenticated && state.currentUser != null) {
        return state;
      }
      return const AuthState(status: AuthStatus.loading);
    }

    return const AuthState(status: AuthStatus.unauthenticated);
  }

  Future<void> _handleGlobalTokenChange(String? token) async {
    final hasToken = token != null && token.isNotEmpty;
    if (!hasToken) {
      if (ref.read(authStateProvider)) {
        return;
      }
      if (state.status != AuthStatus.unauthenticated) {
        state = const AuthState(status: AuthStatus.unauthenticated);
      }
      return;
    }

    ref.read(convexClientProvider).setToken(token);
    if (_establishingSession) return;
    await restoreSessionIfNeeded();
  }

  Future<void> _syncGlobalAuthSession({
    required String token,
    required String email,
    String? role,
  }) async {
    await ref.read(authStateProvider.notifier).loginWithToken(
      token,
      email.toLowerCase().trim(),
      role ?? 'fitflow_user',
      'fitflow',
    );
  }

  Future<bool> _finalizeSession({
    required String token,
    required String email,
    required String globalRole,
  }) async {
    final managedEstablishing = !_establishingSession;
    if (managedEstablishing) _establishingSession = true;
    try {
      await _syncGlobalAuthSession(
        token: token,
        email: email,
        role: globalRole,
      );

      final user = await _authService
          .getCurrentUser()
          .timeout(const Duration(seconds: 20));
      if (user != null) {
        state = AuthState(
          status: AuthStatus.authenticated,
          currentUser: user,
        );
        await _syncGlobalAuthSession(
          token: token,
          email: (user['email'] as String?) ?? email,
          role: user['role'] as String?,
        );
        ref.invalidate(userContextProvider);
        ref.read(profileUpdateProvider.notifier).update((s) => s + 1);
        unawaited(
          FitflowClientTracker.instance.sendHeartbeat(user: user),
        );
        return true;
      }

      final cached = await _authService.getCachedUser();
      if (cached != null) {
        state = AuthState(
          status: AuthStatus.authenticated,
          currentUser: cached,
        );
        unawaited(
          FitflowClientTracker.instance.sendHeartbeat(user: cached),
        );
        return true;
      }

      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        clearUser: true,
        errorMessage: 'Não foi possível carregar seu perfil.',
      );
      return false;
    } catch (e) {
      debugPrint('AuthNotifier: finalize session error: $e');
      final cached = await _authService.getCachedUser();
      if (cached != null && ErrorHandler.isNetworkError(e)) {
        state = AuthState(
          status: AuthStatus.authenticated,
          currentUser: cached,
          errorMessage: ErrorHandler.getFriendlyMessage(e),
        );
        return true;
      }
      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        clearUser: true,
        errorMessage: ErrorHandler.getFriendlyMessage(e),
      );
      return false;
    } finally {
      if (managedEstablishing) _establishingSession = false;
    }
  }

  /// Restaura sessão: cache imediato + refresh em background (PWA reopen).
  Future<void> restoreSessionIfNeeded() async {
    if (_establishingSession || _restoreInFlight) return;
    _restoreInFlight = true;
    try {
      if (state.status == AuthStatus.authenticated && state.currentUser != null) {
        unawaited(_refreshCurrentUser());
        return;
      }

      final token = await _authService.getToken();
      if (token == null || token.isEmpty) {
        state = const AuthState(status: AuthStatus.unauthenticated);
        return;
      }

      ref.read(convexClientProvider).setToken(token);
      final cached = await _authService.getCachedUser();
      if (cached != null) {
        state = AuthState(
          status: AuthStatus.authenticated,
          currentUser: cached,
        );
        unawaited(_refreshCurrentUser());
      } else {
        state = const AuthState(status: AuthStatus.loading);
        await _refreshCurrentUser();
      }
    } finally {
      _restoreInFlight = false;
    }
  }

  Future<void> _refreshCurrentUser() async {
    try {
      final user = await _authService
          .getCurrentUser()
          .timeout(const Duration(seconds: 12));
      if (user != null) {
        state = state.copyWith(
          status: AuthStatus.authenticated,
          currentUser: user,
          clearError: true,
        );
      } else if (state.currentUser == null) {
        state = state.copyWith(
          status: AuthStatus.unauthenticated,
          clearUser: true,
        );
      }
    } catch (e) {
      debugPrint('AuthNotifier: refresh user error: $e');
      final token = await _authService.getToken();
      final cachedUser = await _authService.getCachedUser();
      if (token != null &&
          cachedUser != null &&
          (ErrorHandler.isNetworkError(e) || state.currentUser != null)) {
        state = state.copyWith(
          status: AuthStatus.authenticated,
          currentUser: state.currentUser ?? cachedUser,
          errorMessage: ErrorHandler.getFriendlyMessage(e),
        );
      } else if (state.currentUser == null) {
        state = state.copyWith(
          status: AuthStatus.unauthenticated,
          clearUser: true,
          errorMessage: ErrorHandler.getFriendlyMessage(e),
        );
      }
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
    if (state.status == AuthStatus.authenticated && state.currentUser != null) {
      debugPrint('AuthNotifier: already authenticated, skipping reload');
      return;
    }
    state = state.copyWith(
      status: AuthStatus.loading,
      isViewingAsStudent: false,
    );
    try {
      final user = await _authService
          .getCurrentUser()
          .timeout(const Duration(seconds: 20));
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
      final token = await _authService.login(
        email: email,
        password: password,
        subdomain: subdomain,
      );
      final ok = await _finalizeSession(
        token: token,
        email: email,
        globalRole: 'fitflow_user',
      );
      return ok ? 'success' : 'error';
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
    String? email,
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
    _establishingSession = true;
    try {
      state = state.copyWith(clearError: true, isViewingAsStudent: false);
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

      return await _finalizeSession(
        token: token,
        email: (email != null && email.trim().isNotEmpty)
            ? email.trim()
            : '${phone.replaceAll(RegExp(r'\D'), '')}@phone.fitflow.local',
        globalRole: 'fitflow_user',
      );
    } catch (e) {
      debugPrint('AuthNotifier: Register error: $e');
      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        errorMessage: ErrorHandler.getFriendlyMessage(e),
      );
      return false;
    } finally {
      _establishingSession = false;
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
    _establishingSession = true;
    try {
      state = state.copyWith(clearError: true, isViewingAsStudent: false);
      final token = await _authService.registerCtOwner(
        name: name,
        phone: phone,
        email: email,
        password: password,
        ctName: ctName,
        subdomain: subdomain,
      );

      return await _finalizeSession(
        token: token,
        email: email,
        globalRole: 'fitflow_admin',
      );
    } catch (e) {
      debugPrint('AuthNotifier: RegisterCtOwner error: $e');
      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        errorMessage: ErrorHandler.getFriendlyMessage(e),
      );
      return false;
    } finally {
      _establishingSession = false;
    }
  }

  Future<bool> completeStudentOnboarding({
    required String birthDate,
    required String planId,
    required List<String> categoryIds,
    String? email,
  }) async {
    state = state.copyWith(status: AuthStatus.loading, clearError: true);
    try {
      await _authService.completeStudentOnboarding(
        birthDate: birthDate,
        planId: planId,
        categoryIds: categoryIds,
        email: email,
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

  Future<bool> updateMyEmail(String email) async {
    try {
      await _authService.updateMyEmail(email);
      await _refreshCurrentUser();
      return true;
    } catch (e) {
      debugPrint('AuthNotifier: updateMyEmail error: $e');
      state = state.copyWith(
        status: AuthStatus.authenticated,
        errorMessage: ErrorHandler.getFriendlyMessage(e),
      );
      return false;
    }
  }

  Future<bool> completeStudentOnboardingBypass() async {
    try {
      await _authService.completeStudentOnboardingBypass();
      await _refreshCurrentUser();
      return state.status == AuthStatus.authenticated;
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
