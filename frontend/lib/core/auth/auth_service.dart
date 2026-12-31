import 'dart:async';
import 'dart:convert';
import 'package:flow_os/features/grillflow/core/config/grill_runtime_bootstrap.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../config/app_config.dart';
import '../network/convex_client.dart';
import '../utils/web_utils.dart';
import 'fga_permissions.dart';
import 'grill_operator_store.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Chaves do SharedPreferences
// ─────────────────────────────────────────────────────────────────────────────
const _kJwtToken      = 'auth_jwt_token';
const _kRefreshToken  = 'auth_refresh_token';
const _kUserEmail     = 'auth_user_email';
const _kUserRole      = 'auth_user_role';
const _kUserApp       = 'auth_user_app';
const _kNeedsPwChange = 'auth_needs_pw_change';
/// Card de garçom em uso (login por PIN).
const _kOperatorId    = 'auth_operator_id';

// Mapa local de roles permitidos por flavor (espelha o backend)
// Usado para verificar acesso ANTES de chamar o servidor (UX)
const Map<String, List<String>> kAppRoles = {
  'flowos':     ['flowos_admin'],
  'barberflow': ['flowos_admin', 'barber_admin', 'barber', 'barber_receptionist'],
  'grillflow':  ['flowos_admin', 'grill_admin', 'grill_garcom', 'grill_cozinheiro', 'grill_caixa'],
  'tracker':    ['flowos_admin', 'tracker_admin', 'tracker_user', 'tracker_client'],
  'fitflow':    ['flowos_admin', 'fitflow_admin', 'fitflow_manager', 'fitflow_instructor', 'fitflow_user'],
  'autoflow':   ['flowos_admin', 'autoflow_admin', 'autoflow_employee'],
  'financeiro': ['flowos_admin', 'financeiro_admin'],
  'alinhamento': ['flowos_admin', 'alinhamento_admin'],
  'cerebro':    ['flowos_admin', 'cerebro_admin'],
  'imobgrowth': ['flowos_admin', 'alinhamento_admin', 'imobgrowth_admin', 'imobgrowth_corretor'],
};


class AuthUser {
  final String email;
  final String role;
  final String app;
  final bool needsPasswordChange;
  final String? name;
  final String? username;
  final String? phone;
  final String? photoUrl;

  const AuthUser({
    required this.email,
    required this.role,
    required this.app,
    this.needsPasswordChange = false,
    this.name,
    this.username,
    this.phone,
    this.photoUrl,
  });

  bool get isFlowOsAdmin => role == 'flowos_admin';
  bool get isBarberAdmin  => role == 'barber_admin';
  bool get isGrillAdmin   => role == 'grill_admin';
  bool get isGrillGarcom  => role == 'grill_garcom';
  bool get isGrillCaixa   => role == 'grill_caixa';
  bool get isTrackerAdmin => role == 'tracker_admin';
  bool get isTrackerClientOnly => role == 'tracker_client';
  bool get isFitflowAdmin => role == 'fitflow_admin';
  bool get isAutoflowAdmin => role == 'autoflow_admin';
}

// ─────────────────────────────────────────────────────────────────────────────
// AuthService — responsável pelas chamadas HTTP ao backend
// ─────────────────────────────────────────────────────────────────────────────
class AuthService {
  final String _baseUrl;

  AuthService(this._baseUrl);

  void dispose() {}

