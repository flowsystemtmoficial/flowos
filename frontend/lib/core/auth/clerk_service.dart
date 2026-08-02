import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import '../config/env_vars.dart';
import '../network/convex_client.dart';

/// Serviço nativo HTTP para consumo da FAPI (Frontend API) do Clerk via Convex Proxy
class ClerkService {
  final ConvexClient _convex;

  ClerkService(this._convex);

  String? _activeJwt;

  /// Retorna o Token atual
  String? get currentToken => _activeJwt;

  /// Autentica via Username/Senha (Clerk FAPI via Convex Proxy)
  Future<bool> signIn(String username, String password) async {
    try {
      final response = await _convex.action('authProxy:signIn', {
        'username': username,
        'password': password,
        'publishableKey': EnvVars.clerkPublishableKey,
      });

      final statusCode = (response['statusCode'] as num).toInt();
      final bodyStr = response['body'] as String;

      if (statusCode == 200 || statusCode == 201) {
        final data = jsonDecode(bodyStr);
        final status = data['response']?['status'];
        
        if (status == 'complete') {
          final sessionId = data['response']['created_session_id'];
          final clientObj = data['client'];
          if (clientObj != null && clientObj['sessions'] != null) {
            final sessions = clientObj['sessions'] as List;
            final activeSession = sessions.firstWhere(
                (s) => s['id'] == sessionId, orElse: () => null);
            
            if (activeSession != null && activeSession['last_active_token'] != null) {
              final genericJwt = activeSession['last_active_token']['jwt'];
              final convexJwt = await _fetchTemplateToken(sessionId);
              _activeJwt = convexJwt ?? genericJwt;
              return true;
            }
          }
          throw Exception('Sessão completada, mas JWT não encontrado na resposta.');
        }
      } else {
        // Mapeia erros Clerk para mensagens em português
        final errorData = jsonDecode(bodyStr);
        final clerkCode = errorData['errors']?[0]?['code'] ?? '';
        final Map<String, String> errorMap = {
          'form_identifier_not_found': 'Nome de usuário não encontrado.',
          'form_password_incorrect': 'Senha incorreta. Tente novamente.',
          'too_many_requests': 'Muitas tentativas. Aguarde alguns minutos.',
          'form_identifier_exists': 'Este usuário já existe.',
        };
        throw Exception(errorMap[clerkCode] ??
            errorData['errors']?[0]?['long_message'] ??
            errorData['errors']?[0]?['message'] ??
            'Erro ao autenticar. Verifique seu usuário e senha.');
      }
      
      return false;
    } catch (e) {
      print('Falha no ClerkService (SignIn): $e');
      return false;
    }
  }

