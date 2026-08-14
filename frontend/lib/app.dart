import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/config/app_config.dart';
import 'core/config/dynamic_config_service.dart';
import 'core/router/router.dart';
import 'core/theme/flow_theme.dart';
import 'core/widgets/splash_video_screen.dart';
import 'core/notifications/ignition_listener.dart';

/// Raiz da aplicação independente de Flavor.
class FlowOSApp extends ConsumerStatefulWidget {
  const FlowOSApp({super.key});

  @override
  ConsumerState<FlowOSApp> createState() => _FlowOSAppState();
}

class _FlowOSAppState extends ConsumerState<FlowOSApp> {
  bool _initialized = false;
  bool _splashVideoFinished = false;

  @override
  void initState() {
    super.initState();
    _initApp();
  }

  Future<void> _initApp() async {
    try {
      // Timeout de 5 segundos: se a rede demorar, segue com os padrões locais
      await ref
          .read(dynamicConfigServiceProvider)
          .initialize()
          .timeout(const Duration(seconds: 5));
    } catch (_) {
      // Silencia timeout ou erros de rede — o app funciona com valores padrão
    }
    if (mounted) {
      setState(() {
        _initialized = true;
      });
    }
  }

  // Chamado pelo SplashVideoScreen quando o vídeo termina ou o usuário pula
  void _onSplashVideoFinished() {
    if (mounted) {
      setState(() {
        _splashVideoFinished = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(appConfigProvider);

    // === TRACKER (Sentinela GPS) ===
    // Inicializa o escutador de ignição se o flavor for tracker
    if (config.flavor == Flavor.tracker) {
      ref.watch(ignitionListenerProvider);
    }

    // Pula o vídeo de splash na Web. Ele só deve rodar em dispositivos móveis (Android/iOS).
    if (config.flavor == Flavor.tracker && !kIsWeb) {
      // Fase 1: vídeo ainda rodando → mostra SplashVideoScreen
      if (!_splashVideoFinished) {
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          themeMode: ThemeMode.dark,
          darkTheme: FlowTheme.buildDarkTheme(primaryColor: config.primaryColor),
          onUnknownRoute: (_) => MaterialPageRoute(
            builder: (_) => const Scaffold(backgroundColor: Color(0xFF0B0C10)),
          ),
          home: SplashVideoScreen(
            videoPath: 'assets/videos/sentinelaGpsLogin.mp4',
            onFinished: _onSplashVideoFinished,
          ),
        );
      }

      // Fase 2: vídeo acabou, aguarda inicialização (geralmente <1s com timeout)
      if (!_initialized) {
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          onUnknownRoute: (_) => MaterialPageRoute(
            builder: (_) => const Scaffold(backgroundColor: Color(0xFF0B0C10)),
          ),
          home: const Scaffold(
            backgroundColor: Color(0xFF0B0C10),
            body: SizedBox.shrink(),
          ),
        );
      }
    } else {
      // Para outros flavors: tela preta limpa enquanto inicializa
      if (!_initialized) {
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          onUnknownRoute: (_) => MaterialPageRoute(
            builder: (_) => const Scaffold(backgroundColor: Color(0xFF0B0C10)),
          ),
          home: const Scaffold(
            backgroundColor: Color(0xFF0B0C10),
            body: SizedBox.shrink(),
          ),
        );
      }
    }

    // === APP PRINCIPAL ===
    final router = ref.watch(routerProvider);

    return MaterialApp.router(
      title: config.appName,
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: scaffoldMessengerKey,
      themeMode: config.flavor == Flavor.flowos ? ThemeMode.system : ThemeMode.dark,
      theme: FlowTheme.buildLightTheme(primaryColor: config.primaryColor),
      darkTheme: FlowTheme.buildDarkTheme(primaryColor: config.primaryColor),
      routerConfig: router,
      builder: (context, child) {
        final isDark = MediaQuery.platformBrightnessOf(context) == Brightness.dark ||
            config.flavor != Flavor.flowos;
        final bgColor = isDark ? FlowTheme.backgroundDark : FlowTheme.backgroundLight;
        return Scaffold(
          backgroundColor: bgColor,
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
                    color: const Color(0xFF000000).withValues(alpha: 0.4),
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