  /// Login com email e senha
  /// [flavor] é enviado no header X-App-Flavor para o backend validar o acesso.
  Future<Map<String, dynamic>> login(String email, String password, {String? flavor, String? orgSlug, String? staffId}) async {
    final uri = Uri.parse('$_baseUrl/auth/login');
    final http.Response response;
    try {
      response = await http
          .post(
            uri,
            headers: {
              'Content-Type': 'application/json',
              'X-App-Flavor': ?flavor,
              'X-Org-Slug': ?orgSlug,
            },
            body: jsonEncode(staffId != null
                ? {'org': orgSlug, 'staffId': staffId, 'password': password}
                : {'email': email, 'password': password}),
          )
          .timeout(const Duration(seconds: 12));
    } catch (e) {
      debugPrint('[AuthService] Erro de rede no login: $e');
      throw const AuthException('Sem conexão com o servidor. Confira o Wi-Fi e tente de novo.');
    }

    Map<String, dynamic> data = const {};
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        data = decoded;
      }
    } catch (_) {}

    if (response.statusCode == 200) {
      return data;
    } else if (response.statusCode == 403) {
      throw AuthException(data['error'] ?? 'Sua conta não tem acesso a este app.');
    } else {
      throw AuthException(data['error'] ?? 'Erro desconhecido.');
    }
  }

  /// Nomes e fotos dos garçons da casa, para os cards da tela de login.
  Future<List<Map<String, dynamic>>> grillStaff(String org) async {
    final uri = Uri.parse('$_baseUrl/auth/grill-staff?org=${Uri.encodeQueryComponent(org)}');
    final response = await http.get(uri).timeout(const Duration(seconds: 8));
    if (response.statusCode != 200) throw AuthException('HTTP ${response.statusCode}');
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    return (data['staff'] as List<dynamic>? ?? []).cast<Map<String, dynamic>>();
  }

  /// Tenta renovar o access token usando o refresh token
  ///
  /// Retorna `null` somente quando o servidor REJEITA o token (400/401/403): aí a sessão é inválida.
  /// Falha de rede/timeout/5xx lança [AuthTransientException]: a sessão local deve ser mantida
  /// (antes, qualquer erro momentâneo apagava o login e o app pedia senha de novo).
  /// [flavor] mantém o papel do acesso extra em sessões cujo refresh token não traz o app.
  Future<Map<String, dynamic>?> refresh(String refreshToken, {String? flavor}) async {
    final http.Response response;
    try {
      final uri = Uri.parse('$_baseUrl/auth/refresh');
      response = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json', 'X-App-Flavor': ?flavor},
            body: jsonEncode({'refreshToken': refreshToken}),
          )
          .timeout(const Duration(seconds: 12));
    } catch (e) {
      debugPrint('[AuthService] Erro de rede no refresh: $e');
      throw AuthTransientException('$e');
    }
    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    }
    if (response.statusCode == 400 || response.statusCode == 401 || response.statusCode == 403) {
      return null;
    }
    throw AuthTransientException('HTTP ${response.statusCode}');
  }

  /// Logout — invalida o refresh token no servidor
  Future<void> logout(String token) async {
    try {
      final uri = Uri.parse('$_baseUrl/auth/logout');
      await http.post(
        uri,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );
    } catch (e) {
      debugPrint('[AuthService] Erro no logout: $e');
    }
  }

  /// Cria um novo usuário (admin only)
  Future<void> createUser({
    required String token,
    required String email,
    required String password,
    required String role,
    String? username,
    String? organizationSlug,
    String? agencyName,
  }) async {
    final uri = Uri.parse('$_baseUrl/auth/register');
    final response = await http.post(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'email': email, 
        'password': password,
        'role': role,
        'username': ?username,
        'organizationSlug': ?organizationSlug,
        'agencyName': ?agencyName,
      }),
    );

    Map<String, dynamic> data = const {};
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        data = decoded;
      }
    } catch (_) {}
    if (response.statusCode != 201) {
      throw AuthException(data['error'] ?? 'Erro ao criar usuário.');
    }
  }

  /// Revendas do AutoFlow (slug e nome), para vincular um novo usuário.
  Future<List<Map<String, dynamic>>> getAutoflowAgencies() async {
    final response = await http.get(Uri.parse('$_baseUrl/api/autoflow/organizations'));
    if (response.statusCode != 200) {
      throw AuthException('Erro ao listar revendas.');
    }
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    return [
      for (final o in data['organizations'] as List? ?? const [])
        Map<String, dynamic>.from(o as Map),
    ];
  }

  /// Verifica se um nome de usuário está disponível e retorna sugestões caso não esteja
  Future<Map<String, dynamic>> checkUsername(String username) async {
    final uri = Uri.parse('$_baseUrl/auth/check-username?username=${Uri.encodeComponent(username)}');
    final response = await http.get(
      uri,
      headers: {'Content-Type': 'application/json'},
    );

    Map<String, dynamic> data = const {};
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        data = decoded;
      }
    } catch (_) {}
    if (response.statusCode == 200) {
      return data;
    } else {
      throw AuthException(data['error'] ?? 'Erro ao verificar disponibilidade do usuário.');
    }
  }

  /// Altera a senha do usuário autenticado
  Future<void> changePassword({
    required String token,
    required String currentPassword,
    required String newPassword,
  }) async {
    final uri = Uri.parse('$_baseUrl/auth/change-password');
    final response = await http.post(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'currentPassword': currentPassword,
        'newPassword': newPassword,
      }),
    );

    Map<String, dynamic> data = const {};
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        data = decoded;
      }
    } catch (_) {}
    if (response.statusCode != 200) {
      throw AuthException(data['error'] ?? 'Erro ao alterar senha.');
    }
  }

  /// Solicita código de recuperação de senha
  /// Verifica se um e-mail está cadastrado em um determinado app
  Future<bool> checkEmail(String email, {String app = 'tracker'}) async {
    try {
      final uri = Uri.parse('$_baseUrl/auth/check-email');
      final response = await http.post(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'email': email, 'app': app}),
      );
      if (response.statusCode == 200) {
        Map<String, dynamic> data = const {};
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        data = decoded;
      }
    } catch (_) {}
        return data['exists'] == true;
      }
    } catch (_) {}
    return false;
  }

  Future<void> forgotPassword(String email) async {
    final uri = Uri.parse('$_baseUrl/auth/forgot-password');
    final response = await http.post(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'email': email}),
    );

    Map<String, dynamic> data = const {};
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        data = decoded;
      }
    } catch (_) {}
    if (response.statusCode != 200) {
      throw AuthException(data['error'] ?? 'Erro ao solicitar código de recuperação.');
    }
  }

  /// Redefine a senha utilizando o código recebido no e-mail
  Future<void> resetPassword(String email, String code, String newPassword) async {
    final uri = Uri.parse('$_baseUrl/auth/reset-password');
    final response = await http.post(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'email': email,
        'code': code,
        'newPassword': newPassword,
      }),
    );

    Map<String, dynamic> data = const {};
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        data = decoded;
      }
    } catch (_) {}
    if (response.statusCode != 200) {
      throw AuthException(data['error'] ?? 'Erro ao redefinir senha.');
    }
  }

  /// Upload de arquivo de mídia para a VPS
  Future<String> uploadFile({
    required String token,
    required List<int> fileBytes,
    required String filename,
  }) async {
    final uri = Uri.parse('$_baseUrl/auth/upload');
    final request = http.MultipartRequest('POST', uri);

    request.headers['Authorization'] = 'Bearer $token';

    final file = http.MultipartFile.fromBytes(
      'file',
      fileBytes,
      filename: filename,
    );
    request.files.add(file);

    final streamedResponse = await request.send();
    final response = await http.Response.fromStream(streamedResponse);

    Map<String, dynamic> data = const {};
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        data = decoded;
      }
    } catch (_) {}
    if (response.statusCode == 200) {
      final rawUrl = data['url'] as String? ?? '';
      // Evita Mixed Content no Flutter Web (http://IP → https://api.fgaos.com.br)
      return rawUrl
          .replaceFirst('http://167.172.136.42:4000', 'https://api.fgaos.com.br')
          .replaceFirst('https://167.172.136.42:4000', 'https://api.fgaos.com.br')
          .replaceFirst('http://167.172.136.42', 'https://api.fgaos.com.br')
          .replaceFirst('https://167.172.136.42', 'https://api.fgaos.com.br')
          .replaceFirst('http://api.fgaos.com.br', 'https://api.fgaos.com.br');
    } else {
      throw AuthException(data['error'] ?? 'Erro ao enviar arquivo.');
    }
  }

  /// Adiciona acesso extra a um app para um usuário (flowos_admin only)
  Future<void> addExtraApp({
    required String token,
    required int userId,
    required String app,
    required String role,
    String? organizationSlug,
  }) async {
    final uri = Uri.parse('$_baseUrl/auth/users/$userId/extra-app');
    final response = await http.post(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'app': app,
        'role': role,
        if (organizationSlug != null) 'organization_slug': organizationSlug,
      }),
    );

    Map<String, dynamic> data = const {};
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        data = decoded;
      }
    } catch (_) {}
    if (response.statusCode != 200) {
      throw AuthException(data['error'] ?? 'Erro ao adicionar acesso extra.');
    }
  }

  /// Remove acesso extra a um app de um usuário (flowos_admin only)
  Future<void> removeExtraApp({
    required String token,
    required int userId,
    required String app,
  }) async {
    final uri = Uri.parse('$_baseUrl/auth/users/$userId/extra-app/$app');
    final response = await http.delete(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );

    Map<String, dynamic> data = const {};
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        data = decoded;
      }
    } catch (_) {}
    if (response.statusCode != 200) {
      throw AuthException(data['error'] ?? 'Erro ao remover acesso extra.');
    }
  }

  /// Busca usuários filtrados por aplicativo (apenas para flowos_admin)
  Future<List<dynamic>> getUsers({
    required String token,
    String? app,
  }) async {
    final queryParams = app != null ? '?app=$app' : '';
    final uri = Uri.parse('$_baseUrl/auth/users$queryParams');
    final response = await http.get(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );

    final data = jsonDecode(response.body);
    if (response.statusCode == 200) {
      return data['users'] as List<dynamic>;
    } else {
      throw AuthException(data['error'] ?? 'Erro ao buscar usuários.');
    }
  }

  /// Atualiza dados de um usuário (apenas para flowos_admin)
  Future<void> updateUser({
    required String token,
    required int id,
    required String email,
    required String username,
    required String role,
    String? organizationSlug,
    required bool active,
    String? password,
  }) async {
    final uri = Uri.parse('$_baseUrl/auth/users/$id');
    final response = await http.put(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'email': email,
        'username': username,
        'role': role,
        'organizationSlug': organizationSlug,
        'active': active,
        if (password != null && password.isNotEmpty) 'password': password,
      }),
    );

    Map<String, dynamic> data = const {};
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        data = decoded;
      }
    } catch (_) {}
    if (response.statusCode != 200) {
      throw AuthException(data['error'] ?? 'Erro ao atualizar usuário.');
    }
  }

  /// Exclui um usuário (apenas para flowos_admin)
  Future<void> deleteUser({
    required String token,
    required int id,
  }) async {
    final uri = Uri.parse('$_baseUrl/auth/users/$id');
    final response = await http.delete(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );

    Map<String, dynamic> data = const {};
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        data = decoded;
      }
    } catch (_) {}
    if (response.statusCode != 200) {
      throw AuthException(data['error'] ?? 'Erro ao excluir usuário.');
    }
  }

  /// Busca todas as permissões FGA cadastrados no banco (somente admin)
  Future<List<Map<String, dynamic>>> getFgaPermissions({required String token}) async {
    final uri = Uri.parse('$_baseUrl/auth/fga-permissions');
    final response = await http.get(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );

    if (response.statusCode == 200) {
      final List<dynamic> list = jsonDecode(response.body);
      return list.map((item) => item as Map<String, dynamic>).toList();
    } else {
      Map<String, dynamic> data = const {};
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        data = decoded;
      }
    } catch (_) {}
      throw AuthException(data['error'] ?? 'Erro ao carregar permissões FGA.');
    }
  }

  /// Busca as permissões do próprio usuário logado
  Future<Map<String, dynamic>> getMyFgaPermissions({required String token}) async {
    final uri = Uri.parse('$_baseUrl/auth/fga-permissions/my-permissions');
    final response = await http.get(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    } else {
      Map<String, dynamic> data = const {};
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        data = decoded;
      }
    } catch (_) {}
      throw AuthException(data['error'] ?? 'Erro ao carregar minhas permissões FGA.');
    }
  }

  /// Salva ou atualiza as permissões de um e-mail específico (somente admin)
  Future<void> saveFgaPermissions({
    required String token,
    required String email,
    required List<String> allowedProductIds,
    required bool hasVpsMonitor,
    required bool hasMarketing,
    required bool hasPlanning,
    required bool hasFullAdmin,
  }) async {
    final uri = Uri.parse('$_baseUrl/auth/fga-permissions');
    final response = await http.post(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'email': email,
        'allowedProductIds': allowedProductIds,
        'hasVpsMonitor': hasVpsMonitor,
        'hasMarketing': hasMarketing,
        'hasPlanning': hasPlanning,
        'hasFullAdmin': hasFullAdmin,
      }),
    );

    if (response.statusCode != 200) {
      Map<String, dynamic> data = const {};
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        data = decoded;
      }
    } catch (_) {}
      throw AuthException(data['error'] ?? 'Erro ao salvar permissões FGA.');
    }
  }

  /// Lista todos os releases OTA Android (white-label) publicados na VPS (somente admin)
  Future<List<Map<String, dynamic>>> getAndroidOtaReleases({required String token}) async {
    final uri = Uri.parse('$_baseUrl/admin/downloads/android');
    final response = await http.get(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );

    final data = jsonDecode(response.body);
    if (response.statusCode == 200) {
      final List<dynamic> apps = data['apps'] as List<dynamic>? ?? [];
      return apps.map((item) => item as Map<String, dynamic>).toList();
    }
    throw AuthException((data is Map ? data['error'] : null) ?? 'Erro ao carregar releases OTA.');
  }

  Future<List<Map<String, dynamic>>> getAndroidBuildRuns({
    required String token,
    String? workflow,
  }) async {
    final suffix = (workflow != null && workflow.isNotEmpty)
        ? '?workflow=$workflow'
        : '';
    final uri = Uri.parse('$_baseUrl/admin/downloads/android/builds$suffix');
    final response = await http.get(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );
    final data = jsonDecode(response.body);
    if (response.statusCode == 200) {
      final List<dynamic> runs = data['runs'] as List<dynamic>? ?? [];
      return runs.map((item) => Map<String, dynamic>.from(item as Map)).toList();
    }
    throw AuthException((data is Map ? data['error'] : null) ?? 'Erro ao consultar builds.');
  }

  /// Atualiza "force update" e/ou "releaseNotes" de um release OTA já publicado (somente admin)
  Future<Map<String, dynamic>> setAndroidOtaForce({
    required String token,
    required String slug,
    bool? force,
    String? releaseNotes,
  }) async {
    final uri = Uri.parse('$_baseUrl/admin/downloads/android/$slug');
    final body = <String, dynamic>{
      'force': ?force,
      'releaseNotes': ?releaseNotes,
    };
    final response = await http.patch(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode(body),
    );

    Map<String, dynamic> data = const {};
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        data = decoded;
      }
    } catch (_) {}
    if (response.statusCode == 200) return data;
    throw AuthException(data['error'] ?? 'Erro ao atualizar release OTA.');
  }

  /// Dispara build na nuvem (GitHub Actions) de APK FitFlow + publicação OTA (somente admin)
  Future<Map<String, dynamic>> triggerFitflowApkBuild({
    required String token,
    required String slug,
    required String versionName,
    required int versionCode,
    bool autoIncrement = true,
    bool force = false,
    String releaseNotes = '',
    String? appName,
    String? packageId,
    String? primaryColor,
    String? secondaryColor,
  }) async {
    final uri = Uri.parse('$_baseUrl/admin/downloads/android/trigger-build');
    final response = await http.post(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'slug': slug,
        'versionName': versionName,
        'versionCode': versionCode,
        'autoIncrement': autoIncrement,
        'force': force,
        'releaseNotes': releaseNotes,
        if (appName != null && appName.isNotEmpty) 'appName': appName,
        if (packageId != null && packageId.isNotEmpty) 'packageId': packageId,
        if (primaryColor != null && primaryColor.isNotEmpty) 'primaryColor': primaryColor,
        if (secondaryColor != null && secondaryColor.isNotEmpty) 'secondaryColor': secondaryColor,
      }),
    );

    Map<String, dynamic> data = const {};
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        data = decoded;
      }
    } catch (_) {}
    if (response.statusCode == 200) return data;
    throw AuthException(data['error'] ?? 'Erro ao disparar build na nuvem.');
  }

  /// Dispara build na nuvem (GitHub Actions) do APK Sentinela GPS + publicação OTA (somente admin)
  Future<Map<String, dynamic>> triggerSentinelaApkBuild({
    required String token,
    String slug = 'sentinelagps',
    required String versionName,
    required int versionCode,
    bool autoIncrement = true,
    bool force = false,
    String releaseNotes = '',
  }) async {
    final uri = Uri.parse('$_baseUrl/admin/downloads/android/trigger-build');
    final response = await http.post(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'platform': 'sentinela',
        'slug': slug,
        'versionName': versionName,
        'versionCode': versionCode,
        'autoIncrement': autoIncrement,
        'force': force,
        'releaseNotes': releaseNotes,
      }),
    );

    Map<String, dynamic> data = const {};
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        data = decoded;
      }
    } catch (_) {}
    if (response.statusCode == 200) return data;
    throw AuthException(data['error'] ?? 'Erro ao disparar build do Sentinela GPS.');
  }

  /// Dispara build na nuvem (GitHub Actions) do APK AutoFlow + publicação OTA (somente admin)
  Future<Map<String, dynamic>> triggerAutoflowApkBuild({
    required String token,
    String slug = 'autoflow',
    required String versionName,
    required int versionCode,
    bool autoIncrement = true,
    bool force = false,
    String releaseNotes = '',
  }) async {
    final uri = Uri.parse('$_baseUrl/admin/downloads/android/trigger-build');
    final response = await http.post(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'platform': 'autoflow',
        'slug': slug,
        'versionName': versionName,
        'versionCode': versionCode,
        'autoIncrement': autoIncrement,
        'force': force,
        'releaseNotes': releaseNotes,
      }),
    );

    Map<String, dynamic> data = const {};
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        data = decoded;
      }
    } catch (_) {}
    if (response.statusCode == 200) return data;
    throw AuthException(data['error'] ?? 'Erro ao disparar build do AutoFlow.');
  }

  /// Dispara build na nuvem (GitHub Actions) do APK de qualquer plataforma (corretorlink, triforce, etc.)
  Future<Map<String, dynamic>> triggerPlatformApkBuild({
    required String token,
    required String platform,
    required String slug,
    required String versionName,
    required int versionCode,
    bool autoIncrement = true,
    bool force = false,
    String releaseNotes = '',
    String orgSlug = '',
  }) async {
    final uri = Uri.parse('$_baseUrl/admin/downloads/android/trigger-build');
    final response = await http.post(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'platform': platform,
        'slug': slug,
        'versionName': versionName,
        'versionCode': versionCode,
        'autoIncrement': autoIncrement,
        'force': force,
        'releaseNotes': releaseNotes,
        if (orgSlug.isNotEmpty) 'orgSlug': orgSlug,
      }),
    );

    Map<String, dynamic> data = const {};
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        data = decoded;
      }
    } catch (_) {}
    if (response.statusCode == 200) return data;
    throw AuthException(data['error'] ?? 'Erro ao disparar build na nuvem.');
  }

  /// Despublica o OTA de um slug (remove o APK e o feed) (somente admin)
  Future<void> deleteAndroidOta({required String token, required String slug}) async {
    final uri = Uri.parse('$_baseUrl/admin/downloads/android/$slug');
    final response = await http.delete(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );

    if (response.statusCode != 200) {
      Map<String, dynamic> data = const {};
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        data = decoded;
      }
    } catch (_) {}
      throw AuthException(data['error'] ?? 'Erro ao remover release OTA.');
    }
  }
}