  Future<String?> _fetchTemplateToken(String sessionId) async {
    try {
      // Como o cliente Convex padrão exige Auth, fazemos um POST limpo para a Action
      final url = Uri.parse('${EnvVars.convexUrl}/api/action');
      final response = await http.post(
        url,
        headers: {
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'path': 'api:getConvexToken',
          'args': {'sessionId': sessionId},
          'format': 'json',
        })
      );
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['status'] == 'success') {
          return data['value'];
        } else {
          print('Erro na action getConvexToken: ${data['errorMessage']}');
        }
      } else {
        print('Erro HTTP chamando getConvexToken: ${response.statusCode} - ${response.body}');
      }
    } catch (e) {
      print('Erro ao buscar template token via Convex: $e');
    }
    return null;
  }

  /// Registra via Username/Senha (Criação de Conta) via Convex Proxy
  Future<bool> signUp(String username, String password, {String? email}) async {
    try {
      final response = await _convex.action('authProxy:signUp', {
        'username': username,
        if (email != null) 'email': email,
        'password': password,
        'publishableKey': EnvVars.clerkPublishableKey,
      });

      final statusCode = (response['statusCode'] as num).toInt();
      final bodyStr = response['body'] as String;

      if (statusCode == 200 || statusCode == 201) {
        final data = jsonDecode(bodyStr);
        final status = data['response']?['status'];
        
        if (status == 'complete') {
          final sessionId = data['response']['created_session_id'];
          
          final clientObj = data['client'];
          if (clientObj != null && clientObj['sessions'] != null) {
            final sessions = clientObj['sessions'] as List;
            final activeSession = sessions.firstWhere(
                (s) => s['id'] == sessionId, orElse: () => null);
            
            if (activeSession != null && activeSession['last_active_token'] != null) {
              final genericJwt = activeSession['last_active_token']['jwt'];
              final convexJwt = await _fetchTemplateToken(sessionId);
              _activeJwt = convexJwt ?? genericJwt;
              return true;
            }
          }
          throw Exception('Sessão completada, mas JWT não encontrado no cliente.');
        } else if (status == 'unverified') {
          throw Exception('Verificação adicional necessária. Configure o Clerk Dashboard para permitir registro por username sem OTP de e-mail.');
        } else {
          throw Exception('Status desconhecido: $status');
        }
      } else {
        final errorData = jsonDecode(bodyStr);
        final clerkCode = errorData['errors']?[0]?['code'] ?? '';
        final Map<String, String> errorMap = {
          'form_identifier_exists': 'Este nome de usuário já está em uso.',
          'form_username_invalid_length': 'O nome de usuário é muito curto ou longo.',
          'form_password_pwned': 'Esta senha foi comprometida. Escolha outra.',
          'form_password_length_too_short': 'A senha deve ter pelo menos 8 caracteres.',
        };
        throw Exception(errorMap[clerkCode] ??
            errorData['errors']?[0]?['long_message'] ??
            errorData['errors']?[0]?['message'] ??
            'Erro desconhecido');
      }
    } catch (e) {
      print('Falha no ClerkService (SignUp): $e');
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  void logout() {
    _activeJwt = null;
  }
}

/// Injeta o serviço do Clerk
final clerkServiceProvider = Provider<ClerkService>((ref) {
  final convex = ref.read(convexClientProvider);
  return ClerkService(convex);
});

/// Provider que controla a máquina de estados de Autenticação da UI
final authStateProvider = StateNotifierProvider<AuthNotifier, bool>((ref) {
  return AuthNotifier(ref);
});

// Provider simulado até implementarmos a checagem real de Workspace no backend
final hasWorkspaceProvider = StateProvider<bool>((ref) => false);
final needsPasswordChangeProvider = StateProvider<bool>((ref) => false);

class AuthNotifier extends StateNotifier<bool> {
  final Ref ref;
  
  AuthNotifier(this.ref) : super(false);

  Future<bool> login(String username, String password) async {
    final clerk = ref.read(clerkServiceProvider);
    final success = await clerk.signIn(username, password);
    
    if (success) {
      // Injeta o Token do Clerk no Convex para validar mutations/queries seguras!
      final convex = ref.read(convexClientProvider);
      convex.setAuth(clerk.currentToken!);
      
      await _checkAndSetWorkspace(convex);
      
      state = true; // Notifica o Roteador
    }
    return success;
  }

  Future<bool> register(String username, String password, {String? email}) async {
    final clerk = ref.read(clerkServiceProvider);
    final success = await clerk.signUp(username, password, email: email);
    
    if (success) {
      final convex = ref.read(convexClientProvider);
      convex.setAuth(clerk.currentToken!);
      
      await _checkAndSetWorkspace(convex);
      
      state = true;
    }
    return success;
  }

  Future<void> _checkAndSetWorkspace(dynamic convex) async {
    try {
      final contextData = await convex.query("api:getUserContext", <String, dynamic>{});
      if (contextData != null) {
        if (contextData['organization'] != null) {
          ref.read(hasWorkspaceProvider.notifier).state = true;
        } else {
          ref.read(hasWorkspaceProvider.notifier).state = false;
        }

        if (contextData['user']?['needsPasswordChange'] == true) {
          ref.read(needsPasswordChangeProvider.notifier).state = true;
        } else {
          ref.read(needsPasswordChangeProvider.notifier).state = false;
        }
      } else {
        ref.read(hasWorkspaceProvider.notifier).state = false;
        ref.read(needsPasswordChangeProvider.notifier).state = false;
      }
    } catch (e) {
      print("Erro ao checar workspace no Convex: $e");
      ref.read(hasWorkspaceProvider.notifier).state = false;
      ref.read(needsPasswordChangeProvider.notifier).state = false;
    }
  }

  void logout() {
    ref.read(clerkServiceProvider).logout();
    ref.read(hasWorkspaceProvider.notifier).state = false;
    state = false;
  }
}
