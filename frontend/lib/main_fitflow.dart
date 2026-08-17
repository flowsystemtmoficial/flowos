import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:clerk_flutter/clerk_flutter.dart';
import 'package:flutter_web_plugins/url_strategy.dart';

import 'fitflow/core/auth/clerk_web_cache.dart';
import 'fitflow/core/services/cache_service.dart';
import 'core/config/app_config.dart';
import 'core/utils/http_overrides.dart';
import 'app.dart';

/// =========================================
/// 🏋️‍♂️ FLOW OS - TARGET: FITFLOW 🏋️‍♂️
/// =========================================
///
/// Como executar no terminal:
/// flutter run -t lib/main_fitflow.dart --flavor fitflow
/// =========================================

void main() async {
  HttpOverrides.global = MyHttpOverrides();
  WidgetsFlutterBinding.ensureInitialized();

  // Configura o App para abrir em tela cheia (Fullscreen / Immersive Mode) em dispositivos móveis
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

  if (kIsWeb) {
    usePathUrlStrategy();
  }

  await CacheService.init();

  // Firebase é usado apenas para push notifications em plataformas nativas.
  if (!kIsWeb) {
    try {
      await Firebase.initializeApp();
    } catch (e) {
      debugPrint('Firebase initialization error: $e');
    }
  }

  const clerkPubKey = String.fromEnvironment('CLERK_PUBLISHABLE_KEY');

  final fitflowConfig = const AppConfig(
    flavor: Flavor.fitflow,
    appName: 'FitFlow',
    initialRoute: '/',
    primaryColor: Color(0xFF00F0FF),
  );

  runApp(
    ClerkAuth(
      config: ClerkAuthConfig(
        publishableKey: clerkPubKey.isNotEmpty ? clerkPubKey : 'pk_test_aHVtYW5lLXdvbGYtOTIuY2xlcmsuYWNjb3VudHMuZGV2JA',
        persistor: kIsWeb ? WebClerkPersistor() : null,
        fileCache: kIsWeb ? WebClerkFileCache() : null,
      ),
      child: ProviderScope(
        overrides: [
          appConfigProvider.overrideWith((ref) => fitflowConfig),
        ],
        child: const FlowOSApp(),
      ),
    ),
  );
}
