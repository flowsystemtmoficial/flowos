import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_config.dart';
import '../auth/auth_service.dart';
import '../auth/auth_provider.dart';
import '../auth/fga_permissions.dart';
import '../theme/flow_background.dart';
import '../services/app_error_reporter.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/change_password_screen.dart'; // <--- NEW
import '../../features/onboarding/presentation/onboarding_screen.dart';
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
import '../../features/grillflow/core/grill_access.dart';
import '../../features/grillflow/presentation/grill_command_center_screen.dart';
import '../../features/grillflow/presentation/grillflow_plans_screen.dart';
import '../../features/grillflow/presentation/grill_menu_screen.dart';
import '../../features/grillflow/presentation/grill_manage_categories_screen.dart';
import '../../features/grillflow/presentation/grill_finance_screen.dart';
import '../../features/grillflow/presentation/grill_support_screen.dart';
import '../../features/grillflow/presentation/grill_add_item_screen.dart';
import '../../features/grillflow/presentation/grill_item_library_screen.dart';
import '../../features/grillflow/presentation/grill_add_library_item_screen.dart';
import '../../features/grillflow/presentation/grill_edit_item_screen.dart';
import '../../features/grillflow/presentation/grill_product_details_screen.dart';
import '../../features/grillflow/presentation/grill_employees_screen.dart';
import '../../features/grillflow/presentation/grill_add_employee_screen.dart';
import '../../features/grillflow/presentation/grill_edit_employee_screen.dart';
import '../../features/grillflow/presentation/grill_employee_detail_screen.dart';
import '../../features/grillflow/data/models/funcionario_model.dart';
import '../../features/grillflow/presentation/grill_cashier_dashboard.dart';
import '../../features/grillflow/presentation/grill_comanda_rapida_screen.dart';
import '../../features/grillflow/presentation/grill_mesa_details_screen.dart';
import '../../features/grillflow/presentation/grill_add_order_screen.dart';
import '../../features/grillflow/presentation/grill_delivery_screen.dart';
import '../../features/grillflow/presentation/grill_backoffice_screen.dart';
import '../../features/grillflow/presentation/grill_fiado_screen.dart';
import '../../features/grillflow/presentation/grill_stock_screen.dart';
import '../../features/grillflow/presentation/widgets/grill_payment_dialog.dart';
import '../../features/grillflow/presentation/grill_caixa_screen.dart';
import '../../features/grillflow/presentation/grill_sync_conflicts_screen.dart';
import '../../features/settings/presentation/settings_screen.dart';
import '../../features/settings/presentation/preferences_screen.dart';

