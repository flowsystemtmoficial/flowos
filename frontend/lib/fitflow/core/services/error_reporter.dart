import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../config/client_config.dart';

const _kTokenKey = 'auth_jwt_token';
const _kUserKey = 'fightflow_cached_user';
const _kDedupeWindow = Duration(seconds: 60);
const _kMaxBreadcrumbs = 10;
const _reportPath = 'app_errors:report';

class FitflowRouteObserver extends NavigatorObserver {
  FitflowRouteObserver._();
  static final FitflowRouteObserver instance = FitflowRouteObserver._();

  String currentRoute = '/';

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _sync();
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    _sync();
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _sync();
  }

  void _sync() {
    final nav = navigator;
    if (nav == null) return;
    try {
      currentRoute = GoRouter.of(nav.context).routeInformationProvider.value.uri.path;
    } catch (_) {
      final name = nav.widget.toString();
      if (name.isNotEmpty) currentRoute = name;
    }
  }
}

class FitflowErrorReporter {
  FitflowErrorReporter._();
  static final FitflowErrorReporter instance = FitflowErrorReporter._();

  final List<Map<String, dynamic>> _breadcrumbs = [];
  final Map<String, DateTime> _recent = {};

  void addBreadcrumb({
    required String path,
    int? status,
    String? snippet,
  }) {
    if (path == _reportPath) return;
    _breadcrumbs.add({
      'path': path,
      'status': status,
      'snippet': snippet,
      'at': DateTime.now().toUtc().toIso8601String(),
    });
    if (_breadcrumbs.length > _kMaxBreadcrumbs) {
      _breadcrumbs.removeAt(0);
    }
  }

  List<Map<String, dynamic>> get breadcrumbs => List.unmodifiable(_breadcrumbs);

  void captureFlutter(FlutterErrorDetails details) {
    capture(
      details.exception,
      details.stack,
      type: 'flutter',
    );
  }

  void capture(Object error, StackTrace? stack, {String type = 'zone'}) {
    final message = error.toString();
    if (message.contains(_reportPath)) return;
    unawaited(_send(
      type: type,
      message: message,
      stack: stack?.toString() ?? (error is Error ? error.stackTrace?.toString() : null),
    ));
  }

  void captureApi({
    required String path,
    required int status,
    required String body,
  }) {
    if (path == _reportPath) return;
    if (status < 500) return;
    unawaited(_send(
      type: 'api',
      message: 'HTTP $status em $path',
      stack: body,
      extra: {'path': path, 'status': status},
    ));
  }

  Future<void> _send({
    required String type,
    required String message,
    String? stack,
    Map<String, dynamic>? extra,
  }) async {
    final fingerprint = _fingerprint(type, message, stack);
    final now = DateTime.now();
    final last = _recent[fingerprint];
    if (last != null && now.difference(last) < _kDedupeWindow) return;
    _recent[fingerprint] = now;
    if (_recent.length > 80) {
      _recent.remove(_recent.keys.first);
    }
    try {
      final payload = await _buildPayload(
        type: type,
        message: message,
        stack: stack,
        fingerprint: fingerprint,
        extra: extra,
      );
      final uri = Uri.parse('${_baseUrl()}/api/mutation');
      await http
          .post(
            uri,
            headers: await _headers(),
            body: jsonEncode({
              'path': _reportPath,
              'args': payload,
              'format': 'json',
            }),
          )
          .timeout(const Duration(seconds: 8));
    } catch (e) {
      debugPrint('[FitflowErrorReporter] falha ao enviar: $e');
    }
  }

  Future<Map<String, dynamic>> _buildPayload({
    required String type,
    required String message,
    required String fingerprint,
    String? stack,
    Map<String, dynamic>? extra,
  }) async {
    String? token;
    Map<String, dynamic>? user;
    try {
      final prefs = await SharedPreferences.getInstance();
      token = prefs.getString(_kTokenKey);
      final userStr = prefs.getString(_kUserKey);
      if (userStr != null) {
        user = jsonDecode(userStr) as Map<String, dynamic>;
      }
    } catch (_) {}

    final jwt = _decodeJwt(token);
    final size = _screenSize();

    return {
      'fingerprint': fingerprint,
      'errorType': type,
      'message': message,
      'stack': stack,
      'userEmail': user?['email'] ?? jwt?['email'],
      'userId': user?['id']?.toString() ?? user?['_id']?.toString() ?? jwt?['sub']?.toString(),
      'userRole': user?['role'] ?? jwt?['role'],
      'organizationId': user?['organizationId'] ?? user?['organization_id'],
      'organizationName': user?['ctName'] ?? user?['organizationName'],
      'organizationSlug': ClientConfig.orgSlug,
      'currentRoute': FitflowRouteObserver.instance.currentRoute,
      'platform': _platform(),
      'osVersion': _osVersion(),
      'deviceModel': _deviceModel(),
      'appName': ClientConfig.appName,
      'appVersion': const String.fromEnvironment('APP_VERSION', defaultValue: ''),
      'screenSize': size,
      'breadcrumbs': breadcrumbs,
      'extra': ?extra,
    };
  }

  Future<Map<String, String>> _headers() async {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'X-Org-Slug': ClientConfig.orgSlug,
      'X-App-Flavor': 'fitflow',
    };
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString(_kTokenKey);
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }
    } catch (_) {}
    return headers;
  }

  static String _baseUrl() {
    if (kIsWeb) {
      final host = Uri.base.host;
      if (host != 'localhost' && host != '127.0.0.1' && host.isNotEmpty) {
        return '';
      }
      return 'http://localhost:4000';
    }
    if (kDebugMode) return 'http://10.0.2.2:4000';
    return ClientConfig.serverUrl;
  }

  static String _platform() {
    if (kIsWeb) return 'web';
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return 'android';
      case TargetPlatform.iOS:
        return 'ios';
      default:
        return defaultTargetPlatform.name;
    }
  }

  static String? _osVersion() {
    if (kIsWeb) return 'web';
    return defaultTargetPlatform.name;
  }

  static String? _deviceModel() {
    if (kIsWeb) return 'browser';
    return defaultTargetPlatform.name;
  }

  static String? _screenSize() {
    try {
      final views = WidgetsBinding.instance.platformDispatcher.views;
      if (views.isEmpty) return null;
      final size = views.first.physicalSize / views.first.devicePixelRatio;
      return '${size.width.round()}x${size.height.round()}';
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
      return jsonDecode(utf8.decode(base64Url.decode(payload))) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  static String _fingerprint(String type, String message, String? stack) {
    final frames = (stack ?? '')
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .take(4)
        .join('|');
    final raw = '$type|${message.trim()}|$frames';
    final bytes = utf8.encode(raw);
    // FNV-1a 32-bit — compatível com Flutter Web (int64 literal quebra no JS).
    var h1 = 2166136261;
    var h2 = 2166136261;
    for (var i = 0; i < bytes.length; i++) {
      h1 ^= bytes[i];
      h1 = (h1 * 16777619) & 0xFFFFFFFF;
      h2 ^= bytes[bytes.length - 1 - i];
      h2 = (h2 * 16777619) & 0xFFFFFFFF;
    }
    return '${h1.toRadixString(16).padLeft(8, '0')}${h2.toRadixString(16).padLeft(8, '0')}';
  }
}
