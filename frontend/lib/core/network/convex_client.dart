import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../config/app_config.dart';
import '../auth/auth_service.dart';
import '../services/app_error_reporter.dart';

class ConvexClient {
  final String url;
  String? _token;
  String? _flavorHeader;
  String? _orgSlugHeader;
  final String? Function()? _tokenProvider;
  void Function(String? token)? onUnauthorized;

  ConvexClient(
    String baseUrl, {
    String? Function()? tokenProvider,
  })  : url = _normalizeUrl(baseUrl),
        _tokenProvider = tokenProvider;

  static String _normalizeUrl(String baseUrl) {
    String normalized = baseUrl.trim();
    if (normalized.endsWith('/')) {
      normalized = normalized.substring(0, normalized.length - 1);
    }
    if (normalized.startsWith('http://api.fgaos.com.br')) {
      return normalized.replaceFirst('http://', 'https://');
    }
    return normalized;
  }

  void setAuth(String token) {
    _token = token;
  }

  void setFlavorHeader(String flavor) {
    _flavorHeader = flavor;
  }

  void setOrgSlugHeader(String? orgSlug) {
    _orgSlugHeader = orgSlug;
  }

  Future<dynamic> query(String apiRoute, Map<String, dynamic> args) async {
    return _sendRequest('/api/query', apiRoute, args, retryNetwork: true);
  }

  /// [idempotent]: true só para mutations seguras de repetir (set/sync);
  /// refaz 1x se a conexão cair antes de haver resposta ("Failed to fetch").
  Future<dynamic> mutation(String apiRoute, Map<String, dynamic> args, {bool idempotent = false}) async {
    return _sendRequest('/api/mutation', apiRoute, args, retryNetwork: idempotent);
  }

  Future<dynamic> action(String apiRoute, Map<String, dynamic> args) async {
    return _sendRequest('/api/action', apiRoute, args);
  }

