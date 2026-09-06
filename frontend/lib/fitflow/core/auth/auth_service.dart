import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../network/convex_client.dart';

class MultipleAccountsException implements Exception {
  final List<dynamic> accounts;
  MultipleAccountsException(this.accounts);
}

class AuthService {
  final ConvexClient client;
  static const _tokenKey = 'auth_jwt_token';
  static const _userKey = 'fightflow_cached_user';

  AuthService({required this.client});

  /// Logs in using email, password, and optionally a subdomain.
  Future<String> login({
    required String email,
    required String password,
    String? subdomain,
  }) async {
    return await _loginWithConvexDirect(email: email, password: password, subdomain: subdomain);
  }

  /// Login direto via Convex (email + senha) chamando a VPS.
  Future<String> _loginWithConvexDirect({
    required String email,
    required String password,
    String? subdomain,
  }) async {
    final args = <String, dynamic>{'email': email, 'password': password};
    if (subdomain != null && subdomain.isNotEmpty) {
      args['subdomain'] = subdomain;
    }

    try {
      final result = await client.mutation('auth:login', args, true);
      final token = result['token'] as String;
      client.setToken(token);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_tokenKey, token);
      debugPrint('AuthService: Login Convex direto bem-sucedido.');
      return token;
    } catch (e) {
      debugPrint('AuthService: Erro no login Convex direto: $e');
      rethrow;
    }
  }

  Future<String> completeSecondFactor(String code) async {
    // 2FA não implementado localmente sem Clerk.
    throw UnimplementedError('2FA não suportado nesta versão sem Clerk.');
  }

  /// Checks the login status of an email.
  Future<Map<String, dynamic>> checkLoginStatus({
    required String email,
    String? subdomain,
  }) async {
    final args = {'email': email};
    if (subdomain != null && subdomain.isNotEmpty) {
      args['subdomain'] = subdomain;
    }
    final result = await client.query('auth:checkLoginStatus', args, true);
    return Map<String, dynamic>.from(result ?? {});
  }

  /// Logs in using Google ID Token (not supported locally without Clerk).
  Future<String> loginWithGoogle({
    String? subdomain,
  }) async {
    throw UnimplementedError('Login Google não suportado nesta versão.');
  }

  Future<String> syncGoogleSession(String subdomain) async {
    throw UnimplementedError('Sincronização Google não suportada.');
  }

  Future<void> sendPasswordResetCode({required String email}) async {
    // Não implementado.
  }

  Future<String> completePasswordReset({
    required String code,
    required String newPassword,
  }) async {
    throw UnimplementedError('Reset de senha não suportado.');
  }

  /// Logs out the current user.
  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    client.setToken(null);
    await prefs.remove(_tokenKey);
    await prefs.remove(_userKey);
    await prefs.remove('fightflow_onboarding_completed');
  }

  /// Returns the persisted token, if any.
  Future<String?> getToken() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString(_tokenKey);
    debugPrint(
      'AuthService: Read token: ${token != null ? "FOUND" : "NOT FOUND"}',
    );
    return token;
  }

  /// Gets current logged in user details.
  Future<Map<String, dynamic>?> getCurrentUser() async {
    final token = await getToken();
    if (token == null) return null;

    // Ensure client has the token
    client.setToken(token);

    try {
      final user = await client.query('auth:me');
      debugPrint('AuthService: getCurrentUser success for ${user?["email"]}');
      if (user != null) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_userKey, jsonEncode(user));
      }
      return user;
    } catch (e) {
      debugPrint('AuthService: getCurrentUser error: $e');

      final errorStr = e.toString().toLowerCase();
      final isNetwork =
          errorStr.contains('socketexception') ||
          errorStr.contains('handshakeexception') ||
          errorStr.contains('failed host lookup') ||
          errorStr.contains('certificate_verify_failed') ||
          errorStr.contains('connection failed') ||
          errorStr.contains('clientexception') ||
          errorStr.contains('network') ||
          errorStr.contains('offline') ||
          errorStr.contains('connection closed') ||
          errorStr.contains('connection abort');

      if (isNetwork) {
        rethrow;
      }

      if (e.toString().contains('Unauthorized') ||
          e.toString().contains('invalid token')) {
        debugPrint('AuthService: Token invalid, deleting.');
        client.setToken(null);
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove(_tokenKey);
        await prefs.remove(_userKey);
      }
      return null;
    }
  }

  /// Returns the cached user details, if any.
  Future<Map<String, dynamic>?> getCachedUser() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final userStr = prefs.getString(_userKey);
      if (userStr == null) return null;
      return jsonDecode(userStr) as Map<String, dynamic>;
    } catch (e) {
      debugPrint('AuthService: getCachedUser error: $e');
      return null;
    }
  }

  /// Looks up a Training Center by its unique numeric code.
  Future<Map<String, dynamic>?> lookupCtByCode(String code) async {
    final result = await client.query('unidades:getCtByCode', {'code': code}, true);
    return result != null ? Map<String, dynamic>.from(result) : null;
  }

  /// Looks up a Training Center by its slug/subdomain.
  Future<Map<String, dynamic>?> lookupCtBySlug(String slug) async {
    final result = await client.query('unidades:getCtBySlug', {'slug': slug}, true);
    return result != null ? Map<String, dynamic>.from(result) : null;
  }

  /// Looks up active plans for a given Training Center ID.
  Future<List<Map<String, dynamic>>> lookupPlansByCtId(String ctId) async {
    final result = await client.query('plans:listPublic', {'ctId': ctId}, true);
    if (result == null) return [];
    return List<Map<String, dynamic>>.from(
      (result as List).map((item) => Map<String, dynamic>.from(item)),
    );
  }

  /// Looks up active categories/classes for a given Training Center ID.
  Future<List<Map<String, dynamic>>> lookupCategoriesByCtId(String ctId) async {
    final result = await client.query('categories:listActivePublic', {
      'ctId': ctId,
    }, true);
    if (result == null) return [];
    return List<Map<String, dynamic>>.from(
      (result as List).map((item) => Map<String, dynamic>.from(item)),
    );
  }

  /// Registers a new student.
  Future<String> register({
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
    final Map<String, dynamic> args = {
      'name': name,
      'phone': phone,
      'password': password,
    };
    if (email != null && email.trim().isNotEmpty) {
      args['email'] = email.trim();
    }
    if (birthDate != null) args['birthDate'] = birthDate;
    if (ctCode != null) args['ctCode'] = ctCode;
    if (subdomain != null) args['subdomain'] = subdomain;
    if (categoryId != null) args['categoryId'] = categoryId;
    if (categoryIds != null) args['categoryIds'] = categoryIds;
    if (planId != null) args['planId'] = planId;
    if (whatsapp != null) args['whatsapp'] = whatsapp;
    if (modalities != null) args['modalities'] = modalities;
    if (isInstructor != null) args['isInstructor'] = isInstructor;

    final result = await client.mutation('auth:register', args, true);
    final String token = result['token'];

    // Set token in client and save
    client.setToken(token);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, token);

    return token;
  }

  /// Registers a new Unidade Owner (Admin).
  Future<String> registerCtOwner({
    required String name,
    required String phone,
    required String email,
    required String password,
    required String ctName,
    required String subdomain,
  }) async {
    final Map<String, dynamic> args = {
      'name': name,
      'phone': phone,
      'email': email,
      'password': password,
      'ctName': ctName,
      'subdomain': subdomain,
    };

    final result = await client.mutation('auth:registerCtOwner', args, true);
    final String token = result['token'];

    // Set token in client and save
    client.setToken(token);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, token);

    return token;
  }

  /// Completes the student profile setup/onboarding.
  Future<void> completeStudentOnboarding({
    required String birthDate,
    required String planId,
    required List<String> categoryIds,
    String? email,
  }) async {
    final token = await getToken();
    if (token == null) throw Exception('Token de autenticação não encontrado.');

    final args = <String, dynamic>{
      'token': token,
      'birthDate': birthDate,
      'planId': planId,
      'categoryIds': categoryIds,
    };
    if (email != null && email.trim().isNotEmpty) {
      args['email'] = email.trim();
    }

    await client.mutation('students:completeStudentOnboarding', args);
  }

  /// Atualiza o e-mail do aluno (usado no onboarding quando o cadastro foi só com telefone).
  Future<String?> updateMyEmail(String email) async {
    final token = await getToken();
    if (token == null) throw Exception('Token de autenticação não encontrado.');

    final result = await client.mutation('students:updateMyEmail', {
      'token': token,
      'email': email.trim(),
    });
    final newToken = result is Map ? result['token']?.toString() : null;
    if (newToken != null && newToken.isNotEmpty) {
      client.setToken(newToken);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_tokenKey, newToken);
    }
    return newToken;
  }

  /// Bypasses the student onboarding if they are pre-registered.
  Future<void> completeStudentOnboardingBypass() async {
    final token = await getToken();
    if (token == null) throw Exception('Token de autenticação não encontrado.');

    await client.mutation('students:completeStudentOnboardingBypass', {
      'token': token,
    });
  }

  /// Exclui permanentemente a conta do usuário logado.
  Future<void> deleteAccount() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString(_tokenKey);

    if (token != null) {
      try {
        await client.mutation('auth:deleteMyAccount', {'token': token});
      } catch (e) {
        debugPrint('AuthService: deleteMyAccount mutation failed: $e');
        rethrow;
      }
    }

    client.setToken(null);
    await prefs.remove(_tokenKey);
    await prefs.remove(_userKey);
    await prefs.remove('fightflow_onboarding_completed');
  }
}
