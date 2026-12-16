import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/router/route_bundle_triforce.dart';
import 'core/config/app_config.dart';
import 'core/utils/http_overrides.dart';
import 'core/services/app_error_reporter.dart';
import 'app.dart';

void main() {
  HttpOverrides.global = MyHttpOverrides();
  runWithErrorReporting(
    config: AppErrorReporterConfig(
      sourceApp: 'corretorlink',
      appName: 'CorretorLink',
      resolveBaseUrl: () => defaultErrorReporterBaseUrl(),
    ),
    body: () async {
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      await AppConfig.initEnv(Flavor.alinhamento);
      final config = AppConfig(
        flavor: Flavor.alinhamento,
        appName: 'CorretorLink',
        initialRoute: '/alinhamento/operacao/plataformas/corretorlink/operacao',
        primaryColor: const Color(0xFF10B981),
      );

      registerTriforceRoutes();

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
