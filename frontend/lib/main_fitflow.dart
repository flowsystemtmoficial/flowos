import 'dart:async';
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
import 'core/config/app_config.dart';
import 'core/utils/http_overrides.dart';
import 'app.dart';

/// =========================================
/// 🏋️‍♂️ FLOW OS - TARGET: FITFLOW 🏋️‍♂️
/// =========================================
///
/// Como executar no terminal:
///   flutter run -t lib/main_fitflow.dart --flavor fitflow
///
/// White label (cliente customizado):
///   flutter build appbundle \
///     --flavor fitflow \
///     -t lib/main_fitflow.dart \
///     --dart-define=ORG_SLUG=titanfit \
///     --dart-define=APP_NAME="Titan Fit" \
///     --dart-define=PRIMARY_COLOR=8B5CF6 \
///     --dart-define=SECONDARY_COLOR=7C3AED \
///     --dart-define=SERVER_URL=https://api.fitflow.com.br
/// =========================================

void main() {
  HttpOverrides.global = MyHttpOverrides();

  runZonedGuarded(() async {
    WidgetsFlutterBinding.ensureInitialized();

    FlutterError.onError = (details) {
      FlutterError.presentError(details);
      FitflowErrorReporter.instance.captureFlutter(details);
    };
    PlatformDispatcher.instance.onError = (error, stack) {
      FitflowErrorReporter.instance.capture(error, stack, type: 'zone');
      return true;
    };

    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

    if (kIsWeb) {
      usePathUrlStrategy();
    }

    await CacheService.init();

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
    );

    runApp(
      ProviderScope(
        overrides: [
          appConfigProvider.overrideWith((ref) => fitflowConfig),
        ],
        child: const FlowOSApp(),
      ),
    );
  }, (error, stack) {
    FitflowErrorReporter.instance.capture(error, stack, type: 'zone');
  });
}
