import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_web_plugins/url_strategy.dart';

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

  // 1. Inicializa o gerenciador de variáveis de ambiente
  await AppConfig.initEnv(Flavor.fitflow);

  // 2. Configura a estrutura do App (cores, rotas)
  final fitflowConfig = const AppConfig(
    flavor: Flavor.fitflow,
    appName: 'FitFlow',
    initialRoute: '/',
    primaryColor: Color(0xFF00F0FF),
  );

  runApp(
    ProviderScope(
      overrides: [
        appConfigProvider.overrideWith((ref) => fitflowConfig),
      ],
      child: const FlowOSApp(),
    ),
  );
}