class AuthException implements Exception {
  final String message;
  const AuthException(this.message);
  @override
  String toString() => message;
}

/// Falha momentânea (rede/timeout/5xx) ao renovar a sessão: não deve deslogar o usuário.
class AuthTransientException implements Exception {
  final String message;
  const AuthTransientException(this.message);
  @override
  String toString() => message;
}

// ─────────────────────────────────────────────────────────────────────────────
// Providers
// ─────────────────────────────────────────────────────────────────────────────

final authServiceProvider = Provider<AuthService>((ref) {
  final url = ref.watch(convexUrlProvider);
  return AuthService(url);
});

/// Estado de autenticação global: `true` = logado, `false` = deslogado
final authStateProvider = StateNotifierProvider<AuthNotifier, bool>((ref) {
  return AuthNotifier(ref);
});

// Providers de dados do usuário atual
final authTokenProvider         = StateProvider<String?>((ref) => null);

/// Flag global: true somente após _initApp() completar (DynamicConfig + session restore).
/// Previne que 401s de race condition durante o boot disparem logout() indevidamente.
final appInitializedProvider    = StateProvider<bool>((ref) => false);
final currentUserProvider       = StateProvider<AuthUser?>((ref) => null);
final hasWorkspaceProvider      = StateProvider<bool>((ref) => false);
final needsPasswordChangeProvider = StateProvider<bool>((ref) => false);

