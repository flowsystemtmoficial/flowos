import 'firebase_options.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'core/config/app_config.dart';
import 'app.dart';

/// =========================================
/// 🛡️ FLOW OS - TARGET: ADMIN BACKOFFICE 🛡️
/// =========================================
///
/// Como executar no terminal:
/// flutter run -t lib/main_admin.dart
/// =========================================

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  
  // O carregamento de env não é mais necessário
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

  final adminConfig = const AppConfig(
    flavor: Flavor.flowos,
    appName: 'FlowOS Admin',
    initialRoute: '/admin/dashboard',
    primaryColor: Color(0xFF00FF66), 
  );

  runApp(
    ProviderScope(
      overrides: [
        appConfigProvider.overrideWithValue(adminConfig),
      ],
      child: const FlowOSApp(),
    ),
  );
}
