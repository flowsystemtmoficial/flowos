import '../models/user_session.dart';

abstract interface class AuthRepository {
  Future<UserSession?> restoreSession();

  Future<UserSession> login({
    required String username,
    required String password,
  });

  Future<UserSession> loginDemo();

  Future<void> logout();
}