/// Verifica se o role do usuário atual é compatível com o flavor do app.
/// Retorna true se pode acessar, false se deve ser bloqueado pelo router.
final isRoleAllowedProvider = Provider<bool>((ref) {
  final user = ref.watch(currentUserProvider);
  if (user == null) {
    debugPrint('[isRoleAllowedProvider] Usuário nulo (ainda não logado). Permitindo provisoriamente...');
    return true;
  }

  final config = ref.watch(appConfigProvider);
  final flavorKey = config.flavor.name; // 'flowos', 'grillflow', etc.
  final allowed = config.appName == 'BioFlow'
      ? const ['flowos_admin', 'alinhamento_admin', 'bioflow_admin', 'bioflow']
      : config.appName == 'CorretorLink'
          ? const ['flowos_admin', 'alinhamento_admin', 'corretorlink_admin', 'corretorlink']
          : (kAppRoles[flavorKey] ?? []);
  final isAllowed = allowed.isEmpty || allowed.contains(user.role);
  debugPrint('[isRoleAllowedProvider] Usuário: ${user.email}, Role: ${user.role}, AppFlavor: $flavorKey, AllowedRoles: $allowed, Resultado: $isAllowed');
  return isAllowed;
});

// ─────────────────────────────────────────────────────────────────────────────
// AuthNotifier — máquina de estados de autenticação
// ─────────────────────────────────────────────────────────────────────────────
/// Resultado de uma tentativa de renovar a sessão.
enum SessionRenewal {
  renewed,

