import 'route_registry.dart';
import 'routes_admin.dart';
import 'routes_alinhamento.dart';
import 'routes_autoflow.dart';
import 'routes_barber.dart';
import 'routes_cerebro.dart';
import 'routes_financeiro.dart';
import 'routes_grillflow.dart';
import 'routes_imobgrowth.dart';
import 'routes_tracker.dart';

/// Todas as rotas do core (tudo menos o FitFlow, que tem router próprio).
/// Usado por: barber, tracker, grillflow, autoflow e admin (flowos), que compartilham shells e telas
/// (dashboard/tracking) e hoje navegam entre os módulos.
void registerAllCoreRoutes() {
  RouteRegistry.register(RouteModule.barber, (_) => buildBarberRoutes());
  RouteRegistry.register(RouteModule.grillflow, (_) => buildGrillflowRoutes());
  RouteRegistry.register(RouteModule.autoflow, (_) => buildAutoflowRoutes());
  RouteRegistry.register(RouteModule.alinhamento, (_) => buildAlinhamentoRoutes());
  RouteRegistry.register(RouteModule.financeiro, (_) => buildFinanceiroRoutes());
  RouteRegistry.register(RouteModule.cerebro, buildCerebroRoutes);
  RouteRegistry.register(RouteModule.tracker, (_) => buildTrackerRoutes());
  RouteRegistry.register(RouteModule.admin, (_) => buildAdminRoutes());
  RouteRegistry.register(RouteModule.imobgrowth, (_) => buildImobgrowthRoutes());
}
