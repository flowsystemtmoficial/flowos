import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../../../core/utils/url_helper.dart';
import '../config/client_config.dart';
import '../services/error_reporter.dart';

class ConvexClient {
  final String baseUrl;
  String? _sessionToken;

  ConvexClient({required this.baseUrl});

  String get _effectiveBaseUrl {
    if (baseUrl.isNotEmpty) {
      return baseUrl.replaceAll(RegExp(r'/$'), '');
    }
    // PWA instalado: URL relativa pode falhar — usa origem absoluta do host.
    if (kIsWeb) {
      return Uri.base.origin;
    }
    return baseUrl;
  }

  void setToken(String? token) {
    _sessionToken = token;
  }

  Future<dynamic> _request(
    String type,
    String path,
    Map<String, dynamic> args, {
    bool skipToken = false,
    bool useClerkAuth = false,
  }) async {
    final url = Uri.parse('$_effectiveBaseUrl/api/$type');
    final Map<String, dynamic> finalArgs = Map.from(args);

    if (!skipToken && _sessionToken != null && !finalArgs.containsKey('token')) {
      finalArgs['token'] = _sessionToken;
    }

    final headers = <String, String>{
      'Content-Type': 'application/json',
      'X-Org-Slug': ClientConfig.orgSlug,
      'X-App-Flavor': 'fitflow',
    };
    if (_sessionToken != null && _sessionToken!.isNotEmpty) {
      headers['Authorization'] = 'Bearer $_sessionToken';
    }

    debugPrint('Convex Request [$type]: $path with args: ${finalArgs.keys.toList()}');

    try {
      final response = await http.post(
        url,
        headers: headers,
        body: jsonEncode({
          'path': path,
          'args': finalArgs,
          'format': 'json',
        }),
      ).timeout(const Duration(seconds: 10));

      AppErrorReporter.instance.addBreadcrumb(
        path: path,
        status: response.statusCode,
        snippet: response.body.length > 280 ? response.body.substring(0, 280) : response.body,
      );

      if (response.statusCode != 200) {
        debugPrint('Convex Error [$path]: ${response.statusCode} - ${response.body}');
        AppErrorReporter.instance.captureApi(
          path: path,
          status: response.statusCode,
          body: response.body,
        );
        try {
          final errorBody = jsonDecode(response.body);
          if (errorBody is Map) {
            final msg = errorBody['errorMessage'] ??
                errorBody['message'] ??
                errorBody['error'];
            if (msg != null && msg.toString().trim().isNotEmpty) {
              throw Exception(msg.toString().trim());
            }
          }
        } on Exception {
          rethrow;
        } catch (_) {
          // JSON inválido — cai no erro genérico abaixo.
        }
        throw Exception('Failed to execute $type: $path. Body: ${response.body}');
      }

      final data = jsonDecode(response.body);
      if (data is Map && data.containsKey('status') && data['status'] == 'error') {
        final msg = data['errorMessage'] ?? 'Error executing $type: $path';
        debugPrint('Convex Status Error [$path]: $msg');
        AppErrorReporter.instance.captureConvexStatusError(path: path, errorMessage: msg.toString());
        throw Exception(msg);
      }
      final value = data['value'] ?? data;
      // Upload/foto no PWA: nunca devolver http://IP (Mixed Content).
      if (value is String &&
          (path == 'auth:generateUploadUrl' || path == 'files:getUrl')) {
        return normalizeUrl(value);
      }
      return value;
    } catch (e, stack) {
      final msg = e.toString();
      if (!msg.contains('Failed to execute') && !msg.contains('Error executing')) {
        AppErrorReporter.instance.captureNetwork(e, stack, apiRoute: path);
      }
      rethrow;
    }
  }

  Future<dynamic> query(String path, [Map<String, dynamic> args = const {}, bool skipToken = false]) {
    return _request('query', path, args, skipToken: skipToken);
  }

  Future<dynamic> mutation(String path, [Map<String, dynamic> args = const {}, bool skipToken = false, bool useClerkAuth = false]) {
    return _request('mutation', path, args, skipToken: skipToken, useClerkAuth: useClerkAuth);
  }

  Future<dynamic> action(String path, [Map<String, dynamic> args = const {}, bool skipToken = false]) {
    return _request('action', path, args, skipToken: skipToken);
  }
}
