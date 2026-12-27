import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:flow_os/core/network/convex_client.dart';
import 'package:flow_os/fitflow/core/pwa/pwa_utils.dart';

/// Avisa o servidor qual aparelho e versão estão em uso (telas App e Web do painel).
/// Falha nunca atrapalha o app.
class GrillAppHeartbeat {
  GrillAppHeartbeat._();
  static const _deviceKey = 'grill_device_id';
  static String? _org;
  static DateTime? _nextAt;

  static Future<void> send(ConvexClient client, {required String orgSlug}) async {
    // O PDV de computador tem a própria telemetria.
    if (!kIsWeb && defaultTargetPlatform != TargetPlatform.android) return;
    final now = DateTime.now();
    if (_org == orgSlug && _nextAt != null && now.isBefore(_nextAt!)) return;
    _org = orgSlug;
    _nextAt = now.add(const Duration(minutes: 10)); // nova tentativa se falhar
    try {
      final info = await PackageInfo.fromPlatform();
      await client.mutation('grill:appHeartbeat', {
        'deviceId': await _deviceId(),
        'channel': _channel(),
        'appVersion': info.version,
        'versionCode': info.buildNumber,
        'os': defaultTargetPlatform.name,
      });
      _nextAt = now.add(const Duration(hours: 6));
    } catch (e) {
      debugPrint('[GrillFlow] aparelho não registrado: $e');
    }
  }

  static String _channel() {
    if (!kIsWeb) return 'apk';
    if (!isStandalonePwa()) return 'web';
    return isIosWeb() ? 'pwa_ios' : 'pwa_android';
  }

  /// Id aleatório desta instalação: não identifica o aparelho fora do app.
  static Future<String> _deviceId() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_deviceKey);
    if (saved != null && saved.isNotEmpty) return saved;
    final random = Random.secure();
    final id = List.generate(16, (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
    await prefs.setString(_deviceKey, id);
    return id;
  }
}
