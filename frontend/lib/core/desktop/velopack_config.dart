import 'package:flutter/foundation.dart';

import '../config/app_config.dart';
import 'velopack_api.dart';

/// URL pública dos releases Velopack (termina com `/`).
///
/// Ex.: `https://api.fgaos.com.br/downloads/windows/bragas/`
class VelopackConfig {
  VelopackConfig._();

  static const String updateUrlOverride = String.fromEnvironment(
    'VELOPACK_UPDATE_URL',
    defaultValue: '',
  );

  static const String publicApiBase = String.fromEnvironment(
    'VELOPACK_API_BASE',
    defaultValue: 'https://api.fgaos.com.br',
  );

  /// Resolve URL de updates para o cliente white-label atual.
  static String resolveUpdateUrl({String? orgSlug}) {
    if (updateUrlOverride.isNotEmpty) {
      return updateUrlOverride.endsWith('/')
          ? updateUrlOverride
          : '$updateUrlOverride/';
    }
    final slug = (orgSlug ?? '').trim().toLowerCase();
    if (slug.isEmpty || slug == 'grillflow') return '';
    final base = publicApiBase.replaceAll(RegExp(r'/+$'), '');
    return '$base/downloads/windows/$slug/';
  }

  static bool enabledForFlavor(Flavor flavor) =>
      !kIsWeb && velopackSupported && flavor == Flavor.grillflow;
}
