import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../theme/flow_background.dart';
import '../../features/settings/presentation/settings_screen.dart';
import '../../features/tracking/presentation/map_screen.dart';
import '../../features/tracking/presentation/guardian_admin_dashboard.dart';
import '../../features/tracking/presentation/guardian_add_tracker_screen.dart';
import '../../features/tracking/presentation/guardian_edit_tracker_screen.dart';
import '../../features/tracking/presentation/guardian_tracker_details_screen.dart';
import '../../features/dashboard/presentation/flowos_admin_dashboard.dart';
import '../../features/dashboard/presentation/fga_command_center_screen.dart';
import '../../features/dashboard/presentation/flowos_client_details_screen.dart';
import '../../features/dashboard/presentation/flowos_new_client_screen.dart';
import '../../features/planning/presentation/planning_screen.dart';
import '../../features/planning/presentation/planning_cycle_details_screen.dart';
import '../../features/planning/presentation/planning_culture_screen.dart';
import '../../features/dashboard/presentation/flowos_kanban_screen.dart';
import '../../features/dashboard/presentation/flowos_mindmaps_screen.dart';
import '../../features/dashboard/presentation/flowos_mindmap_editor_screen.dart';
import '../../features/dashboard/presentation/flowos_task_details_screen.dart';
import '../../features/dashboard/presentation/flowos_tasks_week_dashboard_screen.dart';
import '../../features/dashboard/presentation/flowos_pomodoro_screen.dart';
import '../../features/dashboard/presentation/flowos_costs_screen.dart';
import '../../features/dashboard/presentation/fga_financeiro_screen.dart';
import '../../features/dashboard/presentation/flowos_products_screen.dart';
import '../../features/dashboard/presentation/flowos_product_details_screen.dart';
import '../../features/dashboard/presentation/flowos_product_form_screen.dart';
import '../../features/dashboard/presentation/flowos_create_task_screen.dart';
import '../../features/dashboard/presentation/flowos_customize_brand_screen.dart';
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
import '../../features/planning/presentation/planning_objective_details_screen.dart';
import '../../features/planning/presentation/planning_trimestral_landing_screen.dart';
import '../../features/planning/presentation/planning_trimestral_projects_screen.dart';
import '../../features/planning/presentation/planning_group_details_screen.dart';
import '../../features/marketing/presentation/fga_marketing_screen.dart';
import '../../features/marketing/presentation/fga_marketing_links_screen.dart';
import '../../features/marketing/presentation/fga_marketing_images_screen.dart';
import '../../features/leads/presentation/fga_leads_screen.dart';
import '../../features/leads/presentation/fga_leads_search_screen.dart';
import '../../features/social/presentation/fga_social_profiles_screen.dart';
import '../../features/social/presentation/fga_social_profile_detail_screen.dart';
import '../../features/sites/presentation/fga_sites_playbook_screen.dart';
import '../../features/sites/presentation/fga_sites_abordagem_screen.dart';

List<RouteBase> buildAdminRoutes() => [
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
        path: '/admin/products/new',
        name: 'admin_product_new',
        builder: (context, state) => const FlowOSProductFormScreen(),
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
        path: '/admin/products/:id/edit',
        name: 'admin_product_edit',
        builder: (context, state) {
          final productData = state.extra as Map<String, dynamic>?;
          return FlowOSProductFormScreen(product: productData);
        },
      ),
      GoRoute(
        path: '/admin/products/:id/library',
        name: 'admin_product_library',
        redirect: (context, state) =>
            '/alinhamento/operacao/plataformas/agenda/biblioteca-imagens',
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
        redirect: (context, state) {
          final id = state.pathParameters['id'] ?? 'agenda';
          final platform = id == 'guardian'
              ? 'sentinela'
              : (id == 'fitflow' ? 'fitflow' : 'agenda');
          return '/alinhamento/operacao/plataformas/$platform/financas';
        },
      ),
      GoRoute(
        path: '/admin/products/:id/pricing-calculator',
        name: 'admin_product_pricing_calculator',
        redirect: (context, state) {
          final id = state.pathParameters['id'] ?? 'agenda';
          final platform = id == 'guardian'
              ? 'sentinela'
              : (id == 'fitflow' ? 'fitflow' : 'agenda');
          return '/alinhamento/operacao/plataformas/$platform/simulador-contrato';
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
          return FlowOSProductUserCreateScreen(productId: productId);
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
        builder: (context, state) =>
            const GuardianAdminDashboard(initialTab: 0),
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
        path: '/admin/mindmaps',
        name: 'admin_mindmaps',
        builder: (context, state) => const FlowOSMindMapsScreen(),
      ),
      GoRoute(
        path: '/admin/mindmaps/:mapId',
        name: 'admin_mindmap_editor',
        builder: (context, state) {
          final mapId = state.pathParameters['mapId'] ?? '';
          final initial = state.extra is Map
              ? Map<String, dynamic>.from(state.extra as Map)
              : null;
          return FlowOSMindMapEditorScreen(mapId: mapId, initialMap: initial);
        },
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
            addTaskId:
                extra?['taskId']?.toString() ??
                state.uri.queryParameters['taskId'],
            addTaskTitle:
                extra?['taskTitle']?.toString() ??
                state.uri.queryParameters['title'],
            autoStart:
                extra?['autoStart'] == true ||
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
          return FlowOSTaskDetailsScreen(taskId: taskId, initialTask: initial);
        },
      ),
      GoRoute(
        path: '/admin/costs',
        name: 'admin_costs',
        builder: (context, state) => const FlowOSCostsScreen(),
      ),
      GoRoute(
        path: '/admin/financeiro',
        name: 'admin_financeiro',
        builder: (context, state) => const FgaFinanceiroScreen(),
      ),
      GoRoute(
        path: '/admin/vps',
        name: 'admin_vps',
        redirect: (context, state) => '/alinhamento/operacao/vps',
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
        path: '/admin/sites/abordagem',
        name: 'admin_sites_abordagem',
        builder: (context, state) {
          final lead = state.extra;
          return FgaSitesAbordagemScreen(
            initialLead: lead is Map<String, dynamic> ? lead : null,
          );
        },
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
        path: '/admin/marketing/links',
        name: 'admin_marketing_links',
        builder: (context, state) => const FgaMarketingLinksScreen(),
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
        builder: (context, state) =>
            const PlanningCycleDetailsScreen(cycleId: 'trimestral'),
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
];
