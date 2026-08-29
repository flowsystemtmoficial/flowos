import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../config/client_config.dart';
import '../services/error_reporter.dart';

class ConvexClient {
  final String baseUrl;

  /// Convex session token (used as args['token'] for regular backend functions).
  String? _sessionToken;

  ConvexClient({required this.baseUrl});

  /// Sets the Convex session token (returned after a successful login).
  void setToken(String? token) {
    _sessionToken = token;
  }

  /// Internal helper to execute requests.
  Future<dynamic> _request(
    String type,
    String path,
    Map<String, dynamic> args, {
    bool skipToken = false,
    bool useClerkAuth = false, // Mantido apenas para compatibilidade de assinatura
  }) async {
    final url = Uri.parse('$baseUrl/api/$type');
    final Map<String, dynamic> finalArgs = Map.from(args);

    if (!skipToken && _sessionToken != null && !finalArgs.containsKey('token')) {
      finalArgs['token'] = _sessionToken;
    }

    final headers = <String, String>{
      'Content-Type': 'application/json',
      // Identifica a organização white label no servidor.
      // Permite que o backend saiba qual academia está fazendo a requisição
      // mesmo em calls não autenticadas (ex: tela de login, cadastro).
      'X-Org-Slug': ClientConfig.orgSlug,
    };
    if (_sessionToken != null && _sessionToken!.isNotEmpty) {
      headers['Authorization'] = 'Bearer $_sessionToken';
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

    FitflowErrorReporter.instance.addBreadcrumb(
      path: path,
      status: response.statusCode,
      snippet: response.body.length > 280 ? response.body.substring(0, 280) : response.body,
    );

    if (response.statusCode != 200) {
      debugPrint('Convex Error [$path]: ${response.statusCode} - ${response.body}');
      FitflowErrorReporter.instance.captureApi(
        path: path,
        status: response.statusCode,
        body: response.body,
      );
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
  Future<dynamic> mutation(String path, [Map<String, dynamic> args = const {}, bool skipToken = false, bool useClerkAuth = false]) async {
    return _request('mutation', path, args, skipToken: skipToken, useClerkAuth: useClerkAuth);
  }

  /// Executes an action on the Convex backend.
  Future<dynamic> action(String path, [Map<String, dynamic> args = const {}, bool skipToken = false]) async {
    return _request('action', path, args, skipToken: skipToken);
  }
}
