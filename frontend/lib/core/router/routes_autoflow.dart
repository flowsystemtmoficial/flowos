import 'package:go_router/go_router.dart';
import '../../features/autoflow/presentation/agency_settings_screen.dart';
import '../../features/autoflow/presentation/agency_signup_screen.dart';
import '../../features/autoflow/presentation/clients/client_detail_screen.dart';
import '../../features/autoflow/presentation/clients_screen.dart';
import '../../features/autoflow/presentation/finance_dashboard_screen.dart';
import '../../features/autoflow/presentation/home_screen.dart';
import '../../features/autoflow/presentation/invite_screen.dart';
import '../../features/autoflow/presentation/legal/legal_screen.dart';
import '../../features/autoflow/presentation/onboarding_screen.dart';
import '../../features/autoflow/presentation/sale_form_screen.dart';
import '../../features/autoflow/presentation/vehicle_detail_screen.dart';
import '../../features/autoflow/presentation/vehicle_form_screen.dart';
import '../../features/autoflow/presentation/vehicles_screen.dart';

/// Rotas que abrem sem login (além de /autoflow/cadastro).
const autoflowPublicPaths = {'/autoflow/convite', '/autoflow/termos', '/autoflow/privacidade'};

List<RouteBase> buildAutoflowRoutes() => [
  // === ROTAS: AUTOFLOW ===
  GoRoute(
    path: '/autoflow/cadastro',
    name: 'autoflow_cadastro',
    builder: (context, state) => const AgencySignupScreen(),
  ),
  GoRoute(
    path: '/autoflow/convite',
    name: 'autoflow_convite',
    builder: (context, state) => InviteScreen(token: state.uri.queryParameters['token']),
  ),
  GoRoute(
    path: '/autoflow/termos',
    name: 'autoflow_termos',
    builder: (context, state) => const LegalScreen(privacy: false),
  ),
  GoRoute(
    path: '/autoflow/privacidade',
    name: 'autoflow_privacidade',
    builder: (context, state) => const LegalScreen(privacy: true),
  ),
  GoRoute(
    path: '/autoflow/boas-vindas',
    name: 'autoflow_boas_vindas',
    builder: (context, state) => const AutoflowOnboardingScreen(),
  ),
  GoRoute(
    path: '/autoflow/inicio',
    name: 'autoflow_inicio',
    builder: (context, state) => const AutoflowHomeScreen(),
  ),
  GoRoute(
    path: '/autoflow/veiculos',
    name: 'autoflow_veiculos',
    builder: (context, state) => const VehiclesScreen(),
  ),
  GoRoute(
    path: '/autoflow/veiculos/novo',
    name: 'autoflow_veiculo_novo',
    builder: (context, state) => VehicleFormScreen(initialType: state.uri.queryParameters['tipo'] ?? 'car'),
  ),
  GoRoute(
    path: '/autoflow/veiculos/:id',
    name: 'autoflow_veiculo_detalhe',
    builder: (context, state) => VehicleDetailScreen(vehicleId: state.pathParameters['id']!),
  ),
  GoRoute(
    path: '/autoflow/veiculos/:id/editar',
    name: 'autoflow_veiculo_editar',
    builder: (context, state) => VehicleFormScreen(vehicleId: state.pathParameters['id']!),
  ),
  GoRoute(
    path: '/autoflow/clientes',
    name: 'autoflow_clientes',
    builder: (context, state) => const ClientsScreen(),
  ),
  GoRoute(
    path: '/autoflow/clientes/:id',
    name: 'autoflow_cliente_detalhe',
    builder: (context, state) => ClientDetailScreen(clientId: state.pathParameters['id']!),
  ),
  GoRoute(
    path: '/autoflow/vendas',
    redirect: (context, state) => '/autoflow/financeiro?aba=contratos',
  ),
  GoRoute(
    path: '/autoflow/vendas/nova',
    name: 'autoflow_venda_nova',
    builder: (context, state) => SaleFormScreen(
      preselectedVehicleId: state.uri.queryParameters['vehicleId'],
      preselectedClientId: state.uri.queryParameters['clientId'],
    ),
  ),
  GoRoute(
    path: '/autoflow/financeiro',
    name: 'autoflow_financeiro',
    builder: (context, state) => FinanceDashboardScreen(initialTab: state.uri.queryParameters['aba']),
  ),
  GoRoute(
    path: '/admin/perfil',
    name: 'autoflow_perfil',
    builder: (context, state) => const AgencySettingsScreen(),
  ),
];