import '../../features/tracking/presentation/guardian_command_center_screen.dart';
import '../../features/tracking/presentation/widgets/tracker_setup_gate.dart';
import '../../features/tracking/presentation/guardian_test_command_center_screen.dart';
import '../../features/tracking/presentation/map_screen.dart';
import '../../features/tracking/presentation/guardian_admin_dashboard.dart';
import '../../features/tracking/presentation/guardian_add_tracker_screen.dart';
import '../../features/tracking/presentation/guardian_edit_tracker_screen.dart';
import '../../features/tracking/presentation/guardian_tracker_details_screen.dart';
import '../../features/tracking/presentation/guardian_contract_agreement_screen.dart';
import '../../features/dashboard/presentation/flowos_admin_dashboard.dart';
import '../../features/dashboard/presentation/fga_command_center_screen.dart';
import '../../features/dashboard/presentation/flowos_client_details_screen.dart';
import '../../features/dashboard/presentation/flowos_new_client_screen.dart';
import '../../features/dashboard/presentation/flowos_vps_monitor_screen.dart';
import '../../features/planning/presentation/planning_screen.dart';
import '../../features/planning/presentation/planning_cycle_details_screen.dart';
import '../../features/planning/presentation/planning_culture_screen.dart';
import '../../features/dashboard/presentation/flowos_kanban_screen.dart';
import '../../features/dashboard/presentation/flowos_task_details_screen.dart';
import '../../features/dashboard/presentation/flowos_tasks_week_dashboard_screen.dart';
import '../../features/dashboard/presentation/flowos_pomodoro_screen.dart';
import '../../features/dashboard/presentation/flowos_costs_screen.dart';
import '../../features/dashboard/presentation/flowos_products_screen.dart';
import '../../features/dashboard/presentation/flowos_product_details_screen.dart';
import '../../features/dashboard/presentation/flowos_create_task_screen.dart';
import '../../features/dashboard/presentation/flowos_customize_brand_screen.dart';
import '../../features/dashboard/presentation/flowos_product_finance_pricing_screen.dart';
import '../../features/dashboard/presentation/flowos_product_tasks_screen.dart';
import '../../features/dashboard/presentation/flowos_product_users_screen.dart';
import '../../features/dashboard/presentation/fga_permissions_management_screen.dart';
import '../../features/dashboard/presentation/flowos_product_user_detail_screen.dart';
import '../../features/dashboard/presentation/flowos_product_user_create_screen.dart';
import '../../features/dashboard/presentation/flowos_product_user_edit_screen.dart';
import '../../features/dashboard/presentation/flowos_product_test_environment_screen.dart';
import '../../features/dashboard/presentation/flowos_fitflow_error_logs_screen.dart';
import '../../features/dashboard/presentation/flowos_fitflow_error_log_detail_screen.dart';
import '../../features/dashboard/presentation/flowos_fitflow_app_clients_screen.dart';
import '../../features/dashboard/presentation/flowos_fitflow_cts_screen.dart';
import '../../features/dashboard/presentation/flowos_fitflow_ct_detail_screen.dart';
import '../../features/dashboard/presentation/flowos_fitflow_new_ct_wizard_screen.dart';
import '../../features/dashboard/presentation/flowos_image_library_screen.dart';
import '../../features/dashboard/presentation/flowos_pricing_calculator_screen.dart';
import '../../features/planning/presentation/planning_objective_details_screen.dart';
import '../../features/planning/presentation/planning_trimestral_landing_screen.dart';
import '../../features/planning/presentation/planning_trimestral_projects_screen.dart';
import '../../features/planning/presentation/planning_group_details_screen.dart';
import '../../features/tracking/presentation/guardian_history_screen.dart';
import '../../features/tracking/presentation/guardian_billing_screen.dart';
import '../../features/tracking/presentation/guardian_commands_screen.dart';
import '../../features/tracking/presentation/guardian_geofences_screen.dart';
import '../../features/tracking/presentation/guardian_vehicles_screen.dart';
import '../../features/tracking/presentation/guardian_edit_vehicle_screen.dart';
import '../../features/tracking/presentation/about_app_screen.dart';
import '../../features/settings/presentation/support_screen_router.dart';
import '../../features/tracking/domain/tracking_provider.dart';
import '../../features/marketing/presentation/fga_marketing_screen.dart';
import '../../features/marketing/presentation/fga_marketing_images_screen.dart';
import '../../features/leads/presentation/fga_leads_screen.dart';
import '../../features/leads/presentation/fga_leads_search_screen.dart';
import '../../features/social/presentation/fga_social_profiles_screen.dart';
import '../../features/social/presentation/fga_social_profile_detail_screen.dart';
import '../../features/sites/presentation/fga_sites_playbook_screen.dart';

// O hasWorkspaceProvider agora reside no clerk_service.dart

/// Páginas GrillFlow: transição instantânea e opaca (como shell do FitFlow).
CustomTransitionPage<T> buildGrillPage<T>({
  required GoRouterState state,
  required Widget child,
}) {
  return CustomTransitionPage<T>(
    key: state.pageKey,
    child: child,
    transitionDuration: Duration.zero,
    reverseTransitionDuration: Duration.zero,
    transitionsBuilder: (_, __, ___, child) => child,
  );
}

/// Helper para criar páginas transparentes (evita flash cinza na navegação)
CustomTransitionPage<T> buildTransparentPage<T>({
  required BuildContext context,
  required GoRouterState state,
  required Widget child,
}) {
  return CustomTransitionPage<T>(
    key: state.pageKey,
    child: child,
    opaque: false,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      return FadeTransition(opacity: animation, child: child);
    },
  );
}

final rootNavigatorKey = GlobalKey<NavigatorState>();
final scaffoldMessengerKey = GlobalKey<ScaffoldMessengerState>();

/// Notifier auxiliar para acionar a reavaliação de rotas do GoRouter de forma reativa.
class RouterTransitionNotifier extends ChangeNotifier {
  final Ref _ref;

  RouterTransitionNotifier(this._ref) {
    // Escuta mudanças de estados importantes de roteamento e notifica ouvintes
    _ref.listen<bool>(authStateProvider, (_, __) => notifyListeners());
    _ref.listen<bool>(hasWorkspaceProvider, (_, __) => notifyListeners());
    _ref.listen<bool>(needsPasswordChangeProvider, (_, __) => notifyListeners());
    _ref.listen<bool>(isRoleAllowedProvider, (_, __) => notifyListeners());
    _ref.listen<AsyncValue<bool>>(clientContractAcceptedProvider, (_, __) => notifyListeners());
  }
}

