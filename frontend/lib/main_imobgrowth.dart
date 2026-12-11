import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/config/app_config.dart';
import 'core/utils/http_overrides.dart';
import 'core/services/app_error_reporter.dart';
import 'app.dart';

/// ImobGrowth — infraestrutura de IA white-label para corretores.
/// O corretor cadastra os imóveis aqui; o catálogo público é servido pela `pagina/` (`/imoveis/<slug>`).
void main() {
  HttpOverrides.global = MyHttpOverrides();
  runWithErrorReporting(
    config: AppErrorReporterConfig(
      sourceApp: 'imobgrowth',
      appName: 'ImobGrowth',
      resolveBaseUrl: () => defaultErrorReporterBaseUrl(),
    ),
    body: () async {
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      await AppConfig.initEnv(Flavor.imobgrowth);

      const config = AppConfig(
        flavor: Flavor.imobgrowth,
        appName: 'ImobGrowth',
        initialRoute: '/imobgrowth/imoveis',
        primaryColor: Color(0xFF0EA5E9),
      );

      runApp(
        ProviderScope(
          overrides: [
            appConfigProvider.overrideWith((ref) => config),
          ],
          child: const FlowOSApp(),
        ),
      );
    },
  );
}
