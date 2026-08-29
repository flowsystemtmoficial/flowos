import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/cache_service.dart';
import 'client_config.dart';

class WhiteLabelSessionGuard {
  WhiteLabelSessionGuard._();

  static const _orgSlugKey = 'wl_compiled_org_slug';

  static Future<void> ensureCleanSessionForClient() async {
    if (!ClientConfig.isCustomClient) return;

    final prefs = await SharedPreferences.getInstance();
    final storedSlug = prefs.getString(_orgSlugKey);

    if (storedSlug != null && storedSlug != ClientConfig.orgSlug) {
      debugPrint(
        'WhiteLabelSessionGuard: org mudou ($storedSlug -> ${ClientConfig.orgSlug}), limpando sessão.',
      );
      await _clearAuthPrefs(prefs);
      await CacheService.clear();
      await prefs.remove('fitflow_splash_video_shown');
    }

    await prefs.setString(_orgSlugKey, ClientConfig.orgSlug);
  }

  static Future<void> _clearAuthPrefs(SharedPreferences prefs) async {
    await prefs.remove('auth_jwt_token');
    await prefs.remove('auth_refresh_token');
    await prefs.remove('auth_user_email');
    await prefs.remove('auth_user_role');
    await prefs.remove('auth_user_app');
    await prefs.remove('auth_needs_pw_change');
    await prefs.remove('fightflow_cached_user');
    await prefs.remove('fightflow_onboarding_completed');
  }
}
