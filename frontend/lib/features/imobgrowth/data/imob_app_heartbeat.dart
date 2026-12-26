import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:flow_os/fitflow/core/pwa/pwa_utils.dart';
import 'package:flow_os/features/imobgrowth/data/imobgrowth_repository.dart';

/// Avisa o servidor qual aparelho e versão estão em uso (tela ImobGrowth App do painel).
/// Falha nunca atrapalha o app.
class ImobAppHeartbeat {
  ImobAppHeartbeat._();
  static const _deviceKey = 'imob_device_id';
  static String? _tenant;
  static DateTime? _nextAt;

  static Future<void> send(ImobGrowthRepository repo, {required String tenantId}) async {
    final now = DateTime.now();
    if (_tenant == tenantId && _nextAt != null && now.isBefore(_nextAt!)) return;
    _tenant = tenantId;
    _nextAt = now.add(const Duration(minutes: 10)); // nova tentativa se falhar
    try {
      final info = await PackageInfo.fromPlatform();
      await repo.appHeartbeat({
        'deviceId': await _deviceId(),
        'channel': _channel(),
        'appVersion': info.version,
        'versionCode': info.buildNumber,
        'os': defaultTargetPlatform.name,
      });
      _nextAt = now.add(const Duration(hours: 6));
    } catch (e) {
      debugPrint('[ImobGrowth] aparelho não registrado: $e');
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
