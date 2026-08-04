import 'firebase_options.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:intl/date_symbol_data_local.dart';

import 'core/config/app_config.dart';
import 'app.dart';

/// =========================================
/// 🔥 FLOW OS - TARGET: GRILL FLOW 🔥
/// =========================================
///
/// Como executar no terminal:
///   flutter run -t lib/main_grillflow.dart
///
/// Como compilar (Linux/Web/Windows):
///   flutter build linux -t lib/main_grillflow.dart
///   flutter build web   -t lib/main_grillflow.dart
/// =========================================

void main() async {
  // Necessário para chamadas assíncronas antes do runApp
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  await initializeDateFormatting('pt_BR', null);

  // Tela cheia — ideal para terminais PDV touch
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

  // 1. Carrega as chaves exclusivas do GrillFlow (.env.grillflow)
  //    → CONVEX_URL, CLERK_PUBLISHABLE_KEY
  await AppConfig.initEnv(Flavor.grillflow);

  // 2. Define identidade visual e rota inicial do flavor
  const grillConfig = AppConfig(
    flavor: Flavor.grillflow,
    appName: 'GrillFlow',
    initialRoute: '/grillflow/inicio',
    primaryColor: Color(0xFFFF4500), // Vermelho Brasa
  );

  runApp(
    ProviderScope(
      overrides: [
        appConfigProvider.overrideWithValue(grillConfig),
      ],
      child: const FlowOSApp(),
    ),
  );
}
