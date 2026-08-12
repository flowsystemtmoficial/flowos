import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/config/app_config.dart';
import 'core/utils/http_overrides.dart';
import 'app.dart';

/// =========================================
/// 🛡️ FLOW OS - TARGET: SENTINELA GPS 🛡️
/// =========================================
///
/// Como executar no terminal:
/// flutter run -t lib/main_tracker.dart
///
/// Como compilar (Android/iOS):
/// flutter build apk -t lib/main_tracker.dart
/// =========================================

void main() async {
  HttpOverrides.global = MyHttpOverrides();
  
  // Necessário para chamadas assíncronas (como o dotenv.load) antes do runApp
  WidgetsFlutterBinding.ensureInitialized();
  // 1. Carrega as chaves secretas exclusivas do SentinelaGPS (.env.tracker)
  await AppConfig.initEnv(Flavor.tracker);

  // 2. Configura a estrutura do App (cores, rotas)
  final trackerConfig = const AppConfig(
    flavor: Flavor.tracker,
    appName: 'SentinelaGPS',
    initialRoute: '/guardian-center', 
    primaryColor: Color(0xFF00E5FF),
  );

  runApp(
    ProviderScope(
      overrides: [
        appConfigProvider.overrideWith((ref) => trackerConfig),
      ],
      child: const FlowOSApp(),
    ),
  );
}
