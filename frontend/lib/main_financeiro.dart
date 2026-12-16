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
      sourceApp: 'financeiro',
      appName: 'Financeiro',
      resolveBaseUrl: () => defaultErrorReporterBaseUrl(),
    ),
    body: () async {
      await initializeDateFormatting('pt_BR', null);
      await AppConfig.initEnv(Flavor.financeiro);
      const financeiroConfig = AppConfig(
        flavor: Flavor.financeiro,
        appName: 'Financeiro',
        initialRoute: '/financeiro/saidas',
        primaryColor: Color(0xFF10B981),
      );

      registerTriforceRoutes();

      runApp(
        ProviderScope(
          overrides: [
            appConfigProvider.overrideWith((ref) => financeiroConfig),
          ],
          child: const FlowOSApp(),
        ),
      );
    },
  );
}
