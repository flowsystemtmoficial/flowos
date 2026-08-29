import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_web_plugins/url_strategy.dart';

import 'fitflow/core/services/cache_service.dart';
import 'fitflow/core/services/error_reporter.dart';
import 'fitflow/core/config/client_config.dart';
import 'fitflow/core/config/white_label_session_guard.dart';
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

      await CacheService.init();
      await WhiteLabelSessionGuard.ensureCleanSessionForClient();

      if (!kIsWeb) {
        try {
          await Firebase.initializeApp();
        } catch (e) {
          debugPrint('Firebase initialization error: $e');
        }
      }

      await AppConfig.initEnv(Flavor.fitflow);

      final fitflowConfig = AppConfig(
        flavor: Flavor.fitflow,
        appName: ClientConfig.appName,
        initialRoute: '/',
        primaryColor: ClientConfig.primaryColor,
        isWhiteLabel: ClientConfig.isCustomClient,
      );

      runApp(
        ProviderScope(
          overrides: [
            appConfigProvider.overrideWith((ref) => fitflowConfig),
          ],
          child: const FlowOSApp(),
        ),
      );
    },
  );
}
