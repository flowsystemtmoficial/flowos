import 'firebase_options.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/config/app_config.dart';
import 'app.dart';

/// =========================================
/// ✂️ FLOW OS - TARGET: BARBER FLOW ✂️
/// =========================================
///
/// Como executar no terminal:
/// flutter run -t lib/main_barber.dart
///
/// Como compilar (Android/iOS):
/// flutter build apk -t lib/main_barber.dart
/// =========================================

void main() async {
  // Necessário para chamadas assíncronas (como o dotenv.load) antes do runApp
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  
  // Ocultar a barra de status e barra de navegação no celular (Tela Cheia)
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  
  // 1. Carrega as chaves secretas exclusivas do BarberFlow (.env.barber)
  await AppConfig.initEnv(Flavor.barber);

  // 2. Configura a estrutura do App (cores, rotas)
  final barberConfig = const AppConfig(
    flavor: Flavor.barber,
    appName: 'BarberFlow',
    initialRoute: '/dashboard', 
    primaryColor: Color(0xFF00F0FF), 
  );

  runApp(
    ProviderScope(
      overrides: [
        appConfigProvider.overrideWithValue(barberConfig),
      ],
      child: const FlowOSApp(),
    ),
  );
}