  /// O servidor recusou o refresh token: a sessão local já foi apagada.
  rejected,

  /// Sem rede ou servidor fora: a sessão salva continua como estava.
  unavailable,
}

class AuthNotifier extends StateNotifier<bool> {
  final Ref ref;
  late final Future<void> initialization;
  static String? currentToken;

  AuthNotifier(this.ref) : super(false) {
    // Tenta restaurar sessão ao inicializar e guarda o Future
    initialization = _restoreSession();

    // Escuta mudanças na URL do banco e re-sincroniza o token
    ref.listen(convexUrlProvider, (prev, next) {
      if (prev != next) {
        debugPrint('[AuthNotifier] URL do banco mudou. Re-sincronizando token...');
        _syncTokenWithConvex();
      }
    });
  }

  /// Tenta restaurar o token salvo localmente
  Future<void> _restoreSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString(_kJwtToken);
      final refreshToken = prefs.getString(_kRefreshToken);

      if (token == null || token.isEmpty) {
        debugPrint('[AuthNotifier] Nenhum token salvo. Usuário não logado.');
        return;
      }

      // Verifica expiração do token (decodifica payload sem verificar assinatura)
      if (!_isTokenValid(token)) {
        debugPrint('[AuthNotifier] Token expirado. Tentando refresh...');
        if (refreshToken == null) return;
        if (await renewSession() != SessionRenewal.unavailable) return;
        // Sem rede: entra com a sessão salva enquanto o refresh token valer.
        // O servidor continua recusando o token vencido; a renovação é refeita no 401.
        final saved = prefs.getString(_kRefreshToken);
        if (saved == null || !_isTokenValid(saved)) return;
      }

