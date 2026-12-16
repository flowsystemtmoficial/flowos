import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../config/app_config.dart';

/// Módulos de rotas dos produtos, na ordem em que o router os monta.
enum RouteModule {
  barber,
  grillflow,
  autoflow,
  alinhamento,
  financeiro,
  cerebro,
  tracker,
  admin,
  imobgrowth,
}

typedef RouteModuleBuilder = List<RouteBase> Function(AppConfig config);

/// Registro de rotas por flavor.
///
/// O router **não importa** as rotas dos produtos: cada `lib/main_*.dart` registra só as do seu
/// flavor (via `route_bundle_*.dart`) antes do `runApp`. Assim o compilador só alcança o código que o
/// flavor usa. Antes, qualquer flavor compilava o app inteiro (~500 mil linhas), o que levava
/// ~5 min no primeiro `flutter run` do Triforce. (`deferred as` não resolve: o compilador continua
/// compilando o código adiado; só o registro por `main` o deixa fora do build.)
class RouteRegistry {
  RouteRegistry._();

  static final Map<RouteModule, RouteModuleBuilder> _builders = {};

  static void register(RouteModule module, RouteModuleBuilder builder) =>
      _builders[module] = builder;

  static bool isRegistered(RouteModule module) => _builders.containsKey(module);

  /// Rotas dos módulos registrados, na ordem do enum [RouteModule].
  static List<RouteBase> build(AppConfig config) => [
    for (final module in RouteModule.values)
      if (_builders[module] != null) ..._builders[module]!(config),
  ];

  /// Router do FitFlow (registrado só por `main_fitflow.dart`).
  static Provider<GoRouter>? fitflowRouterProvider;
}
