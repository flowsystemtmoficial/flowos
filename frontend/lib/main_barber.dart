import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/router/route_bundle_core.dart';
import 'core/config/app_config.dart';
import 'core/utils/http_overrides.dart';
import 'core/services/app_error_reporter.dart';
import 'package:flow_os/features/barberflow/core/config/client_config.dart';
import 'package:flow_os/features/barberflow/core/config/white_label_session_guard.dart';
import 'app.dart';

void main() {
  HttpOverrides.global = MyHttpOverrides();
  runWithErrorReporting(
    config: AppErrorReporterConfig(
      sourceApp: 'barber',
      appName: ClientConfig.appName,
      orgSlug: ClientConfig.isCustomClient ? ClientConfig.orgSlug : null,
      resolveBaseUrl: () => defaultErrorReporterBaseUrl(),
    ),
    body: () async {
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      await WhiteLabelSessionGuard.ensureCleanSessionForClient();
      await AppConfig.initEnv(Flavor.barber);
      final barberConfig = AppConfig(
        flavor: Flavor.barber,
        appName: ClientConfig.appName,
        initialRoute: '/command-center',
        primaryColor: ClientConfig.primaryColor,
        isWhiteLabel: ClientConfig.isCustomClient,
      );

      registerAllCoreRoutes();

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
