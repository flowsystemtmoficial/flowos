import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_config.dart';
import '../auth/auth_service.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/change_password_screen.dart'; // <--- NEW
import '../../features/onboarding/presentation/onboarding_screen.dart';
import '../../features/appointments/presentation/new_appointment_screen.dart';
import '../../features/appointments/presentation/appointments_screen.dart';
import '../../features/dashboard/presentation/advanced_dashboard_screen.dart';
import '../../features/members/presentation/members_screen.dart';
import '../../features/members/presentation/members_directory_screen.dart';
import '../../features/members/presentation/members_list_screen.dart';
import '../../features/members/presentation/new_member_screen.dart';
import '../../features/members/presentation/new_barber_screen.dart';
import '../../features/members/presentation/new_admin_screen.dart';
import '../../features/services/presentation/services_screen.dart';
import '../../features/services/presentation/new_service_screen.dart';
import '../../features/finance/presentation/finance_screen.dart';
import '../../features/finance/presentation/new_expense_screen.dart';
import '../../features/settings/presentation/profile_screen.dart';
import '../../features/settings/presentation/business_hours_screen.dart';
import '../../core/notifications/notifications_screen.dart';
import '../../features/grillflow/presentation/grill_cashier_dashboard.dart';
import '../../features/grillflow/presentation/restaurant_dashboard_screen.dart';
import '../../features/grillflow/presentation/grill_menu_screen.dart';
import '../../features/grillflow/presentation/grill_manage_categories_screen.dart';
import '../../features/grillflow/presentation/grill_category_items_screen.dart';
import '../../features/grillflow/presentation/grill_reports_screen.dart';
import '../../features/grillflow/presentation/grill_finance_screen.dart';
import '../../features/grillflow/presentation/grill_add_item_screen.dart';
import '../../features/grillflow/presentation/grill_edit_item_screen.dart';
import '../../features/grillflow/presentation/grill_product_details_screen.dart';
import '../../features/grillflow/presentation/grill_employees_screen.dart';
import '../../features/grillflow/presentation/grill_category_employees_screen.dart';
import '../../features/grillflow/presentation/grill_add_employee_screen.dart';
import '../../features/grillflow/presentation/grill_edit_employee_screen.dart';
import '../../features/grillflow/data/models/funcionario_model.dart';
import '../../features/grillflow/presentation/grill_comandas_screen.dart';
import '../../features/grillflow/presentation/grill_caixa_screen.dart';
import '../../core/config/app_config.dart';
import '../../features/settings/presentation/settings_screen.dart';

import 'app_shell.dart';
import 'grillflow_shell.dart';
import 'guardian_shell.dart';
import 'admin_shell.dart';
import '../../features/tracking/presentation/map_screen.dart';
import '../../features/tracking/presentation/guardian_admin_dashboard.dart';
import '../../features/tracking/presentation/admin_system_config_screen.dart';
import '../../features/dashboard/presentation/flowos_admin_dashboard.dart';
import '../../features/dashboard/presentation/flowos_client_details_screen.dart';
import '../../features/dashboard/presentation/flowos_new_client_screen.dart';
import '../../features/dashboard/presentation/flowos_vps_monitor_screen.dart';
import '../../features/dashboard/presentation/flowos_kanban_screen.dart';
import '../../features/dashboard/presentation/flowos_costs_screen.dart';
import '../../features/dashboard/presentation/flowos_products_screen.dart';
import '../../features/dashboard/presentation/flowos_product_details_screen.dart';
import '../../features/tracking/presentation/guardian_history_screen.dart';
import '../../features/tracking/presentation/guardian_billing_screen.dart';
import '../../features/tracking/presentation/guardian_commands_screen.dart';
import '../../features/tracking/presentation/guardian_vehicles_screen.dart';
import '../../features/tracking/presentation/about_app_screen.dart';

// O hasWorkspaceProvider agora reside no clerk_service.dart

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

