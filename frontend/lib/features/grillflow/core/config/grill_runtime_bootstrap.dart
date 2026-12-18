import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../../../core/utils/url_helper.dart';
import '../../../../core/utils/web_utils.dart';
import 'client_config.dart';
import 'grill_hostname_resolver.dart';

/// Carrega a marca do restaurante no web (host `<slug>.fgaos.com.br`).
class GrillRuntimeBootstrap {
  GrillRuntimeBootstrap._();

  /// Slug aplicado (ou `null` se o host não é de restaurante / não existe).
  static String? appliedSlug;

  static Future<String?> loadFromHost(String host, {String? orgParam}) async {
    final slug = GrillHostnameResolver.resolveSlug(host, orgParam: orgParam);
    if (slug == null) return null;
    final json = await _fetch(slug);
    if (json == null) return null;
    return applyJson(slug, json);
  }

  /// Aplica o JSON de `/api/grillflow/whitelabel/config` no [ClientConfig].
  static String? applyJson(String slug, Map<String, dynamic> json) {
    final org = (json['org_slug'] as String? ?? slug).trim().toLowerCase();
    if (org.isEmpty) return null;
    final name = (json['app_name'] as String? ?? '').trim();
    final primary = (json['primary_color'] as String? ?? 'FF4500').replaceAll('#', '').trim();
    final secondary = (json['secondary_color'] as String? ?? 'FFB300').replaceAll('#', '').trim();
    final logo = normalizeUrl(json['logo_url'] as String? ?? '');
    ClientConfig.applyRuntime(
      orgSlug: org,
      appName: name.isEmpty ? 'GrillFlow' : name,
      primaryColorHex: primary,
      secondaryColorHex: secondary,
      logoUrl: logo,
    );
    appliedSlug = org;
    return org;
  }

  /// Título, favicon e cor da aba com a marca do restaurante.
  static void applyWebBranding() {
    if (!kIsWeb) return;
    if (ClientConfig.logoUrl.isNotEmpty) setDynamicFavicon(ClientConfig.logoUrl);
    setWebAppMeta(title: ClientConfig.appName, themeColorHex: ClientConfig.primaryColorHex);
  }

  static Future<Map<String, dynamic>?> _fetch(String slug) async {
    final q = Uri.encodeQueryComponent(slug);
    final endpoints = <String>[
      if (kIsWeb) '/api/grillflow/whitelabel/config?slug=$q',
      'https://api.fgaos.com.br/api/grillflow/whitelabel/config?slug=$q',
    ];
    for (final e in endpoints) {
      try {
        final res = await http.get(Uri.parse(e)).timeout(const Duration(seconds: 8));
        if (res.statusCode == 404) return null; // restaurante não existe
        if (res.statusCode != 200) continue;
        final body = jsonDecode(res.body);
        if (body is Map<String, dynamic>) return body;
      } catch (_) {
        continue;
      }
    }
    return null;
  }
}
