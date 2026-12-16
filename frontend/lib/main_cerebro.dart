import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'core/router/route_bundle_triforce.dart';
import 'core/config/app_config.dart';
import 'core/utils/http_overrides.dart';
import 'core/services/app_error_reporter.dart';
import 'app.dart';

void main() {
  HttpOverrides.global = MyHttpOverrides();
  runWithErrorReporting(
    config: AppErrorReporterConfig(
      sourceApp: 'cerebro',
      appName: 'Segundo Cérebro',
      resolveBaseUrl: () => defaultErrorReporterBaseUrl(),
    ),
    body: () async {
      await initializeDateFormatting('pt_BR', null);
      await AppConfig.initEnv(Flavor.cerebro);
      const cerebroConfig = AppConfig(
        flavor: Flavor.cerebro,
        appName: 'Segundo Cérebro',
        initialRoute: '/cerebro/zona',
        primaryColor: Color(0xFF8B7CF6),
      );

      registerTriforceRoutes();

      runApp(
        ProviderScope(
          overrides: [
            appConfigProvider.overrideWith((ref) => cerebroConfig),
          ],
          child: const FlowOSApp(),
        ),
      );
    },
  );
}
