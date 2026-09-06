import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../../core/utils/url_helper.dart';
import '../../../core/utils/web_utils.dart';
import 'client_config.dart';
import 'ct_hostname_resolver.dart';

/// Configuração de CT carregada em runtime (subdomínio web).
class RuntimeCtConfig {
  const RuntimeCtConfig({
    required this.orgSlug,
    required this.appName,
    required this.primaryColorHex,
    required this.secondaryColorHex,
    required this.logoUrl,
    this.loginVideoUrl,
  });

  final String orgSlug;
  final String appName;
  final String primaryColorHex;
  final String secondaryColorHex;
  final String logoUrl;
  final String? loginVideoUrl;

  Color get primaryColor {
    try {
      return Color(int.parse('0xFF${_normalizeHex(primaryColorHex)}'));
    } catch (_) {
      return ClientConfig.primaryColor;
    }
  }

  Color get secondaryColor {
    try {
      return Color(int.parse('0xFF${_normalizeHex(secondaryColorHex)}'));
    } catch (_) {
      return ClientConfig.secondaryColor;
    }
  }

  bool get isCustomDomain => orgSlug.contains('.');

  static String _normalizeHex(String hex) {
    return hex.replaceAll('#', '').trim();
  }

  factory RuntimeCtConfig.fromJson(Map<String, dynamic> json) {
    return RuntimeCtConfig(
      orgSlug: (json['org_slug'] as String? ?? '').trim(),
      appName: (json['app_name'] as String? ?? 'FitFlow').trim(),
      primaryColorHex: (json['primary_color'] as String? ?? 'FF6D00')
          .replaceAll('#', '')
          .trim(),
      secondaryColorHex: (json['secondary_color'] as String? ?? 'FF8C00')
          .replaceAll('#', '')
          .trim(),
      logoUrl: normalizeUrl(json['logo_url'] as String? ?? ''),
      loginVideoUrl: () {
        final raw = (json['login_video_url'] as String?)?.trim();
        if (raw == null || raw.isEmpty) return null;
        final normalized = normalizeUrl(raw);
        return normalized.isEmpty ? null : normalized;
      }(),
    );
  }
}

final runtimeCtConfigProvider = Provider<RuntimeCtConfig?>((ref) => null);

/// Carrega branding do CT via API (hostname → slug → whitelabel config).
class RuntimeCtBootstrap {
  RuntimeCtBootstrap._();

  static Future<RuntimeCtConfig?> loadFromHostname(String host) async {
    final slug = CtHostnameResolver.resolveSlug(host);
    if (slug == null) return null;
    return loadBySlug(slug);
  }

  static Future<RuntimeCtConfig?> loadBySlug(String slug) async {
    final cleanSlug = slug.trim().toLowerCase();
    if (cleanSlug.isEmpty) return null;

    final encoded = Uri.encodeQueryComponent(cleanSlug);
    final serverBase = ClientConfig.serverUrl.trim().replaceAll(RegExp(r'/$'), '');
    final endpoints = <String>[
      if (kIsWeb)
        '/api/fitflow/whitelabel/config?slug=$encoded',
      if (serverBase.isNotEmpty)
        '$serverBase/api/fitflow/whitelabel/config?slug=$encoded',
      'https://api.fgaos.com.br/api/fitflow/whitelabel/config?slug=$encoded',
    ];

    // Evita tentar o mesmo host duas vezes
    final seen = <String>{};
    for (final endpoint in endpoints) {
      final key = endpoint.replaceFirst(RegExp(r'^http://'), 'https://');
      if (!seen.add(key)) continue;
      try {
        final uri = Uri.parse(
          endpoint.startsWith('http')
              ? normalizeUrl(endpoint)
              : endpoint,
        );
        final response = await http.get(uri).timeout(const Duration(seconds: 8));

        if (response.statusCode != 200) continue;

        final json = jsonDecode(response.body) as Map<String, dynamic>;
        final config = RuntimeCtConfig.fromJson(json);
        if (config.orgSlug.isEmpty) continue;
        return config;
      } catch (_) {
        continue;
      }
    }
    return null;
  }

  static void applyWebBranding(RuntimeCtConfig config) {
    ClientConfig.applyRuntime(
      orgSlug: config.orgSlug,
      appName: config.appName,
      logoUrl: config.logoUrl,
      primaryColorHex: config.primaryColorHex,
      secondaryColorHex: config.secondaryColorHex,
    );
    if (config.logoUrl.isNotEmpty) {
      setDynamicFavicon(normalizeUrl(config.logoUrl));
    }
    setWebAppMeta(
      title: config.appName,
      themeColorHex: config.primaryColorHex,
    );
  }
}
