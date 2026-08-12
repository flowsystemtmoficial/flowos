import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/config/app_config.dart';
import 'core/utils/http_overrides.dart';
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
  HttpOverrides.global = MyHttpOverrides();
  
  // Necessário para chamadas assíncronas (como o dotenv.load) antes do runApp
  WidgetsFlutterBinding.ensureInitialized();
  // Ocultar a barra de status e barra de navegação no celular (Tela Cheia)
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  
  // 1. Carrega as chaves secretas exclusivas do BarberFlow (.env.barber)
  await AppConfig.initEnv(Flavor.barber);

  // 2. Configura a estrutura do App (cores, rotas)
  final barberConfig = const AppConfig(
    flavor: Flavor.barber,
    appName: 'BarberFlow',
    initialRoute: '/command-center', 
    primaryColor: Color(0xFF00F0FF), 
  );

  runApp(
    ProviderScope(
      overrides: [
        appConfigProvider.overrideWith((ref) => barberConfig),
      ],
      child: const FlowOSApp(),
    ),
  );
}
