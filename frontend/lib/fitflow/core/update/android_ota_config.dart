import 'package:flutter/foundation.dart';

import '../../../core/config/app_config.dart';
import '../config/client_config.dart';

/// Feed OTA white-label: `/downloads/android/{slug}/latest.json` em api.fgaos.com.br.
class AndroidOtaConfig {
  AndroidOtaConfig._();

  static const String apiBaseOverride = String.fromEnvironment(
    'ANDROID_OTA_API_BASE',
    defaultValue: '',
  );

  static const String publicApiBase = String.fromEnvironment(
    'VELOPACK_API_BASE',
    defaultValue: 'https://api.fgaos.com.br',
  );

  static String get _apiBase {
    final override = apiBaseOverride.trim();
    if (override.isNotEmpty) {
      return override.replaceAll(RegExp(r'/+$'), '');
    }
    return publicApiBase.replaceAll(RegExp(r'/+$'), '');
  }

  static String resolveLatestUrl({String? orgSlug}) {
    final slug = (orgSlug ?? ClientConfig.orgSlug).trim().toLowerCase();
    if (slug.isEmpty || slug == 'fitflow') return '';
    return '$_apiBase/downloads/android/$slug/latest.json';
  }

  static bool enabledForFlavor(Flavor flavor) =>
      !kIsWeb && flavor == Flavor.fitflow && ClientConfig.isCustomClient;
}