      // Sincroniza com Convex e restaura estado
      ref.read(authTokenProvider.notifier).state = token;
      AuthNotifier.currentToken = token;
      await _syncTokenWithConvex();
      await _loadUserFromPrefs(prefs);
      
      // Carrega permissões FGA do servidor em background
      _fetchFgaPermissions(token);

      state = true;
      debugPrint('[AuthNotifier] Sessão restaurada com sucesso.');
    } catch (e) {
      debugPrint('[AuthNotifier] Erro ao restaurar sessão: $e');
    }
  }

  /// Verifica se o JWT ainda não expirou (leitura local do payload)
  bool _isTokenValid(String token) {
    try {
      final parts = token.split('.');
      if (parts.length != 3) return false;
      final payload = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
      ) as Map<String, dynamic>;
      final exp = payload['exp'] as int?;
      if (exp == null) return false;
      final expiryDate = DateTime.fromMillisecondsSinceEpoch(exp * 1000);
      return expiryDate.isAfter(DateTime.now().add(const Duration(minutes: 5)));
    } catch (_) {
      return false;
    }
  }

  Future<SessionRenewal>? _renewing;

  /// Renova o access token. Chamadas simultâneas esperam a mesma tentativa.
  Future<SessionRenewal> renewSession() =>
      _renewing ??= _renewFromPrefs().whenComplete(() => _renewing = null);

  Future<SessionRenewal> _renewFromPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    final refreshToken = prefs.getString(_kRefreshToken);
    if (refreshToken == null) return SessionRenewal.rejected;
    return _attemptRefresh(refreshToken, prefs);
  }

  /// Tenta renovar o access token
  Future<SessionRenewal> _attemptRefresh(String refreshToken, SharedPreferences prefs) async {
    final service = ref.read(authServiceProvider);
    Map<String, dynamic>? result;
    var transientFailure = false;
    // Rede instável no boot é comum no celular: tenta 3 vezes antes de desistir.
    for (var attempt = 0; attempt < 3; attempt++) {
      try {
        result = await service.refresh(refreshToken, flavor: prefs.getString(_kUserApp));
        transientFailure = false;
        break;
      } on AuthTransientException {
        transientFailure = true;
        if (attempt < 2) await Future<void>.delayed(Duration(milliseconds: 800 * (attempt + 1)));
      }
    }
    if (transientFailure) {
      // Sem conexão com o servidor: NÃO apaga a sessão salva; na próxima abertura tenta de novo.
      debugPrint('[AuthNotifier] Refresh indisponível (rede). Sessão local mantida.');
      return SessionRenewal.unavailable;
    }
    // Saiu ou entrou com outra conta durante a tentativa: o resultado não vale mais.
    if (prefs.getString(_kRefreshToken) != refreshToken) return SessionRenewal.unavailable;
    if (result != null) {
      final newToken = result['token'] as String;
      await prefs.setString(_kJwtToken, newToken);
      await prefs.setString(_kRefreshToken, result['refreshToken']);
      final operatorId = prefs.getString(_kOperatorId);
      if (operatorId != null) {
        await GrillOperatorStore()
            .updateTokens(operatorId, access: newToken, refresh: result['refreshToken'] as String);
      }
      ref.read(authTokenProvider.notifier).state = newToken;
      AuthNotifier.currentToken = newToken;
      await _syncTokenWithConvex();
      // No meio do uso só o token muda; o usuário só é recarregado na abertura.
      if (!state) {
        await _loadUserFromPrefs(prefs);
        state = true;
      }

      // Carrega permissões FGA do servidor em background
      _fetchFgaPermissions(newToken);

      debugPrint('[AuthNotifier] Token renovado com sucesso.');
      return SessionRenewal.renewed;
    }
    debugPrint('[AuthNotifier] Refresh falhou. Forçando logout.');
    await _forgetOperatorToken(prefs);
    await _clearLocalSession(prefs);
    return SessionRenewal.rejected;
  }

  Future<void> _loadUserFromPrefs(SharedPreferences prefs) async {
    final email = prefs.getString(_kUserEmail) ?? '';
    final role  = prefs.getString(_kUserRole)  ?? '';
    final app   = prefs.getString(_kUserApp)   ?? '';
    final needsPw = prefs.getBool(_kNeedsPwChange) ?? false;
    
    debugPrint('[AuthNotifier] Lendo SharedPreferences - Email: "$email", Role: "$role", App: "$app", NeedsPw: $needsPw');

    // Resolve o prefixo do flavor para buscar os dados de perfil cacheados
    String globalPrefix;
    switch (app) {
      case 'grillflow':  globalPrefix = 'grill_'; break;
      case 'tracker':    globalPrefix = 'tracker_'; break;
      case 'flowos':     globalPrefix = 'admin_'; break;
      case 'fitflow':    globalPrefix = 'fitflow_'; break;
      default:           globalPrefix = 'barber_'; break;
    }
    final userPrefix = '${globalPrefix}${email}_';
    final name = prefs.getString('${userPrefix}profile_name');
    final username = prefs.getString('${userPrefix}profile_username');
    final phone = prefs.getString('${userPrefix}profile_phone');
    final photoUrl = prefs.getString('${userPrefix}profile_image_path');

    final user = AuthUser(
      email: email,
      role: role,
      app: app,
      needsPasswordChange: needsPw,
      name: name,
      username: username,
      phone: phone,
      photoUrl: photoUrl,
    );
    ref.read(currentUserProvider.notifier).state = user;
    ref.read(needsPasswordChangeProvider.notifier).state = needsPw;
    ref.read(hasWorkspaceProvider.notifier).state = true;
  }

  /// Envia o token atual ao ConvexClient
  Future<void> _syncTokenWithConvex() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString(_kJwtToken) ?? '';
      final convex = ref.read(convexClientProvider);
      convex.setAuth(token);
    } catch (e) {
      debugPrint('[AuthNotifier] Erro ao sincronizar token com Convex: $e');
    }
  }

  /// Busca as permissões dinâmicas do FGA
  Future<void> _fetchFgaPermissions(String token) async {
    try {
      final authService = ref.read(authServiceProvider);
      final user = ref.read(currentUserProvider);
      if (user == null) return;
      
      if (user.role == 'flowos_admin') {
        final list = await authService.getFgaPermissions(token: token);
        final permissions = list.map((item) => FgaUserPermissions.fromJson(item)).toList();
        FgaPermissionsManager.setAllPermissions(permissions);
        await FgaPermissionsManager.saveToPrefs();
      } else {
        final item = await authService.getMyFgaPermissions(token: token);
        final permissions = FgaUserPermissions.fromJson({
          'email': user.email,
          ...item,
        });
        FgaPermissionsManager.setPermissions(user.email, permissions);
        await FgaPermissionsManager.saveToPrefs();
      }
    } catch (e) {
      debugPrint('[AuthNotifier] Erro ao carregar permissões FGA do servidor: $e');
    }
  }

  // ── Ações públicas ─────────────────────────────────────────────────────────

  /// Realiza o login, enviando o flavor do app para validação no backend
  Future<void> login(String email, String password, {String? staffId, String? staffOrg, String? pin}) async {
    final service = ref.read(authServiceProvider);
    final config  = ref.read(appConfigProvider);
    // O app CorretorLink roda sobre o flavor `alinhamento`, mas o backend
    // precisa validar o acesso como `corretorlink` (role `corretorlink`).
    final isCorretorApp = config.flavor == Flavor.alinhamento &&
        config.initialRoute.contains('/plataformas/corretorlink');
    final result  = await service.login(
      email,
      password,
      flavor: isCorretorApp
          ? 'corretorlink'
          : config.flavor.name, // ex: 'grillflow', 'tracker', 'flowos'
      // Web de restaurante (<slug>.fgaos.com.br): o servidor recusa usuários de outra organização.
      orgSlug: staffOrg ?? (config.flavor == Flavor.grillflow ? GrillRuntimeBootstrap.appliedSlug : null),
      staffId: staffId,
    );

    final token        = result['token'] as String;
    final refreshToken = result['refreshToken'] as String;
    final userData     = result['user'] as Map<String, dynamic>;

    // Salva localmente
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kJwtToken, token);
    await prefs.setString(_kRefreshToken, refreshToken);
    await prefs.setString(_kUserEmail, userData['email'] ?? '');
    await prefs.setString(_kUserRole,  userData['role']  ?? '');
    await prefs.setString(_kUserApp,   userData['app']   ?? '');
    await prefs.setBool(_kNeedsPwChange, userData['needsPasswordChange'] == true);
    await prefs.remove(_kOperatorId);
    // O card é gravado aqui: ao marcar como logado a tela de login já saiu.
    if (staffId != null && pin != null) {
      final secret = GrillOperatorStore.newPin(pin);
      await GrillOperatorStore().save(GrillOperator(
        staffId: staffId,
        email: userData['email'] ?? '',
        role: userData['role'] ?? '',
        app: userData['app'] ?? '',
        accessToken: token,
        refreshToken: refreshToken,
        pinSalt: secret.salt,
        pinHash: secret.hash,
      ));
      await prefs.setString(_kOperatorId, staffId);
    }

    // Atualiza provider do token
    ref.read(authTokenProvider.notifier).state = token;
    AuthNotifier.currentToken = token;

    // Configura o cliente Convex
    final convex = ref.read(convexClientProvider);
    convex.setAuth(token);

    // Atualiza providers
    final user = AuthUser(
      email: userData['email'] ?? '',
      role:  userData['role']  ?? '',
      app:   userData['app']   ?? '',
      needsPasswordChange: userData['needsPasswordChange'] == true,
    );
    ref.read(currentUserProvider.notifier).state = user;
    ref.read(needsPasswordChangeProvider.notifier).state = user.needsPasswordChange;
    ref.read(hasWorkspaceProvider.notifier).state = true;

    state = true;
    
    // Carrega permissões FGA do servidor em background
    _fetchFgaPermissions(token);

    debugPrint('[AuthNotifier] ✅ Login: ${user.email} (${user.role}) → flavor: ${config.flavor.name}');
  }

  /// Força o estado de login bem-sucedido a partir de dados externos (ex: registro no FitFlow)
  Future<void> loginWithToken(String token, String email, String role, String app) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kJwtToken, token);
    // Sem refresh token novo: um antigo renovaria a sessão de outra conta.
    await prefs.remove(_kRefreshToken);
    await prefs.setString(_kUserEmail, email);
    await prefs.setString(_kUserRole, role);
    await prefs.setString(_kUserApp, app);
    await prefs.setBool(_kNeedsPwChange, false);

    // Atualiza provider do token
    ref.read(authTokenProvider.notifier).state = token;
    AuthNotifier.currentToken = token;

    // Configura o cliente Convex
    final convex = ref.read(convexClientProvider);
    convex.setAuth(token);

    // Atualiza providers
    final user = AuthUser(
      email: email,
      role: role,
      app: app,
      needsPasswordChange: false,
    );
    ref.read(currentUserProvider.notifier).state = user;
    ref.read(needsPasswordChangeProvider.notifier).state = false;
    ref.read(hasWorkspaceProvider.notifier).state = true;

    state = true;
    _fetchFgaPermissions(token);

    debugPrint('[AuthNotifier] ✅ Login via token: $email ($role) → app: $app');
  }

  /// Marca localmente que a troca de senha obrigatória foi concluída
  Future<void> completePasswordChange() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kNeedsPwChange, false);
    ref.read(needsPasswordChangeProvider.notifier).state = false;
    
    final user = ref.read(currentUserProvider);
    if (user != null) {
      ref.read(currentUserProvider.notifier).state = AuthUser(
        email: user.email,
        role: user.role,
        app: user.app,
        needsPasswordChange: false,
        name: user.name,
        username: user.username,
        phone: user.phone,
        photoUrl: user.photoUrl,
      );
    }
    debugPrint('[AuthNotifier] Flag de troca de senha atualizada para false localmente.');
  }

  Future<void> _forgetOperatorToken(SharedPreferences prefs) async {
    final operatorId = prefs.getString(_kOperatorId);
    if (operatorId != null) {
      await GrillOperatorStore().updateTokens(operatorId, access: '', refresh: '');
    }
  }

  /// Entra com a sessão guardada no card (o PIN já foi conferido). Funciona sem internet.
  /// Devolve false quando o servidor não aceita mais a sessão: aí é preciso a senha.
  Future<bool> enterAsOperator(GrillOperator op) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kOperatorId, op.staffId);
    await prefs.setString(_kJwtToken, op.accessToken);
    await prefs.setString(_kRefreshToken, op.refreshToken);
    await prefs.setString(_kUserEmail, op.email);
    await prefs.setString(_kUserRole, op.role);
    await prefs.setString(_kUserApp, op.app);
    await prefs.setBool(_kNeedsPwChange, false);

    if (!_isTokenValid(op.accessToken)) {
      // Sem rede não faz sentido segurar a entrada pelas três tentativas.
      final result = await renewSession()
          .timeout(const Duration(seconds: 4), onTimeout: () => SessionRenewal.unavailable);
      if (result == SessionRenewal.rejected) return false;
      if (result == SessionRenewal.renewed) return true;
      if (!_isTokenValid(op.refreshToken)) return false;
    }
    ref.read(authTokenProvider.notifier).state = op.accessToken;
    AuthNotifier.currentToken = op.accessToken;
    await _syncTokenWithConvex();
    await _loadUserFromPrefs(prefs);
    ref.read(hasWorkspaceProvider.notifier).state = true;
    _fetchFgaPermissions(op.accessToken);
    state = true;
    return true;
  }

  /// Volta para os cards. Sem avisar o servidor: isso mataria o token guardado no card.
  Future<void> switchOperator() async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getString(_kOperatorId) == null) return logout();
    await _clearLocalSession(prefs);
  }

  /// Realiza o logout
  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    try {
      final token = prefs.getString(_kJwtToken) ?? '';

      // Notifica o servidor (best-effort, não bloqueia se falhar)
      if (token.isNotEmpty) {
        try {
          await ref.read(authServiceProvider).logout(token);
        } catch (e) {
          debugPrint('[AuthNotifier] Erro ao notificar servidor no logout: $e');
        }
      }
    } catch (e) {
      debugPrint('[AuthNotifier] Erro ao obter token para logout: $e');
    } finally {
      // Quem saiu não recebe mais avisos neste navegador (o servidor apaga a inscrição expirada).
      unawaited(unsubscribeWebPush());
      setAppBadge(0);
      // "Sair" encerra a sessão no servidor, então o PIN deste aparelho deixa de valer.
      await _forgetOperatorToken(prefs);
      // Garante que a sessão local SEMPRE é limpa, mesmo se a rede falhar
      await _clearLocalSession(prefs);
    }
  }

  Future<void> _clearLocalSession(SharedPreferences prefs) async {
    AuthNotifier.currentToken = null;
    await prefs.remove(_kJwtToken);
    await prefs.remove(_kRefreshToken);
    await prefs.remove(_kUserEmail);
    await prefs.remove(_kUserRole);
    await prefs.remove(_kUserApp);
    await prefs.remove(_kNeedsPwChange);
    await prefs.remove(_kOperatorId);
    await prefs.remove('tracker_contract_accepted');

    // ─── Limpa dados de perfil de TODOS os flavors para evitar vazamento entre contas ───
    // Sem isso, foto/nome/telefone de um usuário ficam no dispositivo para o próximo
    final allKeys = prefs.getKeys();
    const profileSuffixes = [
      'profile_name', 'profile_username', 'profile_email',
      'profile_phone', 'profile_image_path',
    ];
    const flavorPrefixes = ['tracker_', 'grill_', 'barber_', 'admin_', 'fitflow_'];

    for (final key in allKeys) {
      final isPrefixed = flavorPrefixes.any((p) => key.startsWith(p));
      final isProfileKey = profileSuffixes.any((s) => key.endsWith(s));
      if (isPrefixed && isProfileKey) {
        await prefs.remove(key);
        debugPrint('[AuthNotifier] Removida chave de perfil: $key');
      }
    }

    // Limpa logo do negócio (não é por usuário, mas deve ser resetado no logout)
    for (final prefix in flavorPrefixes) {
      await prefs.remove('${prefix}business_logo_path');
    }

    ref.read(authTokenProvider.notifier).state = null;

    final convex = ref.read(convexClientProvider);
    convex.setAuth('');

    ref.read(currentUserProvider.notifier).state = null;
    ref.read(hasWorkspaceProvider.notifier).state = false;
    ref.read(needsPasswordChangeProvider.notifier).state = false;

    state = false;
    debugPrint('[AuthNotifier] Sessão encerrada e dados de perfil limpos.');
  }
}
