import 'package:go_router/go_router.dart';
import '../theme/flow_background.dart';
import '../../features/appointments/presentation/new_appointment_screen.dart';
import '../../features/appointments/presentation/appointments_screen.dart';
import '../../features/appointments/presentation/appointments_calendar_screen.dart';
import '../../features/appointments/presentation/barber_client_booking_screen.dart';
import '../../features/appointments/presentation/appointment_details_screen.dart';
import '../../features/dashboard/presentation/command_center_screen.dart';
import '../../features/dashboard/presentation/agenda_os_plans_screen.dart';
import '../../features/members/presentation/members_screen.dart';
import '../../features/members/presentation/members_directory_screen.dart';
import '../../features/members/presentation/members_list_screen.dart';
import '../../features/members/presentation/new_member_screen.dart';
import '../../features/members/presentation/new_barber_screen.dart';
import '../../features/members/presentation/new_admin_screen.dart';
import '../../features/members/presentation/edit_member_screen.dart';
import '../../features/members/data/member_service.dart';
import '../../features/services/presentation/services_screen.dart';
import '../../features/services/presentation/services_hub_screen.dart';
import '../../features/services/presentation/services_categories_screen.dart';
import '../../features/services/presentation/new_service_screen.dart';
import '../../features/services/data/service_service.dart';
import '../../features/finance/presentation/finance_screen.dart';
import '../../features/finance/presentation/new_expense_screen.dart';
import '../../features/finance/presentation/finance_summary_screen.dart';
import '../../features/finance/presentation/finance_summary_details_screen.dart';
import '../../features/finance/presentation/finance_metrics_screen.dart';
import '../../features/settings/presentation/profile_screen.dart';
import '../../features/settings/presentation/profile_change_password_screen.dart';
import '../../features/settings/presentation/business_hours_screen.dart';
import '../../features/settings/presentation/barber_commissions_screen.dart';
import '../../features/settings/presentation/booking_site_screen.dart';
import '../../core/notifications/notifications_screen.dart';
import '../../features/settings/presentation/settings_screen.dart';
import '../../features/settings/presentation/preferences_screen.dart';
import '../../features/settings/presentation/support_screen_router.dart';

