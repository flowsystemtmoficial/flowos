import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/router/route_bundle_core.dart';
import 'core/config/app_config.dart';
import 'core/utils/http_overrides.dart';
import 'core/services/app_error_reporter.dart';
import 'app.dart';

void main() {
  HttpOverrides.global = MyHttpOverrides();
  runWithErrorReporting(
    config: AppErrorReporterConfig(
      sourceApp: 'flowos',
      appName: 'FGA',
      resolveBaseUrl: () => defaultErrorReporterBaseUrl(),
    ),
    body: () async {
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

      const adminConfig = AppConfig(
        flavor: Flavor.flowos,
        appName: 'FGA',
        initialRoute: '/admin/dashboard',
        primaryColor: Color(0xFF007788),
      );

      registerAllCoreRoutes();

      runApp(
        ProviderScope(
          overrides: [
            appConfigProvider.overrideWith((ref) => adminConfig),
          ],
          child: const FlowOSApp(),
        ),
      );
    },
  );
}
