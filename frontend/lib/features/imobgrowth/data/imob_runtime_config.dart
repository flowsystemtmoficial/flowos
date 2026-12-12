import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import 'imobgrowth_repository.dart' show imobParseColor;

/// Marca white-label de um cliente ImobGrowth (nome, logo, vídeo de login, cores, tema).
///
/// Origem, por prioridade: `--dart-define` (dashboard / build) → API pública
/// `/api/imobgrowth/whitelabel/config?slug=` quando só o `ORG_SLUG` é conhecido.
class ImobRuntimeConfig {
  const ImobRuntimeConfig({
    required this.orgSlug,
    required this.appName,
    required this.primaryColorHex,
    required this.secondaryColorHex,
    this.logoUrl = '',
    this.loginVideoUrl = '',
    this.themeMode = 'dark',
  });

  final String orgSlug;
  final String appName;
  final String primaryColorHex;
  final String secondaryColorHex;
  final String logoUrl;
  final String loginVideoUrl;
  final String themeMode;

  Color get primaryColor => imobParseColor(primaryColorHex);
  Color get secondaryColor => imobParseColor(secondaryColorHex, fallback: const Color(0xFF0B0C10));
  bool get isLight => themeMode == 'light';

  factory ImobRuntimeConfig.fromJson(Map<String, dynamic> j) => ImobRuntimeConfig(
        orgSlug: '${j['org_slug'] ?? ''}'.trim(),
        appName: '${j['app_name'] ?? 'ImobGrowth'}'.trim(),
        primaryColorHex: '${j['primary_color'] ?? '0EA5E9'}',
        secondaryColorHex: '${j['secondary_color'] ?? '0B0C10'}',
        logoUrl: '${j['logo_url'] ?? ''}'.trim(),
        loginVideoUrl: '${j['login_video_url'] ?? ''}'.trim(),
        themeMode: '${j['theme_mode']}' == 'light' ? 'light' : 'dark',
      );

  /// Aplica a cor secundária (e a de superfície do tema) sobre o tema base do app.
  ThemeData applyTo(ThemeData base) => base.copyWith(
        colorScheme: base.colorScheme.copyWith(
          primary: primaryColor,
          secondary: secondaryColor,
        ),
      );
}

final imobRuntimeConfigProvider = Provider<ImobRuntimeConfig?>((ref) => null);

class ImobRuntimeBootstrap {
  ImobRuntimeBootstrap._();

  static const _slug = String.fromEnvironment('ORG_SLUG');
  static const _appName = String.fromEnvironment('APP_NAME');
  static const _primary = String.fromEnvironment('PRIMARY_COLOR');
  static const _secondary = String.fromEnvironment('SECONDARY_COLOR');
  static const _logo = String.fromEnvironment('LOGO_URL');
  static const _video = String.fromEnvironment('LOGIN_VIDEO_URL');
  static const _theme = String.fromEnvironment('THEME_MODE');
  static const _server = String.fromEnvironment('SERVER_URL');

  /// `null` quando o build não é white-label (sem `ORG_SLUG`).
  static Future<ImobRuntimeConfig?> load() async {
    final slug = _slug.trim().toLowerCase();
    if (slug.isEmpty) return null;

    final fromDefines = ImobRuntimeConfig(
      orgSlug: slug,
      appName: _appName.isNotEmpty ? _appName : 'ImobGrowth',
      primaryColorHex: _primary.isNotEmpty ? _primary : '0EA5E9',
      secondaryColorHex: _secondary.isNotEmpty ? _secondary : '0B0C10',
      logoUrl: _logo,
      loginVideoUrl: _video,
      themeMode: _theme == 'light' ? 'light' : 'dark',
    );
    // Sempre consulta a marca atual no backend (logo/vídeo/cores podem ter mudado
    // depois que o dashboard gerou os defines); se falhar, usa os defines.
    final base = _server.trim().isNotEmpty ? _server.trim().replaceAll(RegExp(r'/$'), '') : 'https://api.fgaos.com.br';
    try {
      final res = await http
          .get(Uri.parse('$base/api/imobgrowth/whitelabel/config?slug=${Uri.encodeQueryComponent(slug)}'))
          .timeout(const Duration(seconds: 8));
      if (res.statusCode == 200) {
        final cfg = ImobRuntimeConfig.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
        if (cfg.orgSlug.isNotEmpty) {
          return ImobRuntimeConfig(
            orgSlug: cfg.orgSlug,
            appName: cfg.appName,
            primaryColorHex: cfg.primaryColorHex,
            secondaryColorHex: cfg.secondaryColorHex,
            logoUrl: cfg.logoUrl.isNotEmpty ? cfg.logoUrl : fromDefines.logoUrl,
            loginVideoUrl: cfg.loginVideoUrl.isNotEmpty ? cfg.loginVideoUrl : fromDefines.loginVideoUrl,
            themeMode: cfg.themeMode,
          );
        }
      }
    } catch (_) {}
    return fromDefines;
  }
}
