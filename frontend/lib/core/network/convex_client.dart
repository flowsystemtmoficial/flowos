import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../config/app_config.dart';
import '../auth/auth_service.dart';

class ConvexClient {
  final String url;
  String? _token;
  String? _flavorHeader;
  Function? onUnauthorized;

  ConvexClient(String baseUrl) : url = _normalizeUrl(baseUrl);

  static String _normalizeUrl(String baseUrl) {
    if (baseUrl.startsWith('http://api.fgaos.com.br')) {
      return baseUrl.replaceFirst('http://', 'https://');
    }
    return baseUrl;
  }

  void setAuth(String token) {
    _token = token;
  }

  void setFlavorHeader(String flavor) {
    _flavorHeader = flavor;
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
    if (_flavorHeader != null) {
      headers['X-App-Flavor'] = _flavorHeader!;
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
          final errorMsg = data['errorMessage'] ?? 'Erro desconhecido do Convex';
          _handleAuthError(errorMsg, response.statusCode);
          throw Exception(errorMsg);
        }
      } else {
        _handleAuthError(response.body, response.statusCode);
        throw Exception('Erro HTTP: ${response.statusCode} - ${response.body}');
      }
    } catch (e) {
      print('Falha na requisicao ao Convex [$apiRoute]: $e');
      rethrow;
    }
  }

  void _handleAuthError(String errorBody, int statusCode) {
    // Detecta erros de OIDC ou 401
    final isUnauthorized = statusCode == 401 || 
                          errorBody.contains('Unauthenticated') || 
                          errorBody.contains('OIDC token claim') ||
                          errorBody.contains('Expired');

    if (isUnauthorized && onUnauthorized != null) {
      print('[ConvexClient] Detectado erro de autenticação. Disparando logout automático.');
      onUnauthorized!();
    }
  }

  // ─────────────────────────────────────────────────────────────────────────
  // watchQuery — polling HTTP otimizado
  // ─────────────────────────────────────────────────────────────────────────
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
          print('Convex watchQuery error: $e');
          controller.addError(e); // Agora emite o erro para a UI tratar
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

/// Provider global que gerencia a conexão com o Convex.
final convexClientProvider = Provider<ConvexClient>((ref) {
  // Pega a URL do estado dinâmico ou do .env como fallback
  final dynamicUrl = ref.watch(convexUrlProvider);
  final token = ref.watch(authTokenProvider);
  final client = ConvexClient(dynamicUrl);
  
  if (token != null && token.isNotEmpty) {
    client.setAuth(token);
  }
  
  try {
    final appConfig = ref.read(appConfigProvider);
    client.setFlavorHeader(appConfig.flavor.name);
  } catch (e) {
    print('[ConvexClient] Nao foi possivel obter appConfigProvider: $e');
  }
  
  return client;
});

/// Provider para controlar qual banco de dados o Admin está olhando
final convexUrlProvider = StateProvider<String>((ref) {
  if (kIsWeb) {
    // Se estiver rodando em produção/Vercel (não localhost), usamos URL relativa
    // para passar pelo proxy de rewrite da Vercel e evitar Mixed Content.
    final host = Uri.base.host;
    if (host != 'localhost' && host != '127.0.0.1' && host.isNotEmpty) {
      return "";
    }
    // Aponta para a VPS para que funcione sem precisar rodar o backend local
    return "https://api.fgaos.com.br";
  }
  return kDebugMode ? "http://10.0.2.2:4000" : "https://api.fgaos.com.br";
});
