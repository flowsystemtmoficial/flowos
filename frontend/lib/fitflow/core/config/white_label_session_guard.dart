import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/cache_service.dart';
import 'client_config.dart';
import 'ct_hostname_resolver.dart';

class WhiteLabelSessionGuard {
  WhiteLabelSessionGuard._();

  static const _orgSlugKey = 'wl_compiled_org_slug';

  static Future<void> ensureCleanSessionForClient() async {
    if (ClientConfig.isCustomClient) {
      await ensureCleanSessionForSlug(ClientConfig.orgSlug);
      return;
    }

    if (kIsWeb) {
      final slug = CtHostnameResolver.resolveSlug(Uri.base.host);
      if (slug != null) {
        await ensureCleanSessionForSlug(slug);
      }
    }
  }

  static Future<void> ensureCleanSessionForSlug(String slug) async {
    final prefs = await SharedPreferences.getInstance();
    final storedSlug = prefs.getString(_orgSlugKey);

    if (storedSlug != null && storedSlug != slug) {
      debugPrint(
        'WhiteLabelSessionGuard: org mudou ($storedSlug -> $slug), limpando sessão.',
      );
      await _clearAuthPrefs(prefs);
      await CacheService.clear();
      await prefs.remove('fitflow_splash_video_shown');
    }

    await prefs.setString(_orgSlugKey, slug);
  }

  static Future<void> _clearAuthPrefs(SharedPreferences prefs) async {
    await prefs.remove('auth_jwt_token');
    await prefs.remove('auth_refresh_token');
    await prefs.remove('auth_user_email');
    await prefs.remove('auth_user_role');
    await prefs.remove('auth_user_app');
    await prefs.remove('auth_needs_pw_change');
    await prefs.remove('fightflow_cached_user');
    await prefs.remove('fitflow_onboarding_completed');
  }
}
