import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'core/config/app_config.dart';
import 'core/utils/http_overrides.dart';
import 'core/services/app_error_reporter.dart';
import 'grillflow/core/config/client_config.dart';
import 'grillflow/core/config/white_label_session_guard.dart';
import 'features/grillflow/core/offline/grill_local_database.dart';
import 'app.dart';

void main() {
  HttpOverrides.global = MyHttpOverrides();
  runWithErrorReporting(
    config: AppErrorReporterConfig(
      sourceApp: 'grillflow',
      appName: ClientConfig.appName,
      orgSlug: ClientConfig.isCustomClient ? ClientConfig.orgSlug : null,
      resolveBaseUrl: () => defaultErrorReporterBaseUrl(),
    ),
    body: () async {
      await initializeDateFormatting('pt_BR', null);
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
        statusBarColor: Colors.black,
        systemNavigationBarColor: Colors.black,
        statusBarIconBrightness: Brightness.light,
        systemNavigationBarIconBrightness: Brightness.light,
      ));
      await WhiteLabelSessionGuard.ensureCleanSessionForClient();
      await AppConfig.initEnv(Flavor.grillflow);
      await GrillLocalDatabase.open();

      final grillConfig = AppConfig(
        flavor: Flavor.grillflow,
        appName: ClientConfig.appName,
        initialRoute: '/grillflow/command-center',
        primaryColor: ClientConfig.primaryColor,
        isWhiteLabel: ClientConfig.isCustomClient,
        orgSlug: ClientConfig.isCustomClient ? ClientConfig.orgSlug : null,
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
