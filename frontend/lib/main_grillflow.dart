import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'core/config/app_config.dart';
import 'core/utils/http_overrides.dart';
import 'core/services/app_error_reporter.dart';
import 'app.dart';

void main() {
  HttpOverrides.global = MyHttpOverrides();
  runWithErrorReporting(
    config: AppErrorReporterConfig(
      sourceApp: 'grillflow',
      appName: 'GrillFlow',
      resolveBaseUrl: () => defaultErrorReporterBaseUrl(),
    ),
    body: () async {
      await initializeDateFormatting('pt_BR', null);
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      await AppConfig.initEnv(Flavor.grillflow);

      const grillConfig = AppConfig(
        flavor: Flavor.grillflow,
        appName: 'GrillFlow',
        initialRoute: '/grillflow/inicio',
        primaryColor: Color(0xFFFF4500),
      );

      runApp(
        ProviderScope(
          overrides: [
            appConfigProvider.overrideWith((ref) => grillConfig),
          ],
          child: const FlowOSApp(),
        ),
      );
    },
  );
}
