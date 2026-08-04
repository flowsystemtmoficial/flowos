import 'firebase_options.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/config/app_config.dart';
import 'app.dart';

/// =========================================
/// 🛡️ FLOW OS - TARGET: GUARDIAN TRACKER 🛡️
/// =========================================
///
/// Como executar no terminal:
/// flutter run -t lib/main_tracker.dart
///
/// Como compilar (Android/iOS):
/// flutter build apk -t lib/main_tracker.dart
/// =========================================

void main() async {
  // Necessário para chamadas assíncronas (como o dotenv.load) antes do runApp
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  
  // 1. Carrega as chaves secretas exclusivas do GuardianTracker (.env.tracker)
  await AppConfig.initEnv(Flavor.tracker);

  // 2. Configura a estrutura do App (cores, rotas)
  final trackerConfig = const AppConfig(
    flavor: Flavor.tracker,
    appName: 'GuardianTracker',
    initialRoute: '/map', 
    primaryColor: Color(0xFF00E5FF),
  );

  runApp(
    ProviderScope(
      overrides: [
        appConfigProvider.overrideWithValue(trackerConfig),
      ],
      child: const FlowOSApp(),
    ),
  );
}