/// Roteador inteligente que lê o AppConfig para decidir a rota raiz do Flavor
final routerProvider = Provider<GoRouter>((ref) {
  // Agora escuta o status real de autenticação do Clerk!
  final isAuth = ref.watch(authStateProvider);
  final hasWorkspace = ref.watch(hasWorkspaceProvider);
  final needsPasswordChange = ref.watch(needsPasswordChangeProvider);
  final config = ref.watch(appConfigProvider);
  final isRoleAllowed = ref.watch(isRoleAllowedProvider);

  return GoRouter(
    initialLocation: config.initialRoute,
    redirect: (context, state) {
      final isGoingToLogin = state.uri.toString() == '/login';
      final isGoingToOnboarding = state.uri.toString() == '/onboarding';
      final isGoingToChangePassword = state.uri.toString() == '/change-password';

      // 1. Não autenticado → login
      if (!isAuth) {
        return isGoingToLogin ? null : '/login';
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

      final needsWorkspace = config.flavor != Flavor.flowos;

      // 4. Sem workspace configurado
      if (isAuth && !hasWorkspace && needsWorkspace) {
        return isGoingToOnboarding ? null : '/onboarding';
      }

      // 5. Já autenticado e em tela de login/onboarding → redireciona para home
      if (isAuth && (!needsWorkspace || hasWorkspace) && !needsPasswordChange && (isGoingToLogin || isGoingToOnboarding || isGoingToChangePassword)) {
        return config.initialRoute; 
      }

      return null;
    },

    routes: [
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
      
      // === ROTAS: BARBER FLOW ===
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return AppShell(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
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
                path: '/dashboard',
                name: 'dashboard',
                builder: (context, state) => const AdvancedDashboardScreen(),
                routes: [
                  GoRoute(
                    path: 'new',
                    name: 'new_appointment',
                    builder: (context, state) {
                      final retroactive = state.uri.queryParameters['retroactive'] == 'true';
                      return NewAppointmentScreen(isRetroactive: retroactive);
                    }
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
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
                    path: 'services',
                    name: 'services',
                    builder: (context, state) => const ServicesScreen(),
                    routes: [
                      GoRoute(
                        path: 'new',
                        name: 'new_service',
                        builder: (context, state) => const NewServiceScreen(),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/appointments',
                name: 'appointments',
                builder: (context, state) => const AppointmentsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/finance',
                name: 'finance',
                builder: (context, state) => const FinanceScreen(),
                routes: [
                  GoRoute(
                    path: 'expense/new',
                    name: 'new_expense',
                    builder: (context, state) => const NewExpenseScreen(),
                  ),
                ],
              ),
            ],
          ),
        ],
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
          ),
          GoRoute(
            path: 'business_hours',
            name: 'business_hours',
            builder: (context, state) => const BusinessHoursScreen(),
          ),
        ],
      ),
      GoRoute(
        path: '/notifications',
        name: 'notifications',
        builder: (context, state) => const NotificationsScreen(),
      ),

      // === ROTAS: GRILL FLOW ===
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return GrillflowShell(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/grillflow/inicio',
                name: 'grill_inicio',
                builder: (context, state) => const GrillReportsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/grillflow/gerenciar',
                name: 'grill_gerenciar',
                builder: (context, state) => const RestaurantDashboardScreen(),
              ),
              GoRoute(
                path: '/grillflow/mesas',
                name: 'grill_pdv',
                pageBuilder: (context, state) => buildTransparentPage(
                  context: context,
                  state: state,
                  child: const GrillCashierDashboard(),
                ),
              ),
              GoRoute(
                path: '/grillflow/comandas',
                name: 'grill_comandas',
                pageBuilder: (context, state) => buildTransparentPage(
                  context: context,
                  state: state,
                  child: const GrillComandasScreen(),
                ),
              ),
              GoRoute(
                path: '/grillflow/caixa',
                name: 'grillflow_caixa',
                pageBuilder: (context, state) => buildTransparentPage(
                  context: context,
                  state: state,
                  child: const GrillCaixaScreen(),
                ),
              ),
              GoRoute(
                path: '/grillflow/cardapio',
                name: 'grill_menu',
                pageBuilder: (context, state) => buildTransparentPage(
                  context: context,
                  state: state,
                  child: const GrillMenuScreen(),
                ),
              ),
              GoRoute(
                path: '/grillflow/cardapio/itens',
                name: 'grill_manage_items',
                pageBuilder: (context, state) => buildTransparentPage(
                  context: context,
                  state: state,
                  child: const GrillCategoryItemsScreen(
                    category: 'Todos',
                  ),
                ),
              ),
              GoRoute(
                path: '/grillflow/cardapio/categorias',
                name: 'grill_manage_categories',
                pageBuilder: (context, state) => buildTransparentPage(
                  context: context,
                  state: state,
                  child: const GrillManageCategoriesScreen(),
                ),
              ),
              GoRoute(
                path: '/grillflow/novo-item',
                name: 'grill_novo_item',
                pageBuilder: (context, state) => buildTransparentPage(
                  context: context,
                  state: state,
                  child: const GrillAddItemScreen(),
                ),
              ),
              GoRoute(
                path: '/grillflow/editar-item/:id',
                name: 'grill_editar_item',
                pageBuilder: (context, state) {
                  final id = state.pathParameters['id']!;
                  return buildTransparentPage(
                    context: context,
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
                  return buildTransparentPage(
                    context: context,
                    state: state,
                    child: GrillProductDetailsScreen(productId: id),
                  );
                },
              ),
              GoRoute(
                path: '/grillflow/equipe',
                name: 'grill_equipe',
                pageBuilder: (context, state) => buildTransparentPage(
                  context: context,
                  state: state,
                  child: const GrillEmployeesScreen(),
                ),
                routes: [
                  GoRoute(
                    path: 'novo',
                    name: 'grill_novo_funcionario',
                    builder: (context, state) => const GrillAddEmployeeScreen(),
                  ),
                  GoRoute(
                    path: 'editar',
                    name: 'grill_editar_funcionario',
                    builder: (context, state) {
                      final Funcionario func = state.extra as Funcionario;
                      return GrillEditEmployeeScreen(funcionario: func);
                    },
                  ),
                ],
              ),
              GoRoute(
                path: '/grillflow/equipe/:role',
                name: 'grill_category_employees',
                pageBuilder: (context, state) => buildTransparentPage(
                  context: context,
                  state: state,
                  child: GrillCategoryEmployeesScreen(
                    role: state.pathParameters['role'] ?? 'Todos',
                  ),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/grillflow/financeiro',
                name: 'grill_financeiro',
                builder: (context, state) => const GrillFinanceScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/grillflow/configuracoes',
                name: 'grill_configuracoes',
                builder: (context, state) => const SettingsScreen(),
              ),
            ],
          ),
        ],
      ),
      
      // === ROTAS: GUARDIAN TRACKER ===
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return GuardianShell(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/map',
                name: 'tracker_map',
                builder: (context, state) => const MapScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/history',
                name: 'tracker_history',
                builder: (context, state) => const GuardianHistoryScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/billing',
                name: 'tracker_billing',
                builder: (context, state) => const GuardianBillingScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/commands',
                name: 'tracker_commands',
                builder: (context, state) => const GuardianCommandsScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/vehicles',
        name: 'tracker_vehicles',
        builder: (context, state) => const GuardianVehiclesScreen(),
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
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return AdminShell(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/admin/dashboard',
                name: 'admin_dashboard',
                builder: (context, state) => const FlowOSAdminDashboard(),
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
            ],
          ),
          StatefulShellBranch(
            routes: [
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
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/admin/trackers',
                name: 'admin_trackers',
                builder: (context, state) => const GuardianAdminDashboard(initialTab: 0),
              ),
              GoRoute(
                path: '/admin/map',
                name: 'admin_map',
                builder: (context, state) => const MapScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/admin/kanban',
                name: 'admin_kanban',
                builder: (context, state) => const FlowOSKanbanScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/admin/costs',
                name: 'admin_costs',
                builder: (context, state) => const FlowOSCostsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/admin/vps',
                name: 'admin_vps',
                builder: (context, state) => const FlowOSVPSMonitorScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/admin/settings',
                name: 'admin_settings',
                builder: (context, state) => const SettingsScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
});

