// ============================================================
// client_config.dart — Configuração White Label por Cliente
//
// Todas as variáveis são injetadas no momento do build via
// --dart-define, permitindo gerar APKs distintos por cliente
// sem alterar nenhuma linha de código.
//
// Em subdomínios web (*.fightflowtm.com.br), [applyRuntime]
// sobrescreve nome, cores e logo após carregar a API whitelabel.
//
// Uso no build:
//   flutter build appbundle --flavor fitflow \
//     -t lib/main_fitflow.dart \
//     --dart-define=ORG_SLUG=titanfit \
//     --dart-define=APP_NAME="Titan Fit" \
//     --dart-define=PRIMARY_COLOR=8B5CF6 \
//     --dart-define=SECONDARY_COLOR=7C3AED \
//     --dart-define=SERVER_URL=https://api.fitflow.com.br
// ============================================================

import 'package:flutter/material.dart';

class ClientConfig {
  ClientConfig._();

  static String? _runtimeOrgSlug;
  static String? _runtimeAppName;
  static String? _runtimeLogoUrl;
  static String? _runtimePrimaryHex;
  static String? _runtimeSecondaryHex;

  /// Aplica branding do CT carregado em runtime (web por subdomínio).
  static void applyRuntime({
    required String orgSlug,
    required String appName,
    String? logoUrl,
    required String primaryColorHex,
    required String secondaryColorHex,
  }) {
    _runtimeOrgSlug = orgSlug.trim();
    _runtimeAppName = appName.trim();
    if (logoUrl != null && logoUrl.trim().isNotEmpty) {
      _runtimeLogoUrl = logoUrl.trim();
    }
    _runtimePrimaryHex = primaryColorHex.replaceAll('#', '').trim();
    _runtimeSecondaryHex = secondaryColorHex.replaceAll('#', '').trim();
  }

  static const String _defaultOrgSlug = String.fromEnvironment(
    'ORG_SLUG',
    defaultValue: 'fitflow',
  );

  static const String _defaultAppName = String.fromEnvironment(
    'APP_NAME',
    defaultValue: 'FitFlow',
  );

  static const String _defaultPrimaryColorHex = String.fromEnvironment(
    'PRIMARY_COLOR',
    defaultValue: 'FF6D00',
  );

  static const String _defaultSecondaryColorHex = String.fromEnvironment(
    'SECONDARY_COLOR',
    defaultValue: 'FF8C00',
  );

  static const String _defaultLogoUrl = String.fromEnvironment(
    'LOGO_URL',
    defaultValue: '',
  );

  // ── Identificação da organização ─────────────────────────
  /// Slug único que identifica a academia no servidor.
  static String get orgSlug => _runtimeOrgSlug ?? _defaultOrgSlug;

  // ── Identidade visual ────────────────────────────────────
  /// Nome do aplicativo exibido ao usuário e na Play Store.
  static String get appName => _runtimeAppName ?? _defaultAppName;

  /// Cor primária em hexadecimal sem o '#' (ex: 'FF6D00').
  static String get primaryColorHex =>
      _runtimePrimaryHex ?? _defaultPrimaryColorHex;

  /// Cor secundária em hexadecimal sem o '#' (ex: 'FF8C00').
  static String get secondaryColorHex =>
      _runtimeSecondaryHex ?? _defaultSecondaryColorHex;

  /// URL da logo da academia na rede.
  static String get logoUrl => _runtimeLogoUrl ?? _defaultLogoUrl;

  // ── Rede ────────────────────────────────────────────────
  /// URL base do servidor de API. Permite apontar ambientes
  /// diferentes (staging vs produção) por build.
  static const String serverUrl = String.fromEnvironment(
    'SERVER_URL',
    defaultValue: 'https://api.fitflow.com.br',
  );

  /// URL base do site Next.js (`pagina/`) — páginas públicas como /app-download.
  static const String paginaBaseUrl = String.fromEnvironment(
    'PAGINA_BASE_URL',
    defaultValue: 'https://sites-three-beta.vercel.app',
  );

  // ── Helpers de cor ──────────────────────────────────────
  /// Converte [primaryColorHex] para um [Color] do Flutter.
  static Color get primaryColor {
    try {
      return Color(int.parse('0xFF$primaryColorHex'));
    } catch (_) {
      return const Color(0xFFFF6D00);
    }
  }

  /// Converte [secondaryColorHex] para um [Color] do Flutter.
  static Color get secondaryColor {
    try {
      return Color(int.parse('0xFF$secondaryColorHex'));
    } catch (_) {
      return const Color(0xFFFF8C00);
    }
  }

  /// Retorna true se o app está rodando com uma configuração
  /// de cliente customizada (não é o FitFlow padrão).
  static bool get isCustomClient => orgSlug != 'fitflow';

  @override
  String toString() =>
      'ClientConfig(org: $orgSlug, app: $appName, server: $serverUrl)';
}
