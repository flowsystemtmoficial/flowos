// ============================================================
// client_config.dart — Configuração White Label por Cliente
//
// Todas as variáveis são injetadas no momento do build via
// --dart-define, permitindo gerar APKs distintos por cliente
// sem alterar nenhuma linha de código.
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
  ClientConfig._(); // Classe utilitária — não instanciar

  // ── Identificação da organização ─────────────────────────
  /// Slug único que identifica a academia no servidor.
  /// O backend usa esse valor para isolar dados por organização.
  static const String orgSlug = String.fromEnvironment(
    'ORG_SLUG',
    defaultValue: 'fitflow',
  );

  // ── Identidade visual ────────────────────────────────────
  /// Nome do aplicativo exibido ao usuário e na Play Store.
  static const String appName = String.fromEnvironment(
    'APP_NAME',
    defaultValue: 'FitFlow',
  );

  /// Cor primária em hexadecimal sem o '#' (ex: 'FF6D00').
  static const String primaryColorHex = String.fromEnvironment(
    'PRIMARY_COLOR',
    defaultValue: 'FF6D00',
  );

  /// Cor secundária em hexadecimal sem o '#' (ex: 'FF8C00').
  static const String secondaryColorHex = String.fromEnvironment(
    'SECONDARY_COLOR',
    defaultValue: 'FF8C00',
  );

  /// URL da logo da academia na rede.
  static const String logoUrl = String.fromEnvironment(
    'LOGO_URL',
    defaultValue: '',
  );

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
  /// Converte `primaryColorHex` para um [Color] do Flutter.
  static Color get primaryColor {
    try {
      return Color(int.parse('0xFF$primaryColorHex'));
    } catch (_) {
      return const Color(0xFFFF6D00); // fallback laranja padrão
    }
  }

  /// Converte `secondaryColorHex` para um [Color] do Flutter.
  static Color get secondaryColor {
    try {
      return Color(int.parse('0xFF$secondaryColorHex'));
    } catch (_) {
      return const Color(0xFFFF8C00); // fallback âmbar padrão
    }
  }

  /// Retorna true se o app está rodando com uma configuração
  /// de cliente customizada (não é o FitFlow padrão).
  static bool get isCustomClient => orgSlug != 'fitflow';

  @override
  String toString() =>
      'ClientConfig(org: $orgSlug, app: $appName, server: $serverUrl)';
}