final routerTransitionNotifierProvider = Provider<RouterTransitionNotifier>((ref) {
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
      final isGoingToOnboarding = state.uri.path == '/onboarding';
      final isGoingToChangePassword = state.uri.path == '/change-password';
      final isGoingToContract = state.uri.path == '/contract-agreement';
      final isGoingToPlanning = state.uri.toString().startsWith('/admin/planning');

      // 1. Não autenticado → login
      if (!isAuth) {
        return isGoingToLogin ? null : '/login';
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

      final needsWorkspace = config.flavor != Flavor.flowos &&
          config.flavor != Flavor.tracker &&
          config.flavor != Flavor.grillflow;

      // 4. Sem workspace configurado
      if (isAuth && !hasWorkspace && needsWorkspace) {
        return isGoingToOnboarding ? null : '/onboarding';
      }

      // 5. Já autenticado e em tela de login/onboarding/contrato (se não visualizado voluntariamente) → redireciona para home
      final isViewingContractVoluntarily = state.uri.queryParameters['view'] == 'true';
      if (isAuth && (!needsWorkspace || hasWorkspace) && !needsPasswordChange && 
          (contractAccepted || config.flavor != Flavor.tracker) &&
          (isGoingToLogin || isGoingToOnboarding || isGoingToChangePassword || (isGoingToContract && !isViewingContractVoluntarily))) {
        if (config.flavor == Flavor.grillflow) {
          final role = ref.read(currentUserProvider)?.role;
          return grillHomeRouteForRole(role);
        }
        return config.initialRoute; 
      }

      // GrillFlow: garçom e caixa só acessam rotas permitidas
      if (isAuth && config.flavor == Flavor.grillflow) {
        final role = ref.read(currentUserProvider)?.role;
        final path = state.uri.path;
        if (!canAccessGrillRoute(role, path)) {
          return grillHomeRouteForRole(role);
        }
      }

      return null;
    },

    routes: [
      GoRoute(
        path: '/',
        redirect: (context, state) => config.initialRoute,
      ),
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
      GoRoute(
        path: '/contract-agreement',
        name: 'contract_agreement',
        builder: (context, state) => const GuardianContractAgreementScreen(),
      ),
      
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
              final retroactive = state.uri.queryParameters['retroactive'] == 'true';
              final barber = state.uri.queryParameters['barber'];
              final time = state.uri.queryParameters['time'];
              final date = state.uri.queryParameters['date'];
              return NewAppointmentScreen(
                isRetroactive: retroactive,
                initialBarber: barber,
                initialTime: time,
                initialDate: date,
              );
            }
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
                    builder: (context, state) =>
                        const ServicesCategoriesScreen(),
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
                    builder: (context, state) => const FinanceSummaryDetailsScreen(),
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

      // === ROTAS: GRILL FLOW ===
      ShellRoute(
        builder: (context, state, child) => Scaffold(
          backgroundColor: const Color(0xFF000000),
          body: child,
        ),
        routes: [
          GoRoute(
            path: '/grillflow/command-center',
            name: 'grill_command_center',
            pageBuilder: (context, state) => buildGrillPage(
              state: state,
              child: const GrillCommandCenterScreen(),
            ),
          ),
          GoRoute(
            path: '/grillflow/plans',
            name: 'grill_plans',
            pageBuilder: (context, state) => buildGrillPage(
              state: state,
              child: const GrillflowPlansScreen(),
            ),
          ),
          GoRoute(
            path: '/grillflow/relatorios',
            redirect: (context, state) => '/grillflow/financeiro',
          ),
          GoRoute(
            path: '/grillflow/inicio',
            redirect: (context, state) => '/grillflow/financeiro',
          ),
          GoRoute(
            path: '/grillflow/gerenciar',
            redirect: (context, state) => '/grillflow/command-center',
          ),
          GoRoute(
            path: '/grillflow/mesas',
            name: 'grill_pdv',
            pageBuilder: (context, state) {
              final tab = state.uri.queryParameters['tab'];
              final initialSection = switch (tab) {
                'comandas' => GrillMesasSection.comandas,
                'historico' => GrillMesasSection.historico,
                _ => GrillMesasSection.mapa,
              };
              return buildGrillPage(
                state: state,
                child: GrillCashierDashboard(initialSection: initialSection),
              );
            },
            routes: [
              GoRoute(
                path: ':numero',
                name: 'grill_mesa_details',
                pageBuilder: (context, state) {
                  final numero = int.tryParse(state.pathParameters['numero'] ?? '') ?? 0;
                  return buildGrillPage(
                    state: state,
                    child: GrillMesaDetailsScreen(mesaId: numero),
                  );
                },
                routes: [
                  GoRoute(
                    path: 'adicionar',
                    name: 'grill_mesa_add_order',
                    pageBuilder: (context, state) {
                      final numero = int.tryParse(state.pathParameters['numero'] ?? '') ?? 0;
                      return buildGrillPage(
                        state: state,
                        child: GrillAddOrderScreen(mesaNumero: numero),
                      );
                    },
                  ),
                ],
              ),
            ],
          ),
          GoRoute(
            path: '/grillflow/comandas',
            redirect: (context, state) => '/grillflow/mesas?tab=comandas',
          ),
          GoRoute(
            path: '/grillflow/balcao',
            name: 'grill_balcao',
            pageBuilder: (context, state) => buildGrillPage(
              state: state,
              child: const GrillComandaRapidaScreen(),
            ),
          ),
          GoRoute(
            path: '/grillflow/comanda-rapida',
            redirect: (context, state) => '/grillflow/balcao',
          ),
          GoRoute(
            path: '/grillflow/delivery',
            name: 'grill_delivery',
            pageBuilder: (context, state) => buildGrillPage(
              state: state,
              child: const GrillDeliveryScreen(),
            ),
          ),
          GoRoute(
            path: '/grillflow/retaguarda',
            name: 'grill_retaguarda',
            pageBuilder: (context, state) => buildGrillPage(
              state: state,
              child: const GrillBackofficeScreen(),
            ),
          ),
          GoRoute(
            path: '/grillflow/fiado',
            name: 'grill_fiado',
            pageBuilder: (context, state) => buildGrillPage(
              state: state,
              child: const GrillFiadoScreen(),
            ),
          ),
          GoRoute(
            path: '/grillflow/estoque',
            name: 'grill_estoque',
            pageBuilder: (context, state) => buildGrillPage(
              state: state,
              child: const GrillStockScreen(),
            ),
          ),
          GoRoute(
            path: '/grillflow/relatorio/:type',
            name: 'grill_report_detail',
            pageBuilder: (context, state) {
              final type = state.pathParameters['type']!;
              final title = state.uri.queryParameters['title'] ??
                  state.extra as String? ??
                  'Relatório';
              return buildGrillPage(
                state: state,
                child: GrillReportDetailScreen(reportType: type, title: title),
              );
            },
          ),
          GoRoute(
            path: '/grillflow/sync-conflicts',
            name: 'grill_sync_conflicts',
            pageBuilder: (context, state) => buildGrillPage(
              state: state,
              child: const GrillSyncConflictsScreen(),
            ),
          ),
          GoRoute(
            path: '/grillflow/caixa',
            name: 'grillflow_caixa',
            redirect: (context, state) {
              final tab = state.uri.queryParameters['tab'];
              if (tab == 'vendas') return '/grillflow/balcao';
              return null;
            },
            pageBuilder: (context, state) {
              return buildGrillPage(
                state: state,
                child: const GrillCaixaScreen(),
              );
            },
          ),
          GoRoute(
            path: '/grillflow/cardapio',
            name: 'grill_menu',
            pageBuilder: (context, state) => buildGrillPage(
              state: state,
              child: const GrillMenuScreen(),
            ),
          ),
          GoRoute(
            path: '/grillflow/cardapio/itens',
            name: 'grill_manage_items',
            redirect: (context, state) => '/grillflow/cardapio',
          ),
          GoRoute(
            path: '/grillflow/cardapio/categorias',
            name: 'grill_manage_categories',
            pageBuilder: (context, state) => buildGrillPage(
              state: state,
              child: const GrillManageCategoriesScreen(),
            ),
          ),
          GoRoute(
            path: '/grillflow/cardapio/biblioteca',
            name: 'grill_item_library',
            pageBuilder: (context, state) => buildGrillPage(
              state: state,
              child: const GrillItemLibraryScreen(),
            ),
          ),
          GoRoute(
            path: '/grillflow/cardapio/biblioteca/:itemId',
            name: 'grill_add_library_item',
            pageBuilder: (context, state) {
              final itemId = state.pathParameters['itemId']!;
              return buildGrillPage(
                state: state,
                child: GrillAddLibraryItemScreen(libraryItemId: itemId),
              );
            },
          ),
          GoRoute(
            path: '/grillflow/novo-item',
            name: 'grill_novo_item',
            pageBuilder: (context, state) => buildGrillPage(
              state: state,
              child: const GrillAddItemScreen(),
            ),
          ),
          GoRoute(
            path: '/grillflow/editar-item/:id',
            name: 'grill_editar_item',
            pageBuilder: (context, state) {
              final id = state.pathParameters['id']!;
              return buildGrillPage(
                state: state,
                child: GrillEditItemScreen(productId: id),
              );
            },
          ),
          GoRoute(
            path: '/grillflow/produto/:id',
            name: 'grill_product_details',
            pageBuilder: (context, state) {
              final id = state.pathParameters['id']!;
              return buildGrillPage(
                state: state,
                child: GrillProductDetailsScreen(productId: id),
              );
            },
          ),
          GoRoute(
            path: '/grillflow/equipe/novo',
            name: 'grill_novo_funcionario',
            pageBuilder: (context, state) => buildGrillPage(
              state: state,
              child: const GrillAddEmployeeScreen(),
            ),
          ),
          GoRoute(
            path: '/grillflow/equipe/editar',
            name: 'grill_editar_funcionario',
            pageBuilder: (context, state) {
              final Funcionario func = state.extra as Funcionario;
              return buildGrillPage(
                state: state,
                child: GrillEditEmployeeScreen(funcionario: func),
              );
            },
          ),
          GoRoute(
            path: '/grillflow/equipe/detalhe',
            name: 'grill_detalhe_funcionario',
            pageBuilder: (context, state) {
              final Funcionario func = state.extra as Funcionario;
              return buildGrillPage(
                state: state,
                child: GrillEmployeeDetailScreen(funcionario: func),
              );
            },
          ),
          GoRoute(
            path: '/grillflow/equipe',
            name: 'grill_equipe',
            pageBuilder: (context, state) => buildGrillPage(
              state: state,
              child: const GrillEmployeesScreen(),
            ),
          ),
          GoRoute(
            path: '/grillflow/equipe/:role',
            name: 'grill_category_employees',
            redirect: (context, state) => '/grillflow/equipe',
          ),
          GoRoute(
            path: '/grillflow/financeiro',
            name: 'grill_financeiro',
            pageBuilder: (context, state) => buildGrillPage(
              state: state,
              child: const GrillFinanceScreen(),
            ),
          ),
          GoRoute(
            path: '/grillflow/suporte',
            name: 'grill_suporte',
            pageBuilder: (context, state) => buildGrillPage(
              state: state,
              child: const GrillSupportScreen(),
            ),
          ),
          GoRoute(
            path: '/grillflow/configuracoes',
            name: 'grill_configuracoes',
            pageBuilder: (context, state) => buildGrillPage(
              state: state,
              child: const SettingsScreen(),
            ),
          ),
        ],
      ),
      
      // === ROTAS: SENTINELA GPS ===
      // /guardian-center fica FORA do ShellRoute para funcionar como initialLocation
      GoRoute(
        path: '/guardian-center',
        name: 'guardian_center',
        builder: (context, state) => const FlowBackground(
          child: TrackerSetupGate(
            child: GuardianCommandCenterScreen(),
          ),
        ),
      ),
      GoRoute(
        path: '/guardian-center-test',
        name: 'guardian_center_test',
        builder: (context, state) => const FlowBackground(child: GuardianTestCommandCenterScreen()),
      ),
      GoRoute(
        path: '/guardian-center-teste',
        name: 'guardian_center_teste',
        builder: (context, state) => const FlowBackground(child: GuardianTestCommandCenterScreen()),
      ),
      ShellRoute(
        builder: (context, state, child) {
          return FlowBackground(
            child: TrackerSetupGate(
              child: child,
            ),
          );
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
        builder: (context, state) => const TrackerSetupGate(
          child: GuardianVehiclesScreen(),
        ),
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

      // === NOVO SHELL ADMIN FLOWOS ===
      ShellRoute(
        builder: (context, state, child) {
          return FlowBackground(child: child);
        },
        routes: [
          GoRoute(
            path: '/admin/dashboard',
            name: 'admin_dashboard',
            builder: (context, state) => const FgaCommandCenterScreen(),
          ),
          GoRoute(
            path: '/admin/clients',
            name: 'admin_clients',
            builder: (context, state) => const FlowOSAdminDashboard(),
          ),
          GoRoute(
            path: '/admin/users',
            name: 'admin_users',
            builder: (context, state) => const FlowOSProductUsersScreen(
              productId: 'all',
              productData: {
                'name': 'FlowOS',
                'color': Color(0xFFA855F7),
                'icon': Icons.people_alt_rounded,
              },
            ),
          ),
          GoRoute(
            path: '/admin/client_details',
            name: 'admin_client_details',
            builder: (context, state) {
              final clientData = state.extra as Map<String, dynamic>? ?? {};
              return FlowOSClientDetailsScreen(clientData: clientData);
            },
          ),
          GoRoute(
            path: '/admin/new_client',
            name: 'admin_new_client',
            builder: (context, state) => const FlowOSNewClientScreen(),
          ),
          GoRoute(
            path: '/admin/products',
            name: 'admin_products',
            builder: (context, state) => const FlowOSProductsScreen(),
          ),
          GoRoute(
            path: '/admin/products/:id',
            name: 'admin_product_details',
            builder: (context, state) {
              final productData = state.extra as Map<String, dynamic>?;
              return FlowOSProductDetailsScreen(productData: productData);
            },
          ),
          GoRoute(
            path: '/admin/products/:id/library',
            name: 'admin_product_library',
            builder: (context, state) {
              final productData = state.extra as Map<String, dynamic>?;
              final productId = state.pathParameters['id'] ?? '';
              return FlowOSImageLibraryScreen(
                productId: productId,
                productData: productData,
              );
            },
          ),
          GoRoute(
            path: '/admin/products/:id/finance',
            name: 'admin_product_finance',
            builder: (context, state) {
              final productData = state.extra as Map<String, dynamic>?;
              final productId = state.pathParameters['id'];
              return FlowOSCostsScreen(
                productId: productId,
                productName: productData?['name'],
                productData: productData,
              );
            },
          ),
          GoRoute(
            path: '/admin/products/:id/tasks/new',
            name: 'admin_product_new_task',
            builder: (context, state) {
              final productData = state.extra as Map<String, dynamic>?;
              final productId = state.pathParameters['id'] ?? '';
              return FlowOSCreateTaskScreen(
                productId: productId,
                productData: productData,
              );
            },
          ),
          GoRoute(
            path: '/admin/products/:id/branding',
            name: 'admin_product_branding',
            builder: (context, state) {
              final productData = state.extra as Map<String, dynamic>?;
              final productId = state.pathParameters['id'] ?? '';
              return FlowOSCustomizeBrandScreen(
                productId: productId,
                productData: productData,
              );
            },
          ),
          GoRoute(
            path: '/admin/products/:id/finance-pricing',
            name: 'admin_product_finance_pricing',
            builder: (context, state) {
              final productData = state.extra as Map<String, dynamic>?;
              final productId = state.pathParameters['id'] ?? '';
              return FlowOSProductFinancePricingScreen(
                productId: productId,
                productData: productData,
              );
            },
          ),
          GoRoute(
            path: '/admin/products/:id/pricing-calculator',
            name: 'admin_product_pricing_calculator',
            builder: (context, state) {
              final productData = state.extra as Map<String, dynamic>?;
              final productId = state.pathParameters['id'] ?? '';
              return FlowOSPricingCalculatorScreen(
                productId: productId,
                productData: productData,
              );
            },
          ),
          GoRoute(
            path: '/admin/products/:id/tasks',
            name: 'admin_product_tasks',
            builder: (context, state) {
              final productData = state.extra as Map<String, dynamic>?;
              final productId = state.pathParameters['id'] ?? '';
              return FlowOSProductTasksScreen(
                productId: productId,
                productData: productData,
              );
            },
          ),
          GoRoute(
            path: '/admin/products/:id/test-environment',
            name: 'admin_product_test_environment',
            builder: (context, state) {
              final productData = state.extra as Map<String, dynamic>?;
              final productId = state.pathParameters['id'] ?? '';
              return FlowOSProductTestEnvironmentScreen(
                productId: productId,
                productData: productData,
              );
            },
          ),
          GoRoute(
            path: '/admin/products/:id/error-logs',
            name: 'admin_product_error_logs',
            builder: (context, state) {
              final productData = state.extra as Map<String, dynamic>?;
              final productId = state.pathParameters['id'] ?? '';
              return FlowOSFitflowErrorLogsScreen(
                productId: productId,
                productData: productData,
              );
            },
          ),
          GoRoute(
            path: '/admin/products/:id/app-clients',
            name: 'admin_product_app_clients',
            builder: (context, state) {
              final productData = state.extra as Map<String, dynamic>?;
              final productId = state.pathParameters['id'] ?? '';
              return FlowOSFitflowAppClientsScreen(
                productId: productId,
                productData: productData,
              );
            },
          ),
          GoRoute(
            path: '/admin/products/:id/cts',
            name: 'admin_product_cts',
            builder: (context, state) {
              final productData = state.extra as Map<String, dynamic>?;
              final productId = state.pathParameters['id'] ?? '';
              return FlowOSFitflowCtsScreen(
                productId: productId,
                productData: productData,
              );
            },
            routes: [
              GoRoute(
                path: 'new',
                name: 'admin_product_ct_new',
                builder: (context, state) {
                  final productData = state.extra as Map<String, dynamic>?;
                  final productId = state.pathParameters['id'] ?? '';
                  return FlowOSFitflowNewCtWizardScreen(
                    productId: productId,
                    productData: productData,
                  );
                },
              ),
              GoRoute(
                path: ':orgId',
                name: 'admin_product_ct_detail',
                builder: (context, state) {
                  final productData = state.extra as Map<String, dynamic>?;
                  final productId = state.pathParameters['id'] ?? '';
                  final orgId = state.pathParameters['orgId'] ?? '';
                  return FlowOSFitflowCtDetailScreen(
                    productId: productId,
                    organizationId: orgId,
                    productData: productData,
                  );
                },
              ),
            ],
          ),
          GoRoute(
            path: '/admin/products/:id/error-logs/:logId',
            name: 'admin_product_error_log_detail',
            builder: (context, state) {
              final productData = state.extra as Map<String, dynamic>?;
              final productId = state.pathParameters['id'] ?? '';
              final logId = state.pathParameters['logId'] ?? '';
              return FlowOSFitflowErrorLogDetailScreen(
                productId: productId,
                logId: logId,
                productData: productData,
              );
            },
          ),
          GoRoute(
            path: '/admin/fga-permissions',
            name: 'admin_fga_permissions',
            builder: (context, state) {
              return const FgaPermissionsManagementScreen();
            },
          ),
          GoRoute(
            path: '/admin/products/:id/users',
            name: 'admin_product_users',
            builder: (context, state) {
              final productData = state.extra as Map<String, dynamic>?;
              final productId = state.pathParameters['id'] ?? '';
              if (productId == 'fitflow') {
                return FlowOSFitflowCtsScreen(
                  productId: productId,
                  productData: productData,
                );
              }
              return FlowOSProductUsersScreen(
                productId: productId,
                productData: productData,
              );
            },
          ),
          GoRoute(
            path: '/admin/products/:id/users/new',
            name: 'admin_product_user_create',
            builder: (context, state) {
              final productId = state.pathParameters['id'] ?? '';
              return FlowOSProductUserCreateScreen(
                productId: productId,
              );
            },
          ),
          GoRoute(
            path: '/admin/products/:id/users/:userId',
            name: 'admin_product_user_detail',
            builder: (context, state) {
              final productId = state.pathParameters['id'] ?? '';
              final userId = state.pathParameters['userId'] ?? '';
              final userMap = state.extra as Map<String, dynamic>?;
              return FlowOSProductUserDetailScreen(
                productId: productId,
                userId: int.tryParse(userId) ?? 0,
                userData: userMap,
              );
            },
          ),
          GoRoute(
            path: '/admin/products/:id/users/:userId/edit',
            name: 'admin_product_user_edit',
            builder: (context, state) {
              final productId = state.pathParameters['id'] ?? '';
              final userMap = state.extra as Map<String, dynamic>;
              return FlowOSProductUserEditScreen(
                productId: productId,
                userData: userMap,
              );
            },
          ),

          GoRoute(
            path: '/admin/trackers',
            name: 'admin_trackers',
            builder: (context, state) => const GuardianAdminDashboard(initialTab: 0),
          ),
          GoRoute(
            path: '/admin/trackers/new',
            name: 'admin_trackers_new',
            builder: (context, state) => const GuardianAddTrackerScreen(),
          ),
          GoRoute(
            path: '/admin/trackers/:id',
            name: 'admin_tracker_details',
            builder: (context, state) {
              final id = state.pathParameters['id'] ?? '';
              final extra = state.extra as Map<String, dynamic>?;
              return GuardianTrackerDetailsScreen(
                trackerId: id,
                initialTrackerData: extra,
              );
            },
          ),
          GoRoute(
            path: '/admin/trackers/:id/edit',
            name: 'admin_tracker_edit',
            builder: (context, state) {
              final tracker = state.extra as Map<String, dynamic>? ?? {};
              return GuardianEditTrackerScreen(tracker: tracker);
            },
          ),
          GoRoute(
            path: '/admin/map',
            name: 'admin_map',
            builder: (context, state) => const MapScreen(),
          ),
          GoRoute(
            path: '/admin/kanban',
            name: 'admin_kanban',
            builder: (context, state) => const FlowOSKanbanScreen(),
          ),
          GoRoute(
            path: '/admin/tasks/week',
            name: 'admin_tasks_week',
            builder: (context, state) => const FlowOSTasksWeekDashboardScreen(),
          ),
          GoRoute(
            path: '/admin/tasks/pomodoro',
            name: 'admin_tasks_pomodoro',
            builder: (context, state) {
              final extra = state.extra is Map
                  ? Map<String, dynamic>.from(state.extra as Map)
                  : null;
              return FlowOSPomodoroScreen(
                addTaskId: extra?['taskId']?.toString() ?? state.uri.queryParameters['taskId'],
                addTaskTitle: extra?['taskTitle']?.toString() ?? state.uri.queryParameters['title'],
                autoStart: extra?['autoStart'] == true ||
                    state.uri.queryParameters['autoStart'] == '1',
              );
            },
          ),
          GoRoute(
            path: '/admin/tasks/:taskId',
            name: 'admin_task_details',
            builder: (context, state) {
              final taskId = state.pathParameters['taskId'] ?? '';
              final initial = state.extra is Map
                  ? Map<String, dynamic>.from(state.extra as Map)
                  : null;
              return FlowOSTaskDetailsScreen(
                taskId: taskId,
                initialTask: initial,
              );
            },
          ),
          GoRoute(
            path: '/admin/costs',
            name: 'admin_costs',
            builder: (context, state) => const FlowOSCostsScreen(),
          ),
          GoRoute(
            path: '/admin/vps',
            name: 'admin_vps',
            builder: (context, state) => const FlowOSVPSMonitorScreen(),
          ),
          GoRoute(
            path: '/admin/settings',
            name: 'admin_settings',
            builder: (context, state) => const SettingsScreen(),
          ),
          GoRoute(
            path: '/admin/planning',
            name: 'admin_planning',
            builder: (context, state) => const PlanningScreen(),
          ),
          GoRoute(
            path: '/admin/marketing',
            name: 'admin_marketing',
            builder: (context, state) => const FgaMarketingScreen(),
          ),
          GoRoute(
            path: '/admin/social',
            name: 'admin_social',
            builder: (context, state) => const FgaSocialProfilesScreen(),
          ),
          GoRoute(
            path: '/admin/sites',
            name: 'admin_sites',
            builder: (context, state) => const FgaSitesPlaybookScreen(),
          ),
          GoRoute(
            path: '/admin/social/:profileId',
            name: 'admin_social_profile',
            builder: (context, state) {
              final profileId = state.pathParameters['profileId'] ?? '';
              return FgaSocialProfileDetailScreen(profileId: profileId);
            },
          ),
          GoRoute(
            path: '/admin/marketing/images',
            name: 'admin_marketing_images',
            builder: (context, state) => const FgaMarketingImagesScreen(),
          ),
          GoRoute(
            path: '/admin/leads',
            name: 'admin_leads',
            builder: (context, state) => const FgaLeadsScreen(),
          ),
          GoRoute(
            path: '/admin/leads/search',
            name: 'admin_leads_search',
            builder: (context, state) => const FgaLeadsSearchScreen(),
          ),
          GoRoute(
            path: '/admin/planning/culture',
            name: 'admin_planning_culture',
            builder: (context, state) => const PlanningCultureScreen(),
          ),
          GoRoute(
            path: '/admin/planning/objective/:id',
            name: 'admin_planning_objective',
            builder: (context, state) {
              final id = state.pathParameters['id']!;
              return PlanningObjectiveDetailsScreen(objectiveId: id);
            },
          ),
          GoRoute(
            path: '/admin/planning/group/:id',
            name: 'admin_planning_group',
            builder: (context, state) {
              final id = state.pathParameters['id']!;
              return PlanningGroupDetailsScreen(groupId: id);
            },
          ),
          GoRoute(
            path: '/admin/planning/trimestral',
            name: 'admin_planning_trimestral',
            builder: (context, state) => const PlanningTrimestralLandingScreen(),
          ),
          GoRoute(
            path: '/admin/planning/trimestral/okrs',
            name: 'admin_planning_trimestral_okrs',
            builder: (context, state) => const PlanningCycleDetailsScreen(cycleId: 'trimestral'),
          ),
          GoRoute(
            path: '/admin/planning/trimestral/projects',
            name: 'admin_planning_trimestral_projects',
            builder: (context, state) => const PlanningTrimestralProjectsScreen(),
          ),
          GoRoute(
            path: '/admin/planning/:cycle',
            name: 'admin_planning_cycle',
            builder: (context, state) {
              final cycle = state.pathParameters['cycle'] ?? 'estrategico';
              return PlanningCycleDetailsScreen(cycleId: cycle);
            },
          ),
        ],
      ),
    ],
  );
});

