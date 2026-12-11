import '../../core/constants/app_constants.dart';
import '../../core/constants/app_env.dart';
import '../../core/errors/app_exception.dart';
import '../../core/storage/secure_storage_service.dart';
import '../models/user_session.dart';
import 'auth_repository.dart';

/// Implementação de autenticação para o modo de demonstração (`APP_ENV=demo`).
///
/// Quando `APP_ENV=production` for habilitado futuramente, um repositório
/// conectado ao backend próprio do ConectaPlay deverá ser injetado.
class DemoAuthRepository implements AuthRepository {
  DemoAuthRepository(this._secureStorage);

  final SecureStorageService _secureStorage;

  @override
  Future<UserSession?> restoreSession() async {
    final raw = await _secureStorage.readSessionJson();
    return UserSession.tryParse(raw);
  }

  @override
  Future<UserSession> login({
    required String username,
    required String password,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 550));

    final normalizedUser = username.trim().toLowerCase();
    if (normalizedUser.isEmpty || password.trim().isEmpty) {
      throw const AppException('Informe seu usuário e senha para continuar.');
    }

    if (!AppEnv.isDemo) {
      throw const AppException(
        'Autenticação de produção pendente de integração com o backend.',
        code: 'AUTH_BACKEND_PENDING',
      );
    }

    final isDemoCredentials =
        normalizedUser == AppConstants.demoUsernameHint &&
            password.trim() == AppConstants.demoPasswordHint;

    if (!isDemoCredentials && password.trim().length < 4) {
      throw const AppException(
        'Credenciais inválidas. No modo demo, use ${AppConstants.demoUsernameHint} / ${AppConstants.demoPasswordHint}.',
      );
    }

    final session = UserSession(
      userId: 'demo-user-01',
      displayName: isDemoCredentials ? 'Visitante Demo' : username.trim(),
      username: normalizedUser,
      sessionToken: 'demo-session-token-local',
      isDemo: true,
      subscription: const SubscriptionInfo(
        subscriptionId: 'CP-DEMO-2026-001',
        planName: 'ConectaPlay Full HD (Demonstração)',
        status: 'Ativa • Modo Demo',
        expiresAt: '31/12/2026',
        maxConnections: 3,
        activeConnections: 1,
      ),
    );

    await _secureStorage.saveSessionJson(session.toJsonString());
    return session;
  }

  @override
  Future<UserSession> loginDemo() {
    return login(
      username: AppConstants.demoUsernameHint,
      password: AppConstants.demoPasswordHint,
    );
  }

  @override
  Future<void> logout() async {
    await _secureStorage.clearSession();
  }
}
