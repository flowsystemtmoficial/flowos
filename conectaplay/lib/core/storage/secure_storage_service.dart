import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../constants/app_constants.dart';

/// Armazenamento criptografado para tokens e metadados de sessão.
/// Nunca armazena senhas em texto puro.
class SecureStorageService {
  SecureStorageService({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
            );

  final FlutterSecureStorage _storage;

  Future<void> saveSessionJson(String json) async {
    await _storage.write(key: AppConstants.secureSessionKey, value: json);
  }

  Future<String?> readSessionJson() async {
    return _storage.read(key: AppConstants.secureSessionKey);
  }

  Future<void> clearSession() async {
    await _storage.delete(key: AppConstants.secureSessionKey);
  }
}
