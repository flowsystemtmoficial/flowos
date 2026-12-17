import 'dart:async';
import 'dart:convert';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _kTokenKey = 'auth_jwt_token';
const _kQueueKey = 'app_error_report_queue';
const _kSessionActiveKey = 'app_error_session_active';
const _kCleanExitKey = 'app_error_clean_exit';
const _kLastRouteKey = 'app_error_last_route';
const _kLastStateKey = 'app_error_last_state';
const _kMaxQueue = 40;
const _kMaxBreadcrumbs = 10;
const _kReportPath = 'app_errors:report';

// Proteção contra "tempestade" de erros (ex.: um erro repetido a cada frame ou o contexto WebGL sendo perdido em loop):
// o mesmo erro só é enviado 1× a cada 60 s, no máximo 20 envios por minuto, e se o servidor de relatórios não
// responder, os envios pausam por 2 min (sem encher a fila do SharedPreferences a cada frame).
const _kDedupeJanela = Duration(seconds: 60);
const _kMaxPorMinuto = 20;
const _kPausaSemServidor = Duration(minutes: 2);

class AppErrorReporterConfig {
  final String sourceApp;
  final String appName;
  final String? orgSlug;
  final String? userCacheKey;
  final String Function() resolveBaseUrl;

  const AppErrorReporterConfig({
    required this.sourceApp,
    required this.appName,
    this.orgSlug,
    this.userCacheKey,
    required this.resolveBaseUrl,
  });
}

class AppErrorRouteObserver extends NavigatorObserver {
  AppErrorRouteObserver._();
  static final AppErrorRouteObserver instance = AppErrorRouteObserver._();

  String currentRoute = '/';

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) => _sync();

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) => _sync();

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) => _sync();

  void _sync() {
    final nav = navigator;
    if (nav == null) return;
    try {
      currentRoute = GoRouter.of(nav.context).routeInformationProvider.value.uri.path;
    } catch (_) {}
  }
}

class AppErrorReporter {
  AppErrorReporter._();
  static final AppErrorReporter instance = AppErrorReporter._();

  static AppErrorReporterConfig? _config;

  final List<Map<String, dynamic>> _breadcrumbs = [];
  final Map<String, DateTime> _ultimoEnvio = {};
  final List<DateTime> _enviosRecentes = [];
  DateTime? _pausadoAte;
  static PackageInfo? _packageInfo;

  static void configure(AppErrorReporterConfig config) {
    _config = config;
  }

