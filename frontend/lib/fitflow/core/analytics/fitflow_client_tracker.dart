import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../config/client_config.dart';
import '../pwa/pwa_utils.dart';
import '../services/error_reporter.dart';
import 'fitflow_device_id.dart';

const _kTokenKey = 'auth_jwt_token';
const _kHeartbeatPath = 'app_clients:heartbeat';

class FitflowClientTracker {
  FitflowClientTracker._();

  static final FitflowClientTracker instance = FitflowClientTracker._();

  static String resolveBaseUrl() => fitflowErrorReporterConfig().resolveBaseUrl();

  static String resolveChannel() {
    if (!kIsWeb) return 'apk';
    if (!isStandalonePwa()) return 'web';
    if (isIosWeb()) return 'pwa_ios';
    return 'pwa_android';
  }

  Future<void> sendHeartbeat({
    String? organizationSlug,
    String? organizationId,
    Map<String, dynamic>? user,
  }) async {
    final slug = (organizationSlug ?? ClientConfig.orgSlug).trim();
    if (slug.isEmpty || slug == 'fitflow') return;

    try {
      final deviceId = await getFitflowDeviceId();
      final channel = resolveChannel();
      final isStandalone = kIsWeb && isStandalonePwa();
      final payload = await _buildPayload(
        deviceId: deviceId,
        channel: channel,
        isStandalone: isStandalone,
        organizationSlug: slug,
        organizationId: organizationId,
        user: user,
      );

      final sent = await _postPayload(payload);
      if (!sent) {
        debugPrint('[FitflowClientTracker] heartbeat failed (non-blocking)');
      }
    } catch (e) {
      debugPrint('[FitflowClientTracker] heartbeat error: $e');
    }
  }

  Future<Map<String, dynamic>> _buildPayload({
    required String deviceId,
    required String channel,
    required bool isStandalone,
    required String organizationSlug,
    String? organizationId,
    Map<String, dynamic>? user,
  }) async {
    Map<String, dynamic>? cachedUser = user;
    String? token;

    try {
      final prefs = await SharedPreferences.getInstance();
      token = prefs.getString(_kTokenKey);
      cachedUser ??= _decodeCachedUser(prefs.getString('fightflow_cached_user'));
    } catch (_) {}

    final jwt = _decodeJwt(token);

    return {
      'deviceId': deviceId,
      'channel': channel,
      'isStandalone': isStandalone,
      'organizationSlug': organizationSlug,
      if (organizationId != null && organizationId.isNotEmpty)
        'organizationId': organizationId,
      'userEmail': cachedUser?['email'] ?? jwt?['email'],
      'userId': cachedUser?['id']?.toString() ??
          cachedUser?['_id']?.toString() ??
          jwt?['sub']?.toString(),
      'deviceModel': _deviceModel(),
      'osVersion': _osVersion(),
      'appVersion': const String.fromEnvironment('APP_VERSION', defaultValue: ''),
      'pwaInstalled': kIsWeb && wasFitflowPwaInstalled(),
    };
  }

  Future<bool> _postPayload(Map<String, dynamic> payload) async {
    try {
      final uri = Uri.parse('${resolveBaseUrl()}/api/mutation');
      final headers = <String, String>{
        'Content-Type': 'application/json',
        'X-App-Flavor': 'fitflow',
        'X-Org-Slug': payload['organizationSlug']?.toString() ?? ClientConfig.orgSlug,
      };

      try {
        final prefs = await SharedPreferences.getInstance();
        final token = prefs.getString(_kTokenKey);
        if (token != null && token.isNotEmpty) {
          headers['Authorization'] = 'Bearer $token';
        }
      } catch (_) {}

      final response = await http
          .post(
            uri,
            headers: headers,
            body: jsonEncode({
              'path': _kHeartbeatPath,
              'args': payload,
              'format': 'json',
            }),
          )
          .timeout(const Duration(seconds: 8));

      return response.statusCode >= 200 && response.statusCode < 300;
    } catch (_) {
      return false;
    }
  }

  static Map<String, dynamic>? _decodeCachedUser(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      return jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  static Map<String, dynamic>? _decodeJwt(String? token) {
    if (token == null || token.isEmpty) return null;
    final parts = token.split('.');
    if (parts.length < 2) return null;
    try {
      var payload = parts[1];
      final pad = payload.length % 4;
      if (pad == 2) payload += '==';
      if (pad == 3) payload += '=';
      return jsonDecode(utf8.decode(base64Url.decode(payload)))
          as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  static String? _osVersion() => kIsWeb ? 'web' : defaultTargetPlatform.name;

  static String? _deviceModel() {
    if (kIsWeb) {
      if (isIosWeb()) return 'iphone_browser';
      if (isMobileWeb()) return 'mobile_browser';
      return 'desktop_browser';
    }
    return defaultTargetPlatform.name;
  }
}
