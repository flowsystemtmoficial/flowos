import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'core/router/route_bundle_triforce.dart';
import 'core/config/app_config.dart';
import 'core/utils/http_overrides.dart';
import 'core/services/app_error_reporter.dart';
import 'app.dart';
import 'features/alinhamento/data/agua_lembretes.dart';
import 'features/alinhamento/data/alinhamento_repository.dart';

void main() {
  HttpOverrides.global = MyHttpOverrides();
  runWithErrorReporting(
    config: AppErrorReporterConfig(
      sourceApp: 'alinhamento',
      appName: 'Triforce',
      resolveBaseUrl: () => defaultErrorReporterBaseUrl(),
    ),
    body: () async {
      await initializeDateFormatting('pt_BR', null);
      await AppConfig.initEnv(Flavor.alinhamento);
      const alinhamentoConfig = AppConfig(
        flavor: Flavor.alinhamento,
        appName: 'Triforce',
        initialRoute: '/alinhamento/comece',
        primaryColor: Color(0xFF8B5CF6),
      );

      final container = ProviderContainer(
        overrides: [appConfigProvider.overrideWith((ref) => alinhamentoConfig)],
      );

      // Lembretes de água: os botões "+300/+500 ml" da notificação registram direto no hábito.
      try {
        await AguaLembretes.instance.init(
          onAddMl: (habitoId, ml) async {
            await container.read(alinhamentoRepositoryProvider).marcarHoje(habitoId, true, addMl: ml);
            container.invalidate(habitosProvider);
            container.invalidate(hojeProvider);
          },
        );
      } catch (e) {
        debugPrint('Lembretes de água indisponíveis: $e');
      }

      registerTriforceRoutes();

      runApp(UncontrolledProviderScope(container: container, child: const FlowOSApp()));
    },
  );
}
