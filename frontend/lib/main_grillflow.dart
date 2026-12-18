import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'core/router/route_bundle_core.dart';
import 'core/config/app_config.dart';
import 'core/desktop/velopack_update_host.dart';
import 'core/utils/http_overrides.dart';
import 'core/services/app_error_reporter.dart';
import 'package:flow_os/features/grillflow/core/config/client_config.dart';
import 'package:flow_os/features/grillflow/core/config/white_label_session_guard.dart';
import 'package:flow_os/features/grillflow/core/config/grill_runtime_bootstrap.dart';
import 'features/grillflow/core/offline/grill_local_database.dart';
import 'app.dart';

Future<void> main(List<String> args) async {
  applyInsecureHttpOverrides();
  await bootstrapVelopackForGrillflow(args);
  // Web em <slug>.fgaos.com.br: carrega a marca do restaurante antes de montar o app.
  if (kIsWeb) {
    await GrillRuntimeBootstrap.loadFromHost(
      Uri.base.host,
      orgParam: Uri.base.queryParameters['org'],
    );
    GrillRuntimeBootstrap.applyWebBranding();
  }
  runWithErrorReporting(
    config: AppErrorReporterConfig(
      sourceApp: 'grillflow',
      appName: ClientConfig.appName,
      orgSlug: ClientConfig.isCustomClient ? ClientConfig.orgSlug : null,
      resolveBaseUrl: () => defaultErrorReporterBaseUrl(),
    ),
    body: () async {
      await initializeDateFormatting('pt_BR', null);
      // edgeToEdge + contraste desligado evita a faixa branca na barra de
      // navegação ao abrir teclado / bottom sheet (comum no fluxo do garçom).
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.black,
        systemNavigationBarDividerColor: Colors.black,
        statusBarIconBrightness: Brightness.light,
        systemNavigationBarIconBrightness: Brightness.light,
        systemStatusBarContrastEnforced: false,
        systemNavigationBarContrastEnforced: false,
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

      registerAllCoreRoutes();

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
