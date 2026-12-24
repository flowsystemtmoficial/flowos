import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_config.dart';
import '../config/imob_infra_mode.dart';
import '../auth/auth_service.dart';
import '../auth/auth_provider.dart';
import '../auth/fga_permissions.dart';
import '../services/app_error_reporter.dart';
import '../screens/screen_access.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/change_password_screen.dart'; // <--- NEW
import '../../features/onboarding/presentation/onboarding_screen.dart';
import '../../features/grillflow/core/grill_access.dart';

import 'route_registry.dart';
import 'routes_autoflow.dart' show autoflowPublicPaths;
export 'route_pages.dart' show buildGrillPage, buildTransparentPage;

// O hasWorkspaceProvider agora reside no clerk_service.dart

final rootNavigatorKey = GlobalKey<NavigatorState>();
final scaffoldMessengerKey = GlobalKey<ScaffoldMessengerState>();

/// Notifier auxiliar para acionar a reavaliação de rotas do GoRouter de forma reativa.
class RouterTransitionNotifier extends ChangeNotifier {
  final Ref _ref;

  RouterTransitionNotifier(this._ref) {
    // Escuta mudanças de estados importantes de roteamento e notifica ouvintes
    _ref.listen<bool>(authStateProvider, (_, __) => notifyListeners());
    _ref.listen<bool>(hasWorkspaceProvider, (_, __) => notifyListeners());
    _ref.listen<bool>(
      needsPasswordChangeProvider,
      (_, __) => notifyListeners(),
    );
    _ref.listen<bool>(isRoleAllowedProvider, (_, __) => notifyListeners());
    _ref.listen<AsyncValue<bool>>(
      clientContractAcceptedProvider,
      (_, __) => notifyListeners(),
    );
    _ref.listen<Set<String>>(screenAccessProvider, (_, __) => notifyListeners());
  }
}

final routerTransitionNotifierProvider = Provider<RouterTransitionNotifier>((
  ref,
) {
  return RouterTransitionNotifier(ref);
});

/// Roteador inteligente que lê o AppConfig para decidir a rota raiz do Flavor
final routerProvider = Provider<GoRouter>((ref) {
  final config = ref.watch(appConfigProvider);
  final notifier = ref.watch(routerTransitionNotifierProvider);

  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: config.initialRoute,
    observers: [AppErrorRouteObserver.instance],
    refreshListenable: notifier,
    redirect: (context, state) {
      final isAuth = ref.read(authStateProvider);
      final hasWorkspace = ref.read(hasWorkspaceProvider);
      final needsPasswordChange = ref.read(needsPasswordChangeProvider);
      final isRoleAllowed = ref.read(isRoleAllowedProvider);

      final contractAcceptedAsync = ref.read(clientContractAcceptedProvider);

      // Se estiver carregando o status do contrato, segura o redirecionamento para evitar flicker
      if (isAuth && contractAcceptedAsync.isLoading) {
        return null;
      }

      final contractAccepted = contractAcceptedAsync.value ?? false;

      final isGoingToLogin = state.uri.path == '/login';
      final isGoingToAutoflowSignup = state.uri.path == '/autoflow/cadastro';
      final isGoingToOnboarding = state.uri.path == '/onboarding';
      final isGoingToChangePassword = state.uri.path == '/change-password';
      final isGoingToContract = state.uri.path == '/contract-agreement';
      final isGoingToPlanning = state.uri.toString().startsWith(
        '/admin/planning',
      );

      // 1. Não autenticado → login
      if (!isAuth) {
        final isPublicAutoflow = autoflowPublicPaths.contains(state.uri.path);
        return (isGoingToLogin || isGoingToAutoflowSignup || isPublicAutoflow) ? null : '/login';
      }

      // Proteção de planejamento FGA
      if (isAuth && isGoingToPlanning) {
        final email = ref.read(currentUserProvider)?.email;
        final perms = getPermissions(email);
        if (!perms.hasPlanning) {
          return '/admin/dashboard';
        }
      }

      // 2. Autenticado mas role incompatível com este app → logout + login
      // Isso bloqueia tentativas de acessar o app errado mesmo com token válido
      if (isAuth && !isRoleAllowed) {
        // Dispara logout de forma assíncrona (não bloqueia o redirect)
        Future.microtask(() => ref.read(authStateProvider.notifier).logout());
        return '/login';
      }

      // 3. Precisa trocar a senha
      if (isAuth && needsPasswordChange) {
        return isGoingToChangePassword ? null : '/change-password';
      }

      // === BLOQUEIO DE CONTRATO (SENTINELA GPS) ===
      if (isAuth && config.flavor == Flavor.tracker && !contractAccepted) {
        return isGoingToContract ? null : '/contract-agreement';
      }

      final needsWorkspace =
          config.flavor != Flavor.flowos &&
          config.flavor != Flavor.tracker &&
          config.flavor != Flavor.grillflow &&
          config.flavor != Flavor.autoflow &&
          config.flavor != Flavor.alinhamento &&
          config.flavor != Flavor.financeiro &&
          config.flavor != Flavor.cerebro &&
          config.flavor != Flavor.imobgrowth;

      // 4. Sem workspace configurado
      if (isAuth && !hasWorkspace && needsWorkspace) {
        return isGoingToOnboarding ? null : '/onboarding';
      }

      // 5. Já autenticado e em tela de login/onboarding/contrato (se não visualizado voluntariamente) → redireciona para home
      final isViewingContractVoluntarily =
          state.uri.queryParameters['view'] == 'true';
      if (isAuth &&
          (!needsWorkspace || hasWorkspace) &&
          !needsPasswordChange &&
          (contractAccepted || config.flavor != Flavor.tracker) &&
          (isGoingToLogin ||
              isGoingToOnboarding ||
              isGoingToChangePassword ||
              (isGoingToContract && !isViewingContractVoluntarily))) {
        if (config.flavor == Flavor.grillflow) {
          final role = ref.read(currentUserProvider)?.role;
          return grillHomeRouteForRole(role);
        }
        return config.initialRoute;
      }

      // ImobGrowth web: só as telas da infra.
      if (isAuth && isImobInfraOnly(config) && !imobInfraAllowsPath(state.uri.path)) {
        return kImobInfraHome;
      }

      // GrillFlow: garçom e caixa só acessam rotas permitidas
      if (isAuth && config.flavor == Flavor.grillflow) {
        final role = ref.read(currentUserProvider)?.role;
        final path = state.uri.path;
        if (!canAccessGrillRoute(role, path)) {
          return grillHomeRouteForRole(role);
        }
      }

      // Telas desligadas voltam para o início, que nunca é bloqueado (senão haveria loop).
      if (isAuth) {
        final home = config.flavor == Flavor.grillflow
            ? grillHomeRouteForRole(ref.read(currentUserProvider)?.role)
            : config.initialRoute;
        if (state.uri.path != home && !ref.read(screenGateProvider)(state.uri.path)) return home;
      }

      return null;
    },

    routes: [
      GoRoute(path: '/', redirect: (context, state) => config.initialRoute),
      GoRoute(
        path: '/login',
        name: 'login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: '/change-password',
        name: 'change_password',
        builder: (context, state) => const ChangePasswordScreen(),
      ),
      GoRoute(
        path: '/onboarding',
        name: 'onboarding',
        builder: (context, state) => const OnboardingScreen(),
      ),
      // Rotas dos produtos: só os módulos registrados pelo main do flavor (ver route_registry.dart).
      // '/contract-agreement' vem do módulo do tracker.
      ...RouteRegistry.build(config),
    ],
  );
});
