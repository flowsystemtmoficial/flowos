import 'package:go_router/go_router.dart';
import '../theme/flow_background.dart';
import '../../features/tracking/presentation/guardian_command_center_screen.dart';
import '../../features/tracking/presentation/widgets/tracker_setup_gate.dart';
import '../../features/tracking/presentation/guardian_test_command_center_screen.dart';
import '../../features/tracking/presentation/map_screen.dart';
import '../../features/tracking/presentation/guardian_admin_dashboard.dart';
import '../../features/tracking/presentation/guardian_history_screen.dart';
import '../../features/tracking/presentation/guardian_billing_screen.dart';
import '../../features/tracking/presentation/guardian_commands_screen.dart';
import '../../features/tracking/presentation/guardian_geofences_screen.dart';
import '../../features/tracking/presentation/guardian_vehicles_screen.dart';
import '../../features/tracking/presentation/guardian_edit_vehicle_screen.dart';
import '../../features/tracking/presentation/about_app_screen.dart';
import '../../features/tracking/domain/tracking_provider.dart';
import '../../features/tracking/presentation/guardian_contract_agreement_screen.dart';

List<RouteBase> buildTrackerRoutes() => [
  // === ROTAS: SENTINELA GPS ===
  // Contrato do Sentinela: vive aqui (módulo adiado) para os outros flavors não compilarem o tracking.
  GoRoute(
    path: '/contract-agreement',
    name: 'contract_agreement',
    builder: (context, state) => const GuardianContractAgreementScreen(),
  ),
  // /guardian-center fica FORA do ShellRoute para funcionar como initialLocation
  GoRoute(
    path: '/guardian-center',
    name: 'guardian_center',
    builder: (context, state) => const FlowBackground(
      child: TrackerSetupGate(child: GuardianCommandCenterScreen()),
    ),
  ),
  GoRoute(
    path: '/guardian-center-test',
    name: 'guardian_center_test',
    builder: (context, state) =>
        const FlowBackground(child: GuardianTestCommandCenterScreen()),
  ),
  GoRoute(
    path: '/guardian-center-teste',
    name: 'guardian_center_teste',
    builder: (context, state) =>
        const FlowBackground(child: GuardianTestCommandCenterScreen()),
  ),
  ShellRoute(
    builder: (context, state, child) {
      return FlowBackground(child: TrackerSetupGate(child: child));
    },
    routes: [
      GoRoute(
        path: '/map',
        name: 'tracker_map',
        builder: (context, state) => const MapScreen(),
      ),
      GoRoute(
        path: '/history',
        name: 'tracker_history',
        builder: (context, state) => const GuardianHistoryScreen(),
      ),
      GoRoute(
        path: '/billing',
        name: 'tracker_billing',
        builder: (context, state) => const GuardianBillingScreen(),
      ),
      GoRoute(
        path: '/commands',
        name: 'tracker_commands',
        builder: (context, state) {
          final initialTrackerId = state.uri.queryParameters['trackerId'];
          return GuardianCommandsScreen(initialTrackerId: initialTrackerId);
        },
      ),
      GoRoute(
        path: '/geofences',
        name: 'tracker_geofences',
        builder: (context, state) => const GuardianGeofencesScreen(),
      ),
    ],
  ),
  GoRoute(
    path: '/vehicles',
    name: 'tracker_vehicles',
    builder: (context, state) =>
        const TrackerSetupGate(child: GuardianVehiclesScreen()),
  ),
  GoRoute(
    path: '/edit-vehicle',
    name: 'tracker_edit_vehicle',
    builder: (context, state) {
      final tracker = state.extra as TrackerModel;
      return TrackerSetupGate(
        child: GuardianEditVehicleScreen(tracker: tracker),
      );
    },
  ),
  GoRoute(
    path: '/admin/guardian',
    name: 'guardian_admin',
    builder: (context, state) => const GuardianAdminDashboard(),
  ),
  GoRoute(
    path: '/about_app',
    name: 'about_app',
    builder: (context, state) => const AboutAppScreen(),
  ),
];
