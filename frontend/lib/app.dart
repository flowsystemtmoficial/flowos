import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/config/app_config.dart';
import 'core/config/dynamic_config_service.dart';
import 'core/config/imob_infra_mode.dart';
import 'features/imobgrowth/data/imob_runtime_config.dart';
import 'features/imobgrowth/data/imob_theme_mode.dart';
import 'features/imobgrowth/presentation/imob_theme.dart';
import 'core/desktop/velopack_update_host.dart';
import 'fitflow/core/update/android_ota_update_host.dart';
import 'core/router/route_registry.dart';
import 'core/router/router.dart';
import 'core/screens/screen_access.dart';
import 'core/theme/design_tokens.dart';
import 'core/theme/flow_theme.dart';
import 'features/alinhamento/presentation/alinhamento_theme.dart' show kAlnBackground;
import 'core/widgets/splash_video_screen.dart';
import 'core/notifications/ignition_listener.dart';
import 'core/auth/auth_service.dart';
import 'core/auth/fga_permissions.dart';

import 'fitflow/core/theme/app_theme.dart' as fitflow_theme;
import 'fitflow/core/pwa/pwa_utils.dart';
import 'fitflow/core/config/runtime_ct_config.dart';

/// No web, a URL do navegador (ex.: #/alinhamento/comece) vira a rota inicial também dos MaterialApp de carregamento,
/// que só conhecem a própria tela — e o Flutter avisava "Could not navigate to initial route". Aqui a rota inicial
/// dessas telas é sempre a própria tela; o MaterialApp.router assume a URL depois de inicializar.
InitialRouteListFactory _somenteHome(Widget tela) =>
    (_) => [MaterialPageRoute<void>(builder: (_) => tela)];

/// Raiz da aplicação independente de Flavor.
class FlowOSApp extends ConsumerStatefulWidget {
  const FlowOSApp({super.key});

  @override
  ConsumerState<FlowOSApp> createState() => _FlowOSAppState();
}

