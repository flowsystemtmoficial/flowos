import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/router/route_bundle_triforce.dart';
import 'core/config/app_config.dart';
import 'core/services/app_error_reporter.dart';
import 'app.dart';
import 'features/imobgrowth/data/imob_offline.dart';
import 'features/imobgrowth/data/imob_runtime_config.dart';
import 'features/imobgrowth/data/imob_theme_mode.dart';
import 'features/imobgrowth/data/imobgrowth_repository.dart' show ImobAccentCache;

/// ImobGrowth — infraestrutura de IA white-label para corretores.
/// O corretor cadastra os imóveis aqui; o catálogo público é servido pela `pagina/` (`/imoveis/<slug>`).
void main() {
  runWithErrorReporting(
    config: AppErrorReporterConfig(
      sourceApp: 'imobgrowth',
      appName: 'ImobGrowth',
      resolveBaseUrl: () => defaultErrorReporterBaseUrl(),
    ),
    body: () async {
      await AppConfig.initEnv(Flavor.imobgrowth);
      // Depois do initEnv (que liga a tela cheia): no CRM o relógio e as notificações ficam à vista.
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      // White-label: marca do cliente via --dart-define (dashboard) ou API pública.
      await ImobAccentCache.load();
      await ImobThemePrefs.load();
      await ImobOffline.init();
      final runtime = await ImobRuntimeBootstrap.load();

      final config = AppConfig(
        flavor: Flavor.imobgrowth,
        appName: runtime?.appName ?? 'ImobGrowth',
        initialRoute: '/imobgrowth/inicio',
        primaryColor: runtime?.primaryColor ?? ImobAccentCache.color ?? const Color(0xFF0EA5E9),
        isWhiteLabel: runtime != null,
        orgSlug: runtime?.orgSlug,
      );

      registerTriforceRoutes();

      runApp(
        ProviderScope(
          overrides: [
            appConfigProvider.overrideWith((ref) => config),
            if (runtime != null) imobRuntimeConfigProvider.overrideWithValue(runtime),
          ],
          child: const FlowOSApp(),
        ),
      );
    },
  );
}
