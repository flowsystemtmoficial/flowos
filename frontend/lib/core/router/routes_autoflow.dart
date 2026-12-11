import 'package:go_router/go_router.dart';
import '../../features/autoflow/presentation/vehicles_screen.dart';
import '../../features/autoflow/presentation/vehicle_form_screen.dart';
import '../../features/autoflow/presentation/vehicle_detail_screen.dart';
import '../../features/autoflow/presentation/clients_screen.dart';
import '../../features/autoflow/presentation/sales_screen.dart';
import '../../features/autoflow/presentation/sale_form_screen.dart';
import '../../features/autoflow/presentation/finance_dashboard_screen.dart';
import '../../features/autoflow/presentation/agency_settings_screen.dart';
import '../../features/autoflow/presentation/agency_signup_screen.dart';

List<RouteBase> buildAutoflowRoutes() => [
  // === ROTAS: AUTOFLOW ===
  GoRoute(
    path: '/autoflow/cadastro',
    name: 'autoflow_cadastro',
    builder: (context, state) => const AgencySignupScreen(),
  ),
  GoRoute(
    path: '/autoflow/veiculos',
    name: 'autoflow_veiculos',
    builder: (context, state) => const VehiclesScreen(),
  ),
  GoRoute(
    path: '/autoflow/veiculos/novo',
    name: 'autoflow_veiculo_novo',
    builder: (context, state) => const VehicleFormScreen(),
  ),
  GoRoute(
    path: '/autoflow/veiculos/:id',
    name: 'autoflow_veiculo_detalhe',
    builder: (context, state) =>
        VehicleDetailScreen(vehicleId: state.pathParameters['id']!),
  ),
  GoRoute(
    path: '/autoflow/clientes',
    name: 'autoflow_clientes',
    builder: (context, state) => const ClientsScreen(),
  ),
  GoRoute(
    path: '/autoflow/vendas',
    name: 'autoflow_vendas',
    builder: (context, state) => const SalesScreen(),
  ),
  GoRoute(
    path: '/autoflow/vendas/nova',
    name: 'autoflow_venda_nova',
    builder: (context, state) => SaleFormScreen(
      preselectedVehicleId: state.uri.queryParameters['vehicleId'],
    ),
  ),
  GoRoute(
    path: '/autoflow/vendas/:id',
    name: 'autoflow_venda_detalhe',
    builder: (context, state) =>
        SaleInstallmentsScreen(saleId: state.pathParameters['id']!),
  ),
  GoRoute(
    path: '/autoflow/financeiro',
    name: 'autoflow_financeiro',
    builder: (context, state) => const FinanceDashboardScreen(),
  ),
  GoRoute(
    path: '/admin/perfil',
    name: 'autoflow_perfil',
    builder: (context, state) => const AgencySettingsScreen(),
  ),
];
