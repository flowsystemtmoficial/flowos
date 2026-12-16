import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fitflow/core/auth/fitflow_session_bootstrap.dart';
import 'fitflow/core/analytics/fitflow_client_tracker.dart';
import 'fitflow/core/services/cache_service.dart';
import 'fitflow/core/services/error_reporter.dart';
import 'fitflow/core/config/client_config.dart';
import 'fitflow/core/config/white_label_session_guard.dart';
import 'fitflow/core/config/runtime_ct_config.dart';
import 'core/router/route_registry.dart';
import 'fitflow/core/router/app_router.dart' as fitflow_router;
import 'core/config/app_config.dart';
import 'core/utils/http_overrides.dart';
import 'app.dart';

void main() {
  HttpOverrides.global = MyHttpOverrides();
  runWithErrorReporting(
    config: fitflowErrorReporterConfig(),
    body: () async {
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

      if (kIsWeb) usePathUrlStrategy();

      RuntimeCtConfig? runtimeCt;
      if (kIsWeb) {
        runtimeCt = await RuntimeCtBootstrap.loadFromHostname(Uri.base.host);
        if (runtimeCt != null) {
          RuntimeCtBootstrap.applyWebBranding(runtimeCt);
          await WhiteLabelSessionGuard.ensureCleanSessionForSlug(runtimeCt.orgSlug);
        } else {
          await WhiteLabelSessionGuard.ensureCleanSessionForClient();
        }
      } else {
        await WhiteLabelSessionGuard.ensureCleanSessionForClient();
        // APK white-label: vídeo/logo vêm da VPS (não do asset embutido).
        if (ClientConfig.isCustomClient) {
          runtimeCt = await RuntimeCtBootstrap.loadBySlug(ClientConfig.orgSlug);
          if (runtimeCt != null) {
            RuntimeCtBootstrap.applyWebBranding(runtimeCt);
          }
        }
      }

      await CacheService.init();

      if (kIsWeb) {
        try {
          await Firebase.initializeApp(
            options: DefaultFirebaseOptions.currentPlatform,
          );
        } catch (e) {
          debugPrint('Firebase web initialization error: $e');
        }
      } else {
        try {
          await Firebase.initializeApp();
        } catch (e) {
          debugPrint('Firebase initialization error: $e');
        }
      }

      await AppConfig.initEnv(Flavor.fitflow);
      if (ClientConfig.isCustomClient || runtimeCt != null) {
        unawaited(
          FitflowClientTracker.instance.sendHeartbeat(
            organizationSlug: runtimeCt?.orgSlug ?? ClientConfig.orgSlug,
          ),
        );
      }

      Map<String, dynamic>? cachedUserBootstrap;
      try {
        final prefs = await SharedPreferences.getInstance();
        final cachedUserJson = prefs.getString('fightflow_cached_user');
        if (cachedUserJson != null && cachedUserJson.isNotEmpty) {
          cachedUserBootstrap =
              jsonDecode(cachedUserJson) as Map<String, dynamic>;
        }
      } catch (e) {
        debugPrint('FitFlow bootstrap cache read error: $e');
      }

      final isWhiteLabel = ClientConfig.isCustomClient || runtimeCt != null;
      final fitflowConfig = AppConfig(
        flavor: Flavor.fitflow,
        appName: runtimeCt?.appName ?? ClientConfig.appName,
        initialRoute: '/',
        primaryColor: runtimeCt?.primaryColor ?? ClientConfig.primaryColor,
        isWhiteLabel: isWhiteLabel,
      );

      RouteRegistry.fitflowRouterProvider = fitflow_router.routerProvider;

      runApp(
        ProviderScope(
          overrides: [
            appConfigProvider.overrideWith((ref) => fitflowConfig),
            if (runtimeCt != null)
              runtimeCtConfigProvider.overrideWithValue(runtimeCt),
            if (cachedUserBootstrap != null)
              fitflowCachedUserBootstrapProvider
                  .overrideWithValue(cachedUserBootstrap),
          ],
          child: const FlowOSApp(),
        ),
      );
    },
  );
}