  Future<dynamic> _sendRequest(
    String endpoint,
    String apiRoute,
    Map<String, dynamic> args, {
    bool retryNetwork = false,
  }) async {
    final uri = Uri.parse('$url$endpoint');
    
    final headers = {
      'Content-Type': 'application/json',
    };
    
    final requestToken = _tokenProvider?.call() ?? _token;
    if (requestToken != null && requestToken.isNotEmpty) {
      headers['Authorization'] = 'Bearer $requestToken';
    }
    if (_flavorHeader != null) {
      headers['X-App-Flavor'] = _flavorHeader!;
    }
    if (_orgSlugHeader != null &&
        _orgSlugHeader!.isNotEmpty &&
        _orgSlugHeader != 'grillflow') {
      headers['X-Org-Slug'] = _orgSlugHeader!;
    }

    if (kDebugMode) debugPrint('[ConvexClient] Enviando request para "$apiRoute"');

    final body = jsonEncode({
      'path': apiRoute,
      'args': args,
      'format': 'json',
    });

    try {
      http.Response response;
      try {
        response = await http.post(uri, headers: headers, body: body);
      } on http.ClientException {
        // "Failed to fetch" (web) = conexão caiu antes de haver resposta
        // (rede móvel instável, aba retomada). Queries são idempotentes:
        // uma nova tentativa evita erro falso para o usuário.
        if (!retryNetwork) rethrow;
        await Future<void>.delayed(const Duration(milliseconds: 800));
        response = await http.post(uri, headers: headers, body: body);
      }

      // 429 (limite por IP do servidor): queries são idempotentes, então
      // espera um pouco e tenta de novo (até 2x, backoff 1,5s e 3s).
      if (retryNetwork) {
        for (var attempt = 1; attempt <= 2 && response.statusCode == 429; attempt++) {
          final retryAfter = int.tryParse(response.headers['retry-after'] ?? '');
          final wait = retryAfter != null && retryAfter > 0 && retryAfter <= 10
              ? Duration(seconds: retryAfter)
              : Duration(milliseconds: 1500 * attempt);
          await Future<void>.delayed(wait);
          response = await http.post(uri, headers: headers, body: body);
        }
      }

      AppErrorReporter.instance.addBreadcrumb(
        path: apiRoute,
        status: response.statusCode,
        snippet: apiRoute.startsWith('ai:triforce') || RegExp(r'^alinhamento:(listBusinessMarkets|saveBusinessMarket|linkBusinessMarket|removeBusinessMarket|getCompanyMap|saveCompanyProfile|saveCompanyProcess|getOpportunityMatrix|saveOpportunity|importCompanyOpportunities)$').hasMatch(apiRoute) ? '[conteúdo privado]' : response.body.length > 280 ? response.body.substring(0, 280) : response.body,
      );

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final data = jsonDecode(response.body);
        if (data['status'] == 'success') {
          return data['value'];
        } else {
          final errorMsg = data['errorMessage'] ?? 'Erro desconhecido do Convex';
          AppErrorReporter.instance.captureConvexStatusError(path: apiRoute, errorMessage: errorMsg.toString());
          _handleAuthError(errorMsg, response.statusCode, requestToken);
          throw Exception(errorMsg);
        }
      } else {
        AppErrorReporter.instance.captureApi(
          path: apiRoute,
          status: response.statusCode,
          body: response.body,
        );
        _handleAuthError(response.body, response.statusCode, requestToken);
        // Página de erro do nginx/proxy (HTML) não pode chegar à tela.
        final corpo = response.body.trimLeft().startsWith('<')
            ? 'Servidor temporariamente indisponível'
            : response.body;
        throw Exception('Erro HTTP: ${response.statusCode} - $corpo');
      }
    } catch (e, stack) {
      final msg = e.toString();
      if (!msg.contains('Erro HTTP:') && !msg.contains('Erro desconhecido')) {
        AppErrorReporter.instance.captureNetwork(e, stack, apiRoute: apiRoute);
      }
      if (kDebugMode) debugPrint('Falha na requisicao ao Convex [$apiRoute]: $e');
      rethrow;
    }
  }

  void _handleAuthError(String errorBody, int statusCode, String? requestToken) {
    // Detecta erros de OIDC ou 401
    final isUnauthorized = statusCode == 401 || 
                          errorBody.contains('Unauthenticated') || 
                          errorBody.contains('OIDC token claim') ||
                          errorBody.contains('Expired');

    if (isUnauthorized && onUnauthorized != null) {
      print('[ConvexClient] Detectado erro de autenticação. Disparando callback.');
      onUnauthorized!(requestToken);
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
          print('Convex watchQuery error (retrying...): $e');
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
  final client = ConvexClient(
    dynamicUrl,
    tokenProvider: () => AuthNotifier.currentToken ?? ref.read(authTokenProvider),
  );
  
  // Garante que o callback de unauthorized esteja configurado para qualquer instância recriada.
  // IMPORTANTE: Só dispara logout se o usuário tinha um token ativo.
  // Isso evita que 401s de requisições pré-autenticação (antes do token ser restaurado)
  // apaguem a sessão em processo de restauração.
  String? renewedToken;
  DateTime? renewedAt;
  client.onUnauthorized = (requestToken) async {
    final appInitialized = ref.read(appInitializedProvider);
    if (!appInitialized) {
      debugPrint('[ConvexClient] 401 recebido durante a fase de boot/inicialização — ignorando logout automático.');
      return;
    }
    final currentToken = AuthNotifier.currentToken ?? ref.read(authTokenProvider);
    
    // Só desloga se o token que deu erro 401 for o token ativo atual.
    // Ignora erros de requisições órfãs sem token ou com tokens antigos.
    if (currentToken != null && currentToken.isNotEmpty && requestToken == currentToken) {
      final auth = ref.read(authStateProvider.notifier);
      // Token recém-renovado e ainda recusado: renovar de novo só repetiria o erro.
      final justRenewed = requestToken == renewedToken &&
          DateTime.now().difference(renewedAt!) < const Duration(minutes: 1);
      if (!justRenewed) {
        final outcome = await auth.renewSession();
        if (outcome == SessionRenewal.unavailable) return;
        if (outcome == SessionRenewal.renewed) {
          renewedToken = AuthNotifier.currentToken;
          renewedAt = DateTime.now();
          return;
        }
      }
      debugPrint('[ConvexClient] Sessão recusada pelo servidor. Realizando logout automático.');
      await auth.logout();
    } else {
      debugPrint('[ConvexClient] 401 recebido de token antigo/nulo ou inativo — ignorando logout automático.');
    }
  };
  
  try {
    final appConfig = ref.read(appConfigProvider);
    client.setFlavorHeader(appConfig.flavor.name);
    client.setOrgSlugHeader(appConfig.orgSlug);
  } catch (e) {
    print('[ConvexClient] Nao foi possivel obter appConfigProvider: $e');
  }
  
  return client;
});

/// Provider para controlar qual banco de dados o Admin está olhando
final convexUrlProvider = StateProvider<String>((ref) {
  const definedServer = String.fromEnvironment('SERVER_URL', defaultValue: '');
  final wlServer = _normalizeWhiteLabelServerUrl(definedServer);
  if (wlServer != null) return wlServer;

  if (kIsWeb) {
    // Se estiver rodando em produção/Vercel (não localhost), usamos URL relativa
    // para passar pelo proxy de rewrite da Vercel e evitar Mixed Content.
    final host = Uri.base.host;
    if (host != 'localhost' && host != '127.0.0.1' && host.isNotEmpty) {
      return "";
    }
    // No ambiente local da web (localhost), por padrão usamos a API da VPS em produção.
    // Para apontar para um backend local em testes offline, passe: --dart-define=SERVER_URL=http://localhost:4000
    return "https://api.fgaos.com.br";
  }
  return kDebugMode ? "http://10.0.2.2:4000" : "https://api.fgaos.com.br";
});

String? _normalizeWhiteLabelServerUrl(String raw) {
  var url = raw.trim().replaceAll(RegExp(r'/$'), '');
  if (url.isEmpty) return null;
  if (url.contains('167.172.136.42')) {
    return 'https://api.fgaos.com.br';
  }
  if (url.startsWith('http://api.fgaos.com.br')) {
    return url.replaceFirst('http://', 'https://');
  }
  return url;
}
