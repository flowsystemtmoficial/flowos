import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/config/app_config.dart';
import 'core/router/router.dart';
import 'core/theme/flow_theme.dart';

/// Raiz da aplicação independente de Flavor.
/// Aqui consumimos o [AppConfig] para customizar toda a árvore (Nome, Cor, Rota).
class FlowOSApp extends ConsumerWidget {
  const FlowOSApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Escuta a configuração do flavor atual
    final config = ref.watch(appConfigProvider);
    
    // Escuta o roteador que também reagirá à configuração atual
    final router = ref.watch(routerProvider);

    return MaterialApp.router(
      title: config.appName, // Nome dinâmico (BarberFlow ou GuardianTracker)
      debugShowCheckedModeBanner: false,
      
      // Constrói o Dark Premium Theme injetando a cor destaque do SaaS atual
      theme: FlowTheme.buildDarkTheme(primaryColor: config.primaryColor),
      
      routerConfig: router,
      builder: (context, child) {
        return Scaffold(
          backgroundColor: FlowTheme.background, // Fundo base
          body: Stack(
            children: [
              Positioned.fill(
                child: Image.asset(
                  config.flavor == Flavor.grillflow 
                      ? 'assets/capas/grillflow/background-grillfolow.png'
                      : 'assets/capas/barberflow/background.png',
                  fit: BoxFit.cover,
                ),
              ),
              Positioned.fill(
                child: ColoredBox(
                  color: const Color(0xFF000000).withOpacity(0.85), // overlay escuro 85% para manter legibilidade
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
