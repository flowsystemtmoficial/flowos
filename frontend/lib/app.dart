import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/foundation.dart';

import 'core/config/app_config.dart';
import 'core/config/dynamic_config_service.dart';
import 'core/router/router.dart';
import 'core/theme/flow_theme.dart';

/// Raiz da aplicação independente de Flavor.
class FlowOSApp extends ConsumerStatefulWidget {
  const FlowOSApp({Key? key}) : super(key: key);

  @override
  ConsumerState<FlowOSApp> createState() => _FlowOSAppState();
}

class _FlowOSAppState extends ConsumerState<FlowOSApp> {
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    _initApp();
  }

  Future<void> _initApp() async {
    // Carrega as configurações remotas do Banco Mestre antes de iniciar as rotas
    await ref.read(dynamicConfigServiceProvider).initialize();
    if (mounted) {
      setState(() {
        _initialized = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_initialized) {
      return const MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          backgroundColor: Color(0xFF0B0C10),
          body: Center(
            child: CircularProgressIndicator(color: Color(0xFF007788)),
          ),
        ),
      );
    }

    // Escuta a configuração do flavor atual
    final config = ref.watch(appConfigProvider);
    
    // Escuta o roteador que também reagirá à configuração atual
    final router = ref.watch(routerProvider);

    return MaterialApp.router(
      title: config.appName, // Nome dinâmico (BarberFlow ou GuardianTracker)
      debugShowCheckedModeBanner: false,
      
      themeMode: config.flavor == Flavor.flowos ? ThemeMode.system : ThemeMode.dark,
      theme: FlowTheme.buildLightTheme(primaryColor: config.primaryColor),
      darkTheme: FlowTheme.buildDarkTheme(primaryColor: config.primaryColor),
      
      routerConfig: router,
      builder: (context, child) {
        final isDark = MediaQuery.platformBrightnessOf(context) == Brightness.dark || config.flavor != Flavor.flowos;
        final bgColor = isDark ? FlowTheme.backgroundDark : FlowTheme.backgroundLight;
        return Scaffold(
          backgroundColor: bgColor, // Fundo base
          body: Stack(
            children: [
              if (config.flavor != Flavor.flowos)
                Positioned.fill(
                  child: Image.asset(
                    config.flavor == Flavor.grillflow 
                        ? 'assets/capas/grillflow/background-grillfolow.png'
                        : 'assets/capas/barberflow/background.png',
                    fit: BoxFit.cover,
                  ),
                ),
              if (config.flavor != Flavor.flowos)
                Positioned.fill(
                  child: ColoredBox(
                    color: const Color(0xFF000000).withOpacity(0.4), // overlay escuro 40% para manter legibilidade
                  ),
                ),
              if (child != null) child,
            ],
          ),
        );
      },
    );
  }
}
