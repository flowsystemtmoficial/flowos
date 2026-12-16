import 'route_registry.dart';
import 'routes_alinhamento.dart';
import 'routes_autoflow.dart';
import 'routes_cerebro.dart';
import 'routes_financeiro.dart';
import 'routes_imobgrowth.dart';

/// Rotas do Triforce e dos apps que se linkam com ele (`/alinhamento` ↔ `/cerebro`,
/// `/financeiro`, `/imobgrowth`). `/autoflow/cadastro` entra porque o login de qualquer flavor leva até ele.
/// Usado por: alinhamento, bioflow, corretorlink, cerebro, financeiro e imobgrowth.
void registerTriforceRoutes() {
  RouteRegistry.register(RouteModule.alinhamento, (_) => buildAlinhamentoRoutes());
  RouteRegistry.register(RouteModule.autoflow, (_) => buildAutoflowRoutes());
  RouteRegistry.register(RouteModule.cerebro, buildCerebroRoutes);
  RouteRegistry.register(RouteModule.financeiro, (_) => buildFinanceiroRoutes());
  RouteRegistry.register(RouteModule.imobgrowth, (_) => buildImobgrowthRoutes());
}
