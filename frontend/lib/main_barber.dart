import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/config/app_config.dart';
import 'core/utils/http_overrides.dart';
import 'core/services/app_error_reporter.dart';
import 'app.dart';

void main() {
  HttpOverrides.global = MyHttpOverrides();
  runWithErrorReporting(
    config: AppErrorReporterConfig(
      sourceApp: 'barber',
      appName: 'Agenda OS',
      resolveBaseUrl: () => defaultErrorReporterBaseUrl(),
    ),
    body: () async {
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      await AppConfig.initEnv(Flavor.barber);

      const barberConfig = AppConfig(
        flavor: Flavor.barber,
        appName: 'Agenda OS',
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
    },
  );
}
