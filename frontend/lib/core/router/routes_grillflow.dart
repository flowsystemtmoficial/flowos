import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../features/grillflow/presentation/grill_command_center_screen.dart';
import '../../features/grillflow/presentation/grillflow_plans_screen.dart';
import '../../features/grillflow/presentation/grill_menu_screen.dart';
import '../../features/grillflow/presentation/grill_manage_categories_screen.dart';
import '../../features/grillflow/presentation/grill_finance_screen.dart';
import '../../features/grillflow/presentation/grill_monthly_result_screen.dart';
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
import 'route_pages.dart';

List<RouteBase> buildGrillflowRoutes() => [
  // === ROTAS: GRILL FLOW ===
  ShellRoute(
    builder: (context, state, child) =>
        Scaffold(backgroundColor: const Color(0xFF000000), body: child),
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
        pageBuilder: (context, state) =>
            buildGrillPage(state: state, child: const GrillflowPlansScreen()),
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
              final numero =
                  int.tryParse(state.pathParameters['numero'] ?? '') ?? 0;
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
                  final numero =
                      int.tryParse(state.pathParameters['numero'] ?? '') ?? 0;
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
        pageBuilder: (context, state) =>
            buildGrillPage(state: state, child: const GrillDeliveryScreen()),
      ),
      GoRoute(
        path: '/grillflow/retaguarda',
        name: 'grill_retaguarda',
        pageBuilder: (context, state) =>
            buildGrillPage(state: state, child: const GrillBackofficeScreen()),
      ),
      GoRoute(
        path: '/grillflow/fiado',
        name: 'grill_fiado',
        pageBuilder: (context, state) =>
            buildGrillPage(state: state, child: const GrillFiadoScreen()),
      ),
      GoRoute(
        path: '/grillflow/estoque',
        name: 'grill_estoque',
        pageBuilder: (context, state) =>
            buildGrillPage(state: state, child: const GrillStockScreen()),
      ),
      GoRoute(
        path: '/grillflow/resultado',
        name: 'grill_monthly_result',
        pageBuilder: (context, state) =>
            buildGrillPage(state: state, child: const GrillMonthlyResultScreen()),
      ),
      GoRoute(
        path: '/grillflow/relatorio/:type',
        name: 'grill_report_detail',
        pageBuilder: (context, state) {
          final type = state.pathParameters['type']!;
          final title =
              state.uri.queryParameters['title'] ??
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
          return buildGrillPage(state: state, child: const GrillCaixaScreen());
        },
      ),
      GoRoute(
        path: '/grillflow/cardapio',
        name: 'grill_menu',
        pageBuilder: (context, state) =>
            buildGrillPage(state: state, child: const GrillMenuScreen()),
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
        pageBuilder: (context, state) =>
            buildGrillPage(state: state, child: const GrillItemLibraryScreen()),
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
        pageBuilder: (context, state) =>
            buildGrillPage(state: state, child: const GrillAddItemScreen()),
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
        pageBuilder: (context, state) =>
            buildGrillPage(state: state, child: const GrillAddEmployeeScreen()),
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
        pageBuilder: (context, state) =>
            buildGrillPage(state: state, child: const GrillEmployeesScreen()),
      ),
      GoRoute(
        path: '/grillflow/equipe/:role',
        name: 'grill_category_employees',
        redirect: (context, state) => '/grillflow/equipe',
      ),
      GoRoute(
        path: '/grillflow/financeiro',
        name: 'grill_financeiro',
        pageBuilder: (context, state) =>
            buildGrillPage(state: state, child: const GrillFinanceScreen()),
      ),
      GoRoute(
        path: '/grillflow/suporte',
        name: 'grill_suporte',
        pageBuilder: (context, state) =>
            buildGrillPage(state: state, child: const GrillSupportScreen()),
      ),
      GoRoute(
        path: '/grillflow/configuracoes',
        name: 'grill_configuracoes',
        pageBuilder: (context, state) =>
            buildGrillPage(state: state, child: const SettingsScreen()),
      ),
    ],
  ),
];