List<RouteBase> buildBarberRoutes() => [
  // === ROTAS: BARBER FLOW ===
  ShellRoute(
    builder: (context, state, child) {
      return FlowBackground(child: child);
    },
    routes: [
      GoRoute(
        path: '/command-center',
        name: 'command_center',
        builder: (context, state) => const CommandCenterScreen(),
      ),
      GoRoute(
        path: '/plans',
        name: 'agenda_plans',
        builder: (context, state) => const AgendaOsPlansScreen(),
      ),
      GoRoute(
        path: '/barbers/new',
        name: 'new_barber',
        builder: (context, state) => const NewBarberScreen(),
      ),
      GoRoute(
        path: '/admins/new',
        name: 'new_admin',
        builder: (context, state) => const NewAdminScreen(),
      ),
      GoRoute(
        path: '/dashboard/new',
        name: 'new_appointment',
        builder: (context, state) {
          final retroactive =
              state.uri.queryParameters['retroactive'] == 'true';
          final barber = state.uri.queryParameters['barber'];
          final time = state.uri.queryParameters['time'];
          final date = state.uri.queryParameters['date'];
          return NewAppointmentScreen(
            isRetroactive: retroactive,
            initialBarber: barber,
            initialTime: time,
            initialDate: date,
          );
        },
      ),
      GoRoute(
        path: '/members',
        name: 'members',
        builder: (context, state) => const MembersScreen(),
        routes: [
          GoRoute(
            path: 'directory',
            name: 'members_directory',
            builder: (context, state) => const MembersDirectoryScreen(),
            routes: [
              GoRoute(
                path: 'list/:role',
                name: 'members_list',
                builder: (context, state) {
                  final role = state.pathParameters['role'] ?? 'all';
                  return MembersListScreen(role: role);
                },
              ),
            ],
          ),
          GoRoute(
            path: 'new',
            name: 'new_member',
            builder: (context, state) {
              final role = state.uri.queryParameters['role'];
              return NewMemberScreen(initialRole: role);
            },
          ),
          GoRoute(
            path: 'edit/:id',
            name: 'edit_member',
            builder: (context, state) {
              final member = state.extra as Member;
              return EditMemberScreen(member: member);
            },
          ),
          GoRoute(
            path: 'services',
            name: 'services',
            builder: (context, state) => const ServicesHubScreen(),
            routes: [
              GoRoute(
                path: 'list',
                name: 'services_list',
                builder: (context, state) => const ServicesScreen(),
                routes: [
                  GoRoute(
                    path: 'new',
                    name: 'new_service',
                    builder: (context, state) {
                      final service = state.extra as ServiceModel?;
                      return NewServiceScreen(serviceToEdit: service);
                    },
                  ),
                ],
              ),
              GoRoute(
                path: 'new',
                name: 'new_service_hub',
                builder: (context, state) {
                  final service = state.extra as ServiceModel?;
                  return NewServiceScreen(serviceToEdit: service);
                },
              ),
              GoRoute(
                path: 'categories',
                name: 'services_categories',
                builder: (context, state) => const ServicesCategoriesScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/appointments',
        name: 'appointments',
        builder: (context, state) => const AppointmentsScreen(),
        routes: [
          GoRoute(
            path: 'calendar',
            name: 'appointments_calendar',
            builder: (context, state) {
              final view = state.uri.queryParameters['view'] ?? 'day';
              return AppointmentsCalendarScreen(initialView: view);
            },
          ),
          GoRoute(
            path: 'details',
            name: 'appointment_details',
            builder: (context, state) {
              final app = state.extra as Map<String, dynamic>;
              return AppointmentDetailsScreen(appointment: app);
            },
          ),
        ],
      ),
      GoRoute(
        path: '/finance',
        name: 'finance',
        builder: (context, state) => const FinanceScreen(),
        routes: [
          GoRoute(
            path: 'summary',
            name: 'finance_summary',
            builder: (context, state) => const FinanceSummaryScreen(),
            routes: [
              GoRoute(
                path: 'details',
                name: 'finance_summary_details',
                builder: (context, state) =>
                    const FinanceSummaryDetailsScreen(),
              ),
            ],
          ),
          GoRoute(
            path: 'metrics',
            name: 'finance_metrics',
            builder: (context, state) => const FinanceMetricsScreen(),
          ),
          GoRoute(
            path: 'expense/new',
            name: 'new_expense',
            builder: (context, state) => const NewExpenseScreen(),
          ),
        ],
      ),
    ],
  ),
  GoRoute(
    path: '/notifications',
    name: 'notifications',
    builder: (context, state) => const NotificationsScreen(),
  ),
  GoRoute(
    path: '/client/booking',
    name: 'client_booking',
    builder: (context, state) => const BarberClientBookingScreen(),
  ),
  GoRoute(
    path: '/settings',
    name: 'settings',
    builder: (context, state) => const SettingsScreen(),
    routes: [
      GoRoute(
        path: 'profile',
        name: 'profile',
        builder: (context, state) => const ProfileScreen(),
        routes: [
          GoRoute(
            path: 'change-password',
            name: 'profile_change_password',
            builder: (context, state) => const ProfileChangePasswordScreen(),
          ),
        ],
      ),
      GoRoute(
        path: 'preferences',
        name: 'preferences',
        builder: (context, state) => const PreferencesScreen(),
      ),
      GoRoute(
        path: 'business_hours',
        name: 'business_hours',
        builder: (context, state) => const BusinessHoursScreen(),
      ),
      GoRoute(
        path: 'commissions',
        name: 'barber_commissions',
        builder: (context, state) => const BarberCommissionsScreen(),
      ),
      GoRoute(
        path: 'support',
        name: 'tracker_support',
        builder: (context, state) => const SupportScreenRouter(),
      ),
      GoRoute(
        path: 'booking-site',
        name: 'booking_site_settings',
        builder: (context, state) => const BookingSiteScreen(),
      ),
    ],
  ),
];
