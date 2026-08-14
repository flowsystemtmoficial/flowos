import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_maps_flutter_android/google_maps_flutter_android.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'firebase_options.dart';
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

  // Inicializa o Firebase para Push Notifications do sistema
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    
    // Solicita permissão de notificações push
    final messaging = FirebaseMessaging.instance;
    await messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    // Configura a exibição de notificações com o app aberto em primeiro plano (foreground)
    await FirebaseMessaging.instance.setForegroundNotificationPresentationOptions(
      alert: true,
      badge: true,
      sound: true,
    );
    
    debugPrint('[FCM] Firebase Messaging inicializado e permissões solicitadas.');
  } catch (e) {
    debugPrint('[FCM] Erro ao inicializar Firebase: $e');
  }

  // Configura e inicializa o renderizador de mapas mais moderno no Android para melhor qualidade e performance
  final GoogleMapsFlutterPlatform mapsImplementation = GoogleMapsFlutterPlatform.instance;
  if (mapsImplementation is GoogleMapsFlutterAndroid) {
    mapsImplementation.useAndroidViewSurface = true;
    try {
      await mapsImplementation.initializeWithRenderer(AndroidMapRenderer.latest);
      debugPrint('[MapInit] Google Maps inicializado com o renderizador mais recente.');
    } catch (e) {
      debugPrint('[MapInit] Erro ao inicializar o renderizador de mapa: $e');
    }
  }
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
