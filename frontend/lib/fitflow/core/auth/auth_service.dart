import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:clerk_flutter/clerk_flutter.dart';
import 'package:clerk_auth/clerk_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../network/convex_client.dart';
import '../router/app_router.dart';

class MultipleAccountsException implements Exception {
  final List<dynamic> accounts;
  MultipleAccountsException(this.accounts);
}

class AuthService {
  final ConvexClient client;
  static const _tokenKey = 'fightflow_token';
  static const _userKey = 'fightflow_cached_user';

  AuthService({required this.client});

  Future<String> _syncSessionWithConvex(String clerkToken, {String? subdomain}) async {
    final args = <String, dynamic>{};
    if (subdomain != null && subdomain.isNotEmpty) {
      args['subdomain'] = subdomain;
    }

    // Set Clerk JWT explicitly so the Authorization header is populated correctly.
    // useClerkAuth=true ensures the session token is NOT injected as args['token'].
    client.setClerkJwt(clerkToken);

    try {
      final result = await client.mutation('auth:syncClerkSession', args, false, true);
      final convexToken = result['token'] as String;

      // Store the Convex session token for subsequent regular calls.
      client.setToken(convexToken);
      client.clearClerkJwt();

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_tokenKey, convexToken);

      return convexToken;
    } catch (e) {
      client.setToken(null);
      client.clearClerkJwt();
      rethrow;
    }
  }

  /// Logs in using email, password, and optionally a subdomain.
  /// On web, uses the legacy Convex email+password flow (Clerk not supported on web).
  /// On mobile, uses Clerk authentication.
  Future<String> login({
    required String email,
    required String password,
    String? subdomain,
  }) async {
    // On web, clerk_flutter does not support browser-based auth.
    // Fall back to the legacy Convex email+password session flow.
    if (kIsWeb) {
      return await _loginWithConvexDirect(email: email, password: password, subdomain: subdomain);
    }

    final args = {'email': email, 'password': password};
    if (subdomain != null && subdomain.isNotEmpty) {
      args['subdomain'] = subdomain;
    }

    try {
      final clerkAuth = ClerkAuth.of(rootNavigatorKey.currentContext!, listen: false);
      try {
        await clerkAuth.attemptSignIn(
          strategy: Strategy.password,
          identifier: email,
          password: password,
        );
      } catch (e) {
        if (e is ClerkError) {
          final extErrors = e.errors?.errors;
          if (extErrors != null && extErrors.isNotEmpty && extErrors.first.code == 'session_exists') {
            debugPrint('AuthService: Session already exists during login, reusing it.');
            final tokenObj = await clerkAuth.sessionToken(templateName: 'convex');
            final token = tokenObj.jwt;
            return await _syncSessionWithConvex(token, subdomain: subdomain);
          }
        }
        rethrow;
      }

      final signIn = clerkAuth.client.signIn;
      debugPrint('AuthService: attemptSignIn completed.');
      debugPrint('AuthService: signIn status: ${signIn?.status.name}');
      
      if (signIn?.status.name == 'needs_second_factor') {
        debugPrint('AuthService: needs_second_factor detected. Triggering prepareSignIn via emailCode');
        await clerkAuth.attemptSignIn(strategy: Strategy.emailCode);
        return 'needs_second_factor';
      }

      if (signIn?.status.name == 'complete' && signIn?.createdSessionId != null) {
        try {
          final session = clerkAuth.client.sessions.firstWhere(
            (s) => s.id == signIn!.createdSessionId!,
          );
          await clerkAuth.activate(session);
          debugPrint('AuthService: Session activated successfully!');
        } catch (e) {
          debugPrint('AuthService: could not automatically activate session: $e');
        }
      }

      final tokenObj = await clerkAuth.sessionToken(templateName: 'convex');
      final token = tokenObj.jwt;

      debugPrint('AuthService: Login Clerk successful.');

      return await _syncSessionWithConvex(token, subdomain: subdomain);
    } catch (e) {
      debugPrint('AuthService: Clerk login error: $e');
      rethrow;
    }
  }

  /// Login direto via Convex (email + senha) para plataformas onde o Clerk
  /// não é suportado (ex: web).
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
      debugPrint('AuthService: Login Convex direto (web) bem-sucedido.');
      return token;
    } catch (e) {
      debugPrint('AuthService: Erro no login Convex direto: $e');
      rethrow;
    }
  }

  Future<String> completeSecondFactor(String code) async {
    try {
      final clerkAuth = ClerkAuth.of(rootNavigatorKey.currentContext!, listen: false);
      try {
        await clerkAuth.attemptSignIn(strategy: Strategy.emailCode, code: code);
      } catch (e) {
        if (e is ClerkError) {
          final extErrors = e.errors?.errors;
          if (extErrors != null && extErrors.isNotEmpty && extErrors.first.code == 'session_exists') {
            debugPrint('AuthService: Session already exists during 2FA, reusing it.');
            final tokenObj = await clerkAuth.sessionToken(templateName: 'convex');
            final token = tokenObj.jwt;
            return await _syncSessionWithConvex(token);
          }
        }
        rethrow;
      }

      final signIn = clerkAuth.client.signIn;
      if (signIn?.status.name == 'complete' && signIn?.createdSessionId != null) {
        try {
          final session = clerkAuth.client.sessions.firstWhere(
            (s) => s.id == signIn!.createdSessionId!,
          );
          await clerkAuth.activate(session);
        } catch (e) {
          debugPrint('AuthService: could not automatically activate session: $e');
        }
      }

      final tokenObj = await clerkAuth.sessionToken(templateName: 'convex');
      final token = tokenObj.jwt;

      debugPrint('AuthService: Second factor Clerk successful.');

      return await _syncSessionWithConvex(token);
    } catch (e) {
      debugPrint('AuthService: Clerk second factor error: $e');
      rethrow;
    }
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
    // We pass skipToken: true because this is a public query that doesn't expect a token arg.
    final result = await client.query('auth:checkLoginStatus', args, true);
    return Map<String, dynamic>.from(result);
  }

  /// Logs in using Google ID Token.
  /// Returns the session token on success.
  Future<String> loginWithGoogle({
    String? subdomain,
  }) async {
    try {
      final clerkAuth = ClerkAuth.of(rootNavigatorKey.currentContext!, listen: false);
      await clerkAuth.ssoSignIn(
        rootNavigatorKey.currentContext!,
        Strategy.oauthGoogle,
      );

      final clerkUser = clerkAuth.client.user;
      if (clerkUser != null && subdomain == null) {
        final email = clerkUser.email;
        if (email != null) {
          final status = await checkLoginStatus(email: email);
          if (status['multiple'] == true) {
            throw MultipleAccountsException(status['accounts'] as List<dynamic>);
          }
        }
      }

      final tokenObj = await clerkAuth.sessionToken(templateName: 'convex');
      final token = tokenObj.jwt;

      debugPrint('AuthService: Google Login successful, saving token.');

      return await _syncSessionWithConvex(token, subdomain: subdomain);
    } catch (e) {
      debugPrint('AuthService: Clerk Google login error: $e');
      rethrow;
    }
  }

  Future<String> syncGoogleSession(String subdomain) async {
    final clerkAuth = ClerkAuth.of(rootNavigatorKey.currentContext!, listen: false);
    final tokenObj = await clerkAuth.sessionToken(templateName: 'convex');
    final token = tokenObj.jwt;
    return await _syncSessionWithConvex(token, subdomain: subdomain);
  }

  Future<void> sendPasswordResetCode({required String email}) async {
    final clerkAuth = ClerkAuth.of(rootNavigatorKey.currentContext!, listen: false);
    await clerkAuth.attemptSignIn(
      strategy: Strategy.resetPasswordEmailCode,
      identifier: email,
    );
  }

  Future<String> completePasswordReset({
    required String code,
    required String newPassword,
  }) async {
    final clerkAuth = ClerkAuth.of(rootNavigatorKey.currentContext!, listen: false);
    await clerkAuth.attemptSignIn(
      strategy: Strategy.resetPasswordEmailCode,
      code: code,
      password: newPassword,
    );
    
    final signIn = clerkAuth.client.signIn;
    if (signIn?.status.name == 'complete' && signIn?.createdSessionId != null) {
      try {
        final session = clerkAuth.client.sessions.firstWhere(
          (s) => s.id == signIn!.createdSessionId!,
        );
        await clerkAuth.activate(session);
      } catch (e) {
        debugPrint('AuthService: could not automatically activate session in completePasswordReset: $e');
      }
    }

    final tokenObj = await clerkAuth.sessionToken(templateName: 'convex');
    final token = tokenObj.jwt;
    
    client.setToken(token);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, token);
    
    return token;
  }

  /// Logs out the current user.
  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    
    try {
      // Try to logout from Clerk
      final clerkAuth = ClerkAuth.of(rootNavigatorKey.currentContext!, listen: false);
      final sessionId = clerkAuth.session?.id;
      if (sessionId != null) {
        // Just clear the local session since clerk_flutter might not expose a direct revoke method yet on session
        // Or we can try to sign out:
        await clerkAuth.signOut();
      }
    } catch (e) {
      debugPrint('AuthService: Clerk logout failed: $e');
    }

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
  /// Returns a map with {_id, name, subdomain} if found, or null if not found.
  Future<Map<String, dynamic>?> lookupCtByCode(String code) async {
    final result = await client.query('unidades:getCtByCode', {'code': code}, true);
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
    required String email,
    String? birthDate,
    required String password,
    String? ctCode,
    String? subdomain,
    String? categoryId,
    List<String>? categoryIds,
    String? planId,
  }) async {
    final Map<String, dynamic> args = {
      'name': name,
      'phone': phone,
      'email': email,
      'password': password,
    };
    if (birthDate != null) args['birthDate'] = birthDate;
    if (ctCode != null) args['ctCode'] = ctCode;
    if (subdomain != null) args['subdomain'] = subdomain;
    if (categoryId != null) args['categoryId'] = categoryId;
    if (categoryIds != null) args['categoryIds'] = categoryIds;
    if (planId != null) args['planId'] = planId;

    // AQUI INICIA A INTEGRAÇÃO NATIVA CLERK
    try {
      final clerkAuth = ClerkAuth.of(rootNavigatorKey.currentContext!, listen: false);
      await clerkAuth.attemptSignUp(
        emailAddress: email,
        password: password,
        firstName: name.split(' ').first,
        lastName: name.split(' ').length > 1 ? name.split(' ').last : '',
      );
    } catch (e) {
      debugPrint('AuthService: Clerk signUp error: $e');
      // Depending on rules, we might throw here or continue to create it in Convex only (fallback).
      // Since it's a full integration, we should probably fail if Clerk fails.
      rethrow;
    }

    final result = await client.mutation('auth:register', args, true);
    final String token = result['token'];

    // Try to get Clerk token if session exists, else fallback to Convex token
    String finalToken = token;
    try {
      final clerkAuth = ClerkAuth.of(rootNavigatorKey.currentContext!, listen: false);
      final tokenObj = await clerkAuth.sessionToken(templateName: 'convex');
      final clerkToken = tokenObj.jwt;
      finalToken = clerkToken;
    } catch (_) {}

    // Set token in client and save
    client.setToken(finalToken);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, finalToken);

    return finalToken;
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

    try {
      final clerkAuth = ClerkAuth.of(rootNavigatorKey.currentContext!, listen: false);
      await clerkAuth.attemptSignUp(
        emailAddress: email,
        password: password,
      );
    } catch (e) {
      debugPrint('AuthService: Clerk signUp error (CtOwner): $e');
      rethrow;
    }

    final result = await client.mutation('auth:registerCtOwner', args, true);
    final String token = result['token'];

    String finalToken = token;
    try {
      final clerkAuth = ClerkAuth.of(rootNavigatorKey.currentContext!, listen: false);
      final tokenObj = await clerkAuth.sessionToken(templateName: 'convex');
      final clerkToken = tokenObj.jwt;
      finalToken = clerkToken;
    } catch (_) {}

    // Set token in client and save
    client.setToken(finalToken);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, finalToken);

    return finalToken;
  }

  /// Completes the student profile setup/onboarding.
  Future<void> completeStudentOnboarding({
    required String birthDate,
    required String planId,
    required List<String> categoryIds,
  }) async {
    final token = await getToken();
    if (token == null) throw Exception('Token de autenticação não encontrado.');

    await client.mutation('students:completeStudentOnboarding', {
      'token': token,
      'birthDate': birthDate,
      'planId': planId,
      'categoryIds': categoryIds,
    });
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
