import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;


class ConvexService {
  static String baseUrl = () {
    if (kIsWeb) {
      final host = Uri.base.host;
      if (host != 'localhost' && host != '127.0.0.1' && host.isNotEmpty) {
        return "";
      }
    }
    return "http://167.172.136.42:4000";
  }();
  
  static final ConvexService instance = ConvexService._internal();
  ConvexService._internal();

  String? _sessionToken;
  String? _authJwt;

  void setToken(String? token) {
    _sessionToken = token;
  }

  void setAuth(String? jwt) {
    _authJwt = jwt;
  }

  void clearAuth() {
    _authJwt = null;
  }

  Future<dynamic> _request(
    String type,
    String path,
    Map<String, dynamic> args, {
    bool skipToken = false,
    bool useAuth = false,
  }) async {
    final url = Uri.parse('$baseUrl/api/$type');
    final Map<String, dynamic> finalArgs = Map.from(args);

    if (!useAuth && !skipToken && _sessionToken != null && !finalArgs.containsKey('token')) {
      finalArgs['token'] = _sessionToken;
    }

    String? authHeaderToken;
    if (useAuth) {
      authHeaderToken = _authJwt;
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
        if (e is Exception && e.toString().contains('Failed to execute')) rethrow;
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

  Future<dynamic> query(String path, [Map<String, dynamic> args = const {}, bool skipToken = false]) async {
    return _request('query', path, args, skipToken: skipToken);
  }

  Future<dynamic> mutation(String path, [Map<String, dynamic> args = const {}, bool skipToken = false, bool useAuth = false]) async {
    return _request('mutation', path, args, skipToken: skipToken, useAuth: useAuth);
  }

  Future<dynamic> action(String path, [Map<String, dynamic> args = const {}, bool skipToken = false]) async {
    return _request('action', path, args, skipToken: skipToken);
  }

  // ─────────────────────────────────────────────────────────────────────────
  // watchQuery — polling HTTP otimizado
  // ─────────────────────────────────────────────────────────────────────────
  // Faz requisições HTTP periódicas para buscar dados atualizados.
  // Para o tracking, usamos interval de 1s para atualizações rápidas.
  Stream<dynamic> watchQuery(
    String path,
    Map<String, dynamic> args, {
    Duration interval = const Duration(seconds: 3),
  }) {
    StreamController<dynamic>? controller;
    Timer? timer;

    void fetchData() async {
      try {
        final result = await query(path, args);
        if (controller != null && !controller.isClosed) {
          controller.add(result);
        }
      } catch (e) {
        if (controller != null && !controller.isClosed) {
          debugPrint('Convex watchQuery error (ignored to preserve map UI): $e');
          // controller.addError(e); // Removido para evitar piscar tela de erro no app
        }
      }
    }

    controller = StreamController<dynamic>.broadcast(
      onListen: () {
        fetchData();
        timer = Timer.periodic(interval, (t) => fetchData());
      },
      onCancel: () {
        timer?.cancel();
      },
    );

    return controller.stream;
  }
}


