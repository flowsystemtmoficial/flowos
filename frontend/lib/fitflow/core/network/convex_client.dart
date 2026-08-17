import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:clerk_flutter/clerk_flutter.dart';
import 'package:http/http.dart' as http;
import '../router/app_router.dart';

class ConvexClient {
  final String baseUrl;

  /// Convex session token (used as args['token'] for regular backend functions).
  String? _sessionToken;

  /// Explicit Clerk JWT to use as Authorization header.
  /// Set before calling syncClerkSession, cleared afterwards.
  String? _clerkJwt;

  ConvexClient({required this.baseUrl});

  /// Sets the Convex session token (returned after a successful login).
  void setToken(String? token) {
    _sessionToken = token;
  }

  /// Temporarily sets a Clerk JWT to use as Authorization header.
  /// Call clearClerkJwt() after the Clerk-auth mutation completes.
  void setClerkJwt(String? jwt) {
    _clerkJwt = jwt;
  }

  void clearClerkJwt() {
    _clerkJwt = null;
  }

  /// Internal helper to execute requests.
  Future<dynamic> _request(
    String type,
    String path,
    Map<String, dynamic> args, {
    bool skipToken = false,
    bool useClerkAuth = false,
  }) async {
    final url = Uri.parse('$baseUrl/api/$type');
    final Map<String, dynamic> finalArgs = Map.from(args);

    // For regular backend calls, inject the Convex session token as args['token'].
    // This is NOT done for Clerk-auth calls (syncClerkSession) which use
    // ctx.auth.getUserIdentity() instead.
    if (!useClerkAuth && !skipToken && _sessionToken != null && !finalArgs.containsKey('token')) {
      finalArgs['token'] = _sessionToken;
    }

    // Determine the Authorization header token.
    String? authHeaderToken;
    if (useClerkAuth) {
      // 1. Use the explicitly set Clerk JWT if available.
      authHeaderToken = _clerkJwt;

      // 2. Fallback: try to get a fresh Clerk JWT from the active session.
      if (authHeaderToken == null) {
        try {
          final ctx = rootNavigatorKey.currentContext;
          if (ctx != null) {
            final tokenObj = await ClerkAuth.of(ctx, listen: false).sessionToken(templateName: 'convex');
            authHeaderToken = tokenObj.jwt;
          }
        } catch (e) {
          debugPrint('Erro ao ler Clerk Token: $e');
        }
      }
    }

    final headers = {'Content-Type': 'application/json'};
    if (authHeaderToken != null) {
      headers['Authorization'] = 'Bearer $authHeaderToken';
    }

    debugPrint('Convex Request [$type]: $path with args: ${finalArgs.keys.toList()}');

    final response = await http.post(
      url,
      headers: headers,
      body: jsonEncode({
        'path': path,
        'args': finalArgs,
        'format': 'json',
      }),
    ).timeout(const Duration(seconds: 10));

    if (response.statusCode != 200) {
      debugPrint('Convex Error [$path]: ${response.statusCode} - ${response.body}');
      try {
        final errorBody = jsonDecode(response.body);
        final msg = errorBody['errorMessage'] ?? errorBody['message'] ?? errorBody['error'] ?? 'Failed to execute $type: $path';
        throw Exception(msg);
      } catch (e) {
        if (e is Exception && e.toString().contains('Failed to execute')) {
          rethrow;
        }
        throw Exception('Failed to execute $type: $path. Body: ${response.body}');
      }
    }

    final data = jsonDecode(response.body);
    if (data is Map && data.containsKey('status') && data['status'] == 'error') {
      debugPrint('Convex Status Error [$path]: ${data['errorMessage']}');
      throw Exception(data['errorMessage'] ?? 'Error executing $type: $path');
    }
    return data['value'] ?? data;
  }

  /// Executes a query on the Convex backend.
  Future<dynamic> query(String path, [Map<String, dynamic> args = const {}, bool skipToken = false]) async {
    return _request('query', path, args, skipToken: skipToken);
  }

  /// Executes a mutation on the Convex backend.
  /// Set [useClerkAuth] = true for mutations that authenticate via Clerk OIDC
  /// (i.e., that use ctx.auth.getUserIdentity() on the backend).
  Future<dynamic> mutation(String path, [Map<String, dynamic> args = const {}, bool skipToken = false, bool useClerkAuth = false]) async {
    return _request('mutation', path, args, skipToken: skipToken, useClerkAuth: useClerkAuth);
  }

  /// Executes an action on the Convex backend.
  Future<dynamic> action(String path, [Map<String, dynamic> args = const {}, bool skipToken = false]) async {
    return _request('action', path, args, skipToken: skipToken);
  }
}
