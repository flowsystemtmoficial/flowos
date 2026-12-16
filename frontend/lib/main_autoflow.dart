import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/router/route_bundle_core.dart';
import 'core/config/app_config.dart';
import 'core/utils/http_overrides.dart';
import 'core/services/app_error_reporter.dart';
import 'features/autoflow/core/client_config.dart';
import 'features/autoflow/core/white_label_session_guard.dart';
import 'app.dart';

void main() {
  HttpOverrides.global = MyHttpOverrides();
  runWithErrorReporting(
    config: AppErrorReporterConfig(
      sourceApp: 'autoflow',
      appName: ClientConfig.appName,
      orgSlug: ClientConfig.isCustomClient ? ClientConfig.orgSlug : null,
      resolveBaseUrl: () => defaultErrorReporterBaseUrl(),
    ),
    body: () async {
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      await WhiteLabelSessionGuard.ensureCleanSessionForClient();
      await AppConfig.initEnv(Flavor.autoflow);
      final autoflowConfig = AppConfig(
        flavor: Flavor.autoflow,
        appName: ClientConfig.appName,
        initialRoute: '/autoflow/veiculos',
        primaryColor: ClientConfig.primaryColor,
        isWhiteLabel: ClientConfig.isCustomClient,
        orgSlug: ClientConfig.orgSlug,
      );

      registerAllCoreRoutes();

      runApp(
        ProviderScope(
          overrides: [
            appConfigProvider.overrideWith((ref) => autoflowConfig),
          ],
          child: const FlowOSApp(),
        ),
      );
    },
  );
}
