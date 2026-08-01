import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../config/env_vars.dart';

class ConvexClient {
  final String url;
  String? _token;

  ConvexClient(this.url);

  void setAuth(String token) {
    _token = token;
  }

  Future<dynamic> query(String apiRoute, Map<String, dynamic> args) async {
    return _sendRequest('/api/query', apiRoute, args);
  }

  Future<dynamic> mutation(String apiRoute, Map<String, dynamic> args) async {
    return _sendRequest('/api/mutation', apiRoute, args);
  }

  Future<dynamic> action(String apiRoute, Map<String, dynamic> args) async {
    return _sendRequest('/api/action', apiRoute, args);
  }

  Future<dynamic> _sendRequest(String endpoint, String apiRoute, Map<String, dynamic> args) async {
    final uri = Uri.parse('$url$endpoint');
    
    final headers = {
      'Content-Type': 'application/json',
    };
    
    if (_token != null) {
      headers['Authorization'] = 'Bearer $_token';
    }

    final body = jsonEncode({
      'path': apiRoute,
      'args': args,
      'format': 'json',
    });

    try {
      final response = await http.post(uri, headers: headers, body: body);
      
      if (response.statusCode >= 200 && response.statusCode < 300) {
        final data = jsonDecode(response.body);
        if (data['status'] == 'success') {
          return data['value'];
        } else {
          throw Exception(data['errorMessage'] ?? 'Erro desconhecido do Convex');
        }
      } else {
        throw Exception('Erro HTTP: ${response.statusCode} - ${response.body}');
      }
    } catch (e) {
      print('Falha na requisicao ao Convex [$apiRoute]: $e');
      rethrow;
    }
  }
}

/// Provider global que gerencia a conexão com o Convex.
final convexClientProvider = Provider<ConvexClient>((ref) {
  // Inicializa o cliente com a URL da nuvem do target atual
  final client = ConvexClient(EnvVars.convexUrl);
  return client;
});