  static Future<void> initialize() async {
    await _detectPreviousNativeCrash();
    await instance.flushQueue();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kSessionActiveKey, true);
    await prefs.setBool(_kCleanExitKey, false);
    WidgetsBinding.instance.addObserver(_LifecycleObserver.instance);
  }

  static void setupGlobalHandlers() {
    final previous = FlutterError.onError;
    FlutterError.onError = (details) {
      previous?.call(details);
      FlutterError.presentError(details);
      instance.captureFlutter(details);
    };
    PlatformDispatcher.instance.onError = (error, stack) {
      instance.capture(error, stack, type: 'zone');
      return true;
    };
  }

  static Future<void> recordLifecycle(String state) async {
    if (kIsWeb) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kLastStateKey, state);
      await prefs.setString(_kLastRouteKey, AppErrorRouteObserver.instance.currentRoute);
      if (state == 'resumed') {
        await prefs.setBool(_kSessionActiveKey, true);
        await prefs.setBool(_kCleanExitKey, false);
      }
    } catch (_) {}
  }

  static Future<void> markCleanExit() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kCleanExitKey, true);
    await prefs.setBool(_kSessionActiveKey, false);
  }

  void addBreadcrumb({required String path, int? status, String? snippet}) {
    if (path == _kReportPath) return;
    _breadcrumbs.add({
      'path': path,
      'status': status,
      'snippet': snippet,
      'at': DateTime.now().toUtc().toIso8601String(),
    });
    if (_breadcrumbs.length > _kMaxBreadcrumbs) _breadcrumbs.removeAt(0);
  }

  List<Map<String, dynamic>> get breadcrumbs => List.unmodifiable(_breadcrumbs);

  void captureFlutter(FlutterErrorDetails details) {
    capture(details.exception, details.stack, type: 'flutter');
  }

  void captureHandled(Object error, StackTrace? stack, {String? context}) {
    capture(
      error,
      stack,
      type: 'handled',
      extra: context != null ? {'context': context} : null,
    );
  }

  void captureNative(String message, {String? stack, Map<String, dynamic>? extra}) {
    unawaited(_send(type: 'native', message: message, stack: stack, extra: extra));
  }

  void capture(Object error, StackTrace? stack, {String type = 'zone', Map<String, dynamic>? extra}) {
    final message = error.toString();
    if (message.contains(_kReportPath)) return;
    // Ruído do engine web: a view já foi descartada (hot restart, aba fechando/recarregando)
    // e um último frame ainda tenta renderizar. Não é bug do app.
    if (message.contains('Trying to render a disposed EngineFlutterView')) return;
    unawaited(_send(
      type: type,
      message: message,
      stack: stack?.toString() ?? (error is Error ? error.stackTrace?.toString() : null),
      extra: extra,
    ));
  }

  void captureApi({required String path, required int status, required String body}) {
    if (path == _kReportPath) return;
    if (status < 400) return;
    unawaited(_send(
      type: 'api',
      message: 'HTTP $status em $path',
      stack: body,
      extra: {'path': path, 'status': status},
    ));
  }

  void captureNetwork(Object error, StackTrace? stack, {required String apiRoute}) {
    unawaited(_send(
      type: 'network',
      message: error.toString(),
      stack: stack?.toString(),
      extra: {'path': apiRoute},
    ));
  }

  void captureConvexStatusError({required String path, required String errorMessage}) {
    unawaited(_send(
      type: 'api',
      message: errorMessage,
      stack: null,
      extra: {'path': path, 'status': 'convex_error'},
    ));
  }

  Future<void> flushQueue() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kQueueKey);
    if (raw == null || raw.isEmpty) return;

    List<dynamic> queue;
    try {
      queue = jsonDecode(raw) as List<dynamic>;
    } catch (_) {
      await prefs.remove(_kQueueKey);
      return;
    }

    final remaining = <dynamic>[];
    for (int i = 0; i < queue.length; i++) {
      final item = queue[i];
      if (item is! Map) continue;
      final ok = await _postPayload(Map<String, dynamic>.from(item));
      if (!ok) {
        remaining.addAll(queue.sublist(i));
        break;
      }
    }

    if (remaining.isEmpty) {
      await prefs.remove(_kQueueKey);
    } else {
      await prefs.setString(_kQueueKey, jsonEncode(remaining));
    }
  }

  Future<void> _send({
    required String type,
    required String message,
    String? stack,
    Map<String, dynamic>? extra,
  }) async {
    if (_config == null) return;
    final fingerprint = _fingerprint(type, message, stack);
    final agora = DateTime.now();
    if (_pausadoAte != null && agora.isBefore(_pausadoAte!)) return;
    final ultimo = _ultimoEnvio[fingerprint];
    if (ultimo != null && agora.difference(ultimo) < _kDedupeJanela) return;
    _enviosRecentes.removeWhere((t) => agora.difference(t) > const Duration(minutes: 1));
    if (_enviosRecentes.length >= _kMaxPorMinuto) return;
    _ultimoEnvio[fingerprint] = agora;
    _enviosRecentes.add(agora);
    if (_ultimoEnvio.length > 200) _ultimoEnvio.clear();
    try {
      final payload = await _buildPayload(
        type: type,
        message: message,
        stack: stack,
        fingerprint: fingerprint,
        extra: extra,
      );
      final sent = await _postPayload(payload);
      if (!sent) {
        // Servidor de relatórios fora do ar (ex.: localhost:4000 sem o backend local): pausa e guarda só este.
        _pausadoAte = DateTime.now().add(_kPausaSemServidor);
        await _enqueue(payload);
      }
    } catch (e) {
      debugPrint('[AppErrorReporter] falha ao enviar: $e');
    }
  }

  Future<bool> _postPayload(Map<String, dynamic> payload) async {
    final config = _config;
    if (config == null) return false;
    try {
      final uri = Uri.parse('${config.resolveBaseUrl()}/api/mutation');
      final response = await http
          .post(
            uri,
            headers: await _headers(),
            body: jsonEncode({
              'path': _kReportPath,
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

  Future<void> _enqueue(Map<String, dynamic> payload) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_kQueueKey);
      final queue = raw == null ? <dynamic>[] : List<dynamic>.from(jsonDecode(raw) as List);
      queue.add(payload);
      while (queue.length > _kMaxQueue) {
        queue.removeAt(0);
      }
      await prefs.setString(_kQueueKey, jsonEncode(queue));
    } catch (e) {
      debugPrint('[AppErrorReporter] falha ao enfileirar: $e');
    }
  }

  Future<Map<String, dynamic>> _buildPayload({
    required String type,
    required String message,
    required String fingerprint,
    String? stack,
    Map<String, dynamic>? extra,
  }) async {
    final config = _config!;
    String? token;
    Map<String, dynamic>? user;
    try {
      final prefs = await SharedPreferences.getInstance();
      token = prefs.getString(_kTokenKey);
      if (config.userCacheKey != null) {
        final userStr = prefs.getString(config.userCacheKey!);
        if (userStr != null) user = jsonDecode(userStr) as Map<String, dynamic>;
      }
    } catch (_) {}

    await _loadDeviceInfo();
    var appVersion = const String.fromEnvironment('APP_VERSION', defaultValue: '');
    if (appVersion.isEmpty) {
      try {
        _packageInfo ??= await PackageInfo.fromPlatform();
        appVersion = '${_packageInfo!.version}+${_packageInfo!.buildNumber}';
      } catch (_) {}
    }

    final context = <String, dynamic>{
      'locale': WidgetsBinding.instance.platformDispatcher.locale.toLanguageTag(),
      if (kIsWeb) 'url': Uri.base.toString(),
      if (kIsWeb) 'webHost': Uri.base.host,
      if (extra != null) ...extra,
    };

    final jwt = _decodeJwt(token);
    return {
      'fingerprint': fingerprint,
      'errorType': type,
      'message': message,
      'stack': stack,
      'sourceApp': config.sourceApp,
      'userEmail': user?['email'] ?? jwt?['email'],
      'userId': user?['id']?.toString() ?? user?['_id']?.toString() ?? jwt?['sub']?.toString(),
      'userRole': user?['role'] ?? jwt?['role'],
      'organizationId': user?['organizationId'] ?? user?['organization_id'],
      'organizationName': user?['ctName'] ?? user?['organizationName'],
      'organizationSlug': config.orgSlug,
      'currentRoute': AppErrorRouteObserver.instance.currentRoute,
      'platform': _platform(),
      'osVersion': _osVersion(),
      'deviceModel': _deviceModel(),
      'appName': config.appName,
      'appVersion': appVersion,
      'screenSize': _screenSize(),
      'breadcrumbs': breadcrumbs,
      'extra': context,
    };
  }

  Future<Map<String, String>> _headers() async {
    final config = _config!;
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'X-App-Flavor': config.sourceApp == 'flowos' ? 'flowos' : config.sourceApp,
    };
    if (config.orgSlug != null && config.orgSlug!.isNotEmpty) {
      headers['X-Org-Slug'] = config.orgSlug!;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString(_kTokenKey);
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }
    } catch (_) {}
    return headers;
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

  static String? _osVersion() => _deviceOs;
  static String? _deviceModel() => _deviceModelName;

  static String? _deviceOs;
  static String? _deviceModelName;
  static bool _deviceInfoLoaded = false;

  /// Lê SO/modelo reais uma única vez (device_info_plus); falha silenciosa.
  static Future<void> _loadDeviceInfo() async {
    if (_deviceInfoLoaded) return;
    _deviceInfoLoaded = true;
    try {
      final d = (await DeviceInfoPlugin().deviceInfo).data;
      String? s(String k) => d[k]?.toString();
      if (kIsWeb) {
        _deviceOs = s('platform');
        _deviceModelName = [s('browserName'), s('userAgent')]
            .whereType<String>()
            .where((e) => e.isNotEmpty && e != 'BrowserName.unknown')
            .join(' | ');
      } else {
        switch (defaultTargetPlatform) {
          case TargetPlatform.android:
            final v = d['version'];
            final rel = v is Map ? v['release']?.toString() : null;
            _deviceOs = rel != null ? 'Android $rel' : 'Android';
            _deviceModelName = [s('manufacturer'), s('model')]
                .whereType<String>()
                .where((e) => e.isNotEmpty)
                .join(' ');
          case TargetPlatform.iOS:
            _deviceOs = 'iOS ${s('systemVersion') ?? ''}'.trim();
            final uts = d['utsname'];
            _deviceModelName =
                uts is Map ? uts['machine']?.toString() : s('model');
          default:
            _deviceOs = s('productName') ?? s('osRelease') ?? s('prettyName');
            _deviceModelName = s('computerName') ?? s('model');
        }
      }
    } catch (_) {}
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

  static Future<void> _detectPreviousNativeCrash() async {
    // Na web não existe crash nativo: fechar/recarregar a aba não dispara
    // paused/detached e gerava falso positivo a cada reload.
    if (kIsWeb) return;
    final prefs = await SharedPreferences.getInstance();
    final wasActive = prefs.getBool(_kSessionActiveKey) ?? false;
    final cleanExit = prefs.getBool(_kCleanExitKey) ?? true;
    if (wasActive && !cleanExit) {
      instance.captureNative(
        'App encerrado inesperadamente (possível crash nativo ou kill pelo SO)',
        extra: {
          'detection': 'session_marker',
          'lastRoute': prefs.getString(_kLastRouteKey),
          'lastLifecycleState': prefs.getString(_kLastStateKey),
        },
      );
    }
  }
}

class _LifecycleObserver with WidgetsBindingObserver {
  _LifecycleObserver._();
  static final _LifecycleObserver instance = _LifecycleObserver._();

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.detached ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      unawaited(AppErrorReporter.markCleanExit());
    }
    unawaited(AppErrorReporter.recordLifecycle(state.name));
    if (state == AppLifecycleState.resumed) {
      unawaited(AppErrorReporter.instance.flushQueue());
    }
  }
}

Future<void> runWithErrorReporting({
  required AppErrorReporterConfig config,
  required Future<void> Function() body,
}) async {
  AppErrorReporter.configure(config);
  AppErrorReporter.setupGlobalHandlers();
  runZonedGuarded(() async {
    WidgetsFlutterBinding.ensureInitialized();
    await AppErrorReporter.initialize();
    await body();
  }, (error, stack) {
    AppErrorReporter.instance.capture(error, stack, type: 'zone');
  });
}

String defaultErrorReporterBaseUrl({String productionUrl = 'https://api.fgaos.com.br'}) {
  if (kIsWeb) {
    return productionUrl;
  }
  if (kDebugMode) return 'http://10.0.2.2:4000';
  return productionUrl;
}

/// Use em blocos `catch` para reportar erros tratados manualmente.
void reportHandledError(Object error, StackTrace? stack, {String? context}) {
  AppErrorReporter.instance.captureHandled(error, stack, context: context);
}
