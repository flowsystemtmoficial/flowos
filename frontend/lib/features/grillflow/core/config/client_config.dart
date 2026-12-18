import 'package:flutter/material.dart';

/// Marca do GrillFlow. Valores de compilação (`--dart-define`, APK/desktop white-label) e,
/// no web, sobrescritos em runtime por [applyRuntime] quando o host é `<slug>.fgaos.com.br`.
class ClientConfig {
  ClientConfig._();

  static const String _envOrgSlug = String.fromEnvironment(
    'ORG_SLUG',
    defaultValue: 'grillflow',
  );
  static const String _envAppName = String.fromEnvironment(
    'APP_NAME',
    defaultValue: 'GrillFlow',
  );
  static const String _envPrimary = String.fromEnvironment(
    'PRIMARY_COLOR',
    defaultValue: 'FF4500',
  );
  static const String _envSecondary = String.fromEnvironment(
    'SECONDARY_COLOR',
    defaultValue: 'FFB300',
  );
  static const String _envLogoUrl = String.fromEnvironment(
    'LOGO_URL',
    defaultValue: '',
  );

  static String? _rtOrgSlug;
  static String? _rtAppName;
  static String? _rtPrimary;
  static String? _rtSecondary;
  static String? _rtLogoUrl;

  /// Aplica a marca do restaurante carregada em runtime (web por subdomínio).
  static void applyRuntime({
    required String orgSlug,
    required String appName,
    required String primaryColorHex,
    required String secondaryColorHex,
    String? logoUrl,
  }) {
    _rtOrgSlug = orgSlug.trim().toLowerCase();
    _rtAppName = appName.trim();
    _rtPrimary = primaryColorHex.replaceAll('#', '').trim();
    _rtSecondary = secondaryColorHex.replaceAll('#', '').trim();
    final logo = logoUrl?.trim() ?? '';
    _rtLogoUrl = logo.isEmpty ? null : logo;
  }

  /// Só para testes.
  static void resetRuntime() {
    _rtOrgSlug = _rtAppName = _rtPrimary = _rtSecondary = _rtLogoUrl = null;
  }

  static String get orgSlug => _rtOrgSlug ?? _envOrgSlug;
  static String get appName => _rtAppName ?? _envAppName;
  static String get primaryColorHex => _rtPrimary ?? _envPrimary;
  static String get secondaryColorHex => _rtSecondary ?? _envSecondary;
  static String get logoUrl => _rtLogoUrl ?? _envLogoUrl;

  static const String serverUrl = String.fromEnvironment(
    'SERVER_URL',
    defaultValue: 'https://api.fgaos.com.br',
  );

  static Color get primaryColor {
    try {
      return Color(int.parse('0xFF$primaryColorHex'));
    } catch (_) {
      return const Color(0xFFFF4500);
    }
  }

  static Color get secondaryColor {
    try {
      return Color(int.parse('0xFF$secondaryColorHex'));
    } catch (_) {
      return const Color(0xFFFFB300);
    }
  }

  static bool get isCustomClient => orgSlug != 'grillflow';
}