class _FlowOSAppState extends ConsumerState<FlowOSApp> with WidgetsBindingObserver {
  bool _initialized = false;
  bool _splashVideoFinished = false;
  bool _prefsLoaded = false;
  bool _shouldShowSplashVideo = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initApp();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Telas ligadas/desligadas enquanto o app estava em segundo plano.
    if (state == AppLifecycleState.resumed && _initialized) ref.read(screenAccessProvider.notifier).refresh();
  }

  @override
  void didChangePlatformBrightness() {
    ref.read(imobPlatformBrightnessProvider.notifier).state =
        WidgetsBinding.instance.platformDispatcher.platformBrightness;
  }

  Future<void> _initApp() async {
    final config = ref.read(appConfigProvider);
    final skipSplashOnWeb = kIsWeb && config.flavor == Flavor.fitflow;

    try {
      final prefsKey = config.flavor == Flavor.barber
          ? 'barber_splash_video_shown'
          : config.flavor == Flavor.fitflow
          ? 'fitflow_splash_video_shown'
          : 'tracker_splash_video_shown';
      final prefs = await SharedPreferences.getInstance();
      final hasShownVideo = prefs.getBool(prefsKey) ?? false;
      final hasSavedSession =
          (prefs.getString('auth_jwt_token') ?? '').isNotEmpty;
      // Só o FitFlow tem vídeo de abertura embutido; os demais usam o vídeo de login da Marca.
      final hasBundledSplash = config.flavor == Flavor.fitflow;
      if (!hasBundledSplash || skipSplashOnWeb || hasShownVideo || hasSavedSession) {
        _splashVideoFinished = true;
        _shouldShowSplashVideo = false;
      } else {
        _shouldShowSplashVideo = true;
      }
      _prefsLoaded = true;
    } catch (_) {
      _prefsLoaded = true;
      _shouldShowSplashVideo = config.flavor == Flavor.fitflow && !skipSplashOnWeb;
      if (!_shouldShowSplashVideo) _splashVideoFinished = true;
    }

    try {
      await FgaPermissionsManager.loadFromPrefs();
    } catch (_) {}

    try {
      // Timeout de 5 segundos: se a rede demorar, segue com os padrões locais
      await ref
          .read(dynamicConfigServiceProvider)
          .initialize()
          .timeout(const Duration(seconds: 5));
    } catch (_) {
      // Silencia timeout ou erros de rede — o app funciona com valores padrão
    }

    try {
      // Aguarda a restauração assíncrona da sessão antes de remover a Splash Screen.
      // Isso impede que o app redirecione para /login antes do token ser carregado.
      final authNotifier = ref.read(authStateProvider.notifier);
      await authNotifier.initialization.timeout(const Duration(seconds: 3));
    } catch (_) {
      // Silencia timeouts ou erros para não travar a inicialização do app
    }

    if (mounted) {
      // Sinaliza que o boot está completo: a partir de agora, 401s são legítimos.
      // ANTES desse ponto, 401s de race condition são silenciados para evitar
      // que o onUnauthorized limpe a sessão enquanto o token ainda está sendo restaurado.
      ref.read(appInitializedProvider.notifier).state = true;
      setState(() {
        _initialized = true;
      });
    }
  }

  // Chamado pelo SplashVideoScreen quando o vídeo termina ou o usuário pula
  // Chamado pelo SplashVideoScreen quando o vídeo termina ou o usuário pula
  void _onSplashVideoFinished() async {
    try {
      final config = ref.read(appConfigProvider);
      final prefsKey = config.flavor == Flavor.barber
          ? 'barber_splash_video_shown'
          : config.flavor == Flavor.fitflow
          ? 'fitflow_splash_video_shown'
          : 'tracker_splash_video_shown';
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(prefsKey, true);
    } catch (_) {}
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
    // Inicializa o escutador de ignição SOMENTE após a inicialização estar completa.
    // Se assistido antes (_initialized = false), o trackingStreamProvider dispara
    // requisições sem token, gerando 401s que chamam logout() e apagam a sessão
    // que está sendo restaurada — este era o bug raiz do perfil "Visitante".
    if (_initialized && config.flavor == Flavor.tracker) {
      ref.watch(ignitionListenerProvider);
    }

    // Splash de abertura: APK nativo e PWA mobile (navegador ou instalado).
    final showNativeStyleSplash =
        config.flavor == Flavor.tracker ||
        config.flavor == Flavor.barber ||
        config.flavor == Flavor.fitflow;
    // FitFlow web: login já exibe o vídeo de abertura em mute — splash duplicado
    // quebra no iOS Safari (tela preta + botão Pular).
    final enableSplashVideo = config.flavor == Flavor.fitflow
        ? !kIsWeb
        : !kIsWeb || isMobileWebExperience();

    if (showNativeStyleSplash && enableSplashVideo) {
      if (!_prefsLoaded) {
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          themeMode: ThemeMode.dark,
          darkTheme: config.flavor == Flavor.fitflow
              ? fitflow_theme.AppTheme.buildTheme(
                  primary: config.primaryColor,
                  secondary: config.primaryColor.withValues(alpha: 0.85),
                )
              : FlowTheme.buildDarkTheme(primaryColor: config.primaryColor),
          onUnknownRoute: (_) => MaterialPageRoute(
            builder: (_) => const Scaffold(backgroundColor: Colors.black),
          ),
          onGenerateInitialRoutes: _somenteHome(
            const Scaffold(
              backgroundColor: Color(0xFF0B0C10),
              body: Center(
                child: CircularProgressIndicator(color: Color(0x66FFFFFF)),
              ),
            ),
          ),
        );
      }

      // Fase 1: vídeo ainda rodando → mostra SplashVideoScreen
      if (_shouldShowSplashVideo && !_splashVideoFinished) {
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          themeMode: ThemeMode.dark,
          darkTheme: config.flavor == Flavor.fitflow
              ? fitflow_theme.AppTheme.buildTheme(
                  primary: config.primaryColor,
                  secondary: config.primaryColor.withValues(alpha: 0.85),
                )
              : FlowTheme.buildDarkTheme(primaryColor: config.primaryColor),
          onUnknownRoute: (_) => MaterialPageRoute(
            builder: (_) => const Scaffold(backgroundColor: Color(0xFF0B0C10)),
          ),
          onGenerateInitialRoutes: _somenteHome(
            SplashVideoScreen(
              videoPath: 'assets/images/video_login.mp4',
              networkUrl: config.flavor == Flavor.fitflow
                  ? (ref.read(runtimeCtConfigProvider)?.loginVideoUrl ??
                        ref.read(appVideoUrlProvider))
                  : null,
              onFinished: _onSplashVideoFinished,
            ),
          ),
        );
      }

      // Fase 2: vídeo acabou, aguarda inicialização (geralmente <1s com timeout)
      if (!_initialized) {
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          onUnknownRoute: (_) => MaterialPageRoute(
            builder: (_) => const Scaffold(backgroundColor: Colors.black),
          ),
          onGenerateInitialRoutes: _somenteHome(
            const Scaffold(
              backgroundColor: Color(0xFF0B0C10),
              body: Center(
                child: CircularProgressIndicator(color: Color(0x66FFFFFF)),
              ),
            ),
          ),
        );
      }
    } else {
      // Para outros flavors: tela preta limpa enquanto inicializa
      if (!_initialized) {
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          color: config.flavor == Flavor.alinhamento ? kAlnBackground : null,
          onUnknownRoute: (_) => MaterialPageRoute(
            builder: (_) => const Scaffold(backgroundColor: Colors.black),
          ),
          onGenerateInitialRoutes: _somenteHome(
            const Scaffold(
              backgroundColor: Color(0xFF0B0C10),
              body: Center(
                child: CircularProgressIndicator(color: Color(0x66FFFFFF)),
              ),
            ),
          ),
        );
      }
    }

    // === APP PRINCIPAL ===
    final router = config.flavor == Flavor.fitflow
        ? ref.watch(RouteRegistry.fitflowRouterProvider!)
        : ref.watch(routerProvider);

    // ImobGrowth white-label: tema claro/escuro e cor secundária vêm do cliente.
    final imobRt = config.flavor == Flavor.imobgrowth
        ? ref.watch(imobRuntimeConfigProvider)
        : null;
    // Design System da infra (Triforce › Marca). Cliente white-label mantém as cores e o modo dele.
    final savedTokens = ref.watch(designTokensProvider);
    final clientBrightness = (imobRt?.isLight ?? false) ? Brightness.light : Brightness.dark;
    var tokens = config.isWhiteLabel ? savedTokens?.forWhiteLabel(clientBrightness) : savedTokens;
    // ImobGrowth: a escolha do corretor (Configurações) vence a marca.
    if (config.flavor == Flavor.imobgrowth && ref.watch(imobThemeChoiceProvider) != null) {
      tokens = (tokens ?? DesignTokens.empty)
          .forMode(ref.watch(imobBrightnessProvider), ref.watch(imobBrandBrightnessProvider));
    }
    // ImobGrowth só-infra: telas do Triforce são escuras, sem o tema do app do corretor.
    final soInfra = isImobInfraOnly(config);
    if (soInfra) tokens = null;
    final isLight = (tokens?.mode.isNotEmpty ?? false)
        ? tokens!.mode == 'light'
        : clientBrightness == Brightness.light;

    // ImobGrowth: as telas do corretor leem cores e cantos desta paleta.
    final imobPalette = config.flavor == Flavor.imobgrowth && !soInfra
        ? ImobPalette.from(tokens, isLight ? Brightness.light : Brightness.dark)
        : null;

    ThemeData brand(ThemeData t) {
      final styled = tokens?.applyTo(t) ?? t;
      final client = imobRt?.applyTo(styled) ?? styled;
      return imobPalette == null ? client : imobApplyPalette(client, imobPalette);
    }

    return MaterialApp.router(
      title: config.appName,
      // No PWA, o Flutter pinta a barra de título da janela com esta cor (theme-color).
      color: config.flavor == Flavor.alinhamento ? kAlnBackground : null,
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: scaffoldMessengerKey,
      themeMode: config.flavor == Flavor.flowos
          ? ThemeMode.system
          : isLight
              ? ThemeMode.light
              : ThemeMode.dark,
      theme: brand(
        config.flavor == Flavor.fitflow
            ? fitflow_theme.AppTheme.buildTheme(
                primary: config.primaryColor,
                secondary: config.primaryColor.withValues(alpha: 0.85),
              )
            : FlowTheme.buildLightTheme(primaryColor: config.primaryColor),
      ),
      darkTheme: brand(
        config.flavor == Flavor.fitflow
            ? fitflow_theme.AppTheme.buildTheme(
                primary: config.primaryColor,
                secondary: config.primaryColor.withValues(alpha: 0.85),
              )
            : FlowTheme.buildDarkTheme(primaryColor: config.primaryColor),
      ),
      routerConfig: router,
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('pt', 'BR'), Locale('en', 'US')],
      locale: const Locale('pt', 'BR'),
      builder: (context, child) {
        final isDark =
            MediaQuery.platformBrightnessOf(context) == Brightness.dark ||
            config.flavor != Flavor.flowos;
        final bgColor = isDark
            ? FlowTheme.backgroundDark
            : FlowTheme.backgroundLight;

        final showEcosystemBackground =
            config.flavor == Flavor.barber || config.flavor == Flavor.tracker;

        return AndroidOtaUpdateHost(
          child: VelopackUpdateHost(
            child: Scaffold(
              backgroundColor:
                  tokens?.color('background') ??
                  (tokens?.mode == 'light' || (config.flavor == Flavor.imobgrowth && isLight)
                      ? FlowTheme.backgroundLight
                      : config.flavor == Flavor.grillflow ||
                            config.flavor == Flavor.fitflow
                      ? Colors.black
                      : bgColor),
              body: Stack(
                children: [
                  if (showEcosystemBackground)
                    Positioned.fill(
                      child: Image.asset(
                        'assets/capas/barberflow/background.png',
                        fit: BoxFit.cover,
                      ),
                    ),
                  if (showEcosystemBackground)
                    Positioned.fill(
                      child: ColoredBox(
                        color: Colors.black.withValues(alpha: 0.4),
                      ),
                    ),
                  child ??
                      const ColoredBox(
                        color: Color(0xFF0B0C10),
                        child: Center(
                          child: CircularProgressIndicator(
                            color: Color(0x66FFFFFF),
                          ),
                        ),
                      ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
