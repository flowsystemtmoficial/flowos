import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'core/config/app_config.dart';
import 'core/utils/http_overrides.dart';
import 'app.dart';

/// =========================================
/// 🛡️ FGA GROUP - TARGET: ADMIN 🛡️
/// =========================================
///
/// Como executar no terminal:
/// flutter run -t lib/main_admin.dart
/// =========================================

void main() async {
  HttpOverrides.global = MyHttpOverrides();
  WidgetsFlutterBinding.ensureInitialized();
  // O carregamento de env não é mais necessário
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

  final adminConfig = const AppConfig(
    flavor: Flavor.flowos,
    appName: 'FGA OS',
    initialRoute: '/admin/dashboard',
    primaryColor: Color(0xFF007788), 
  );

  runApp(
    ProviderScope(
      overrides: [
        appConfigProvider.overrideWith((ref) => adminConfig),
      ],
      child: const FlowOSApp(),
    ),
  );
}
