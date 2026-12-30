import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../features/grillflow/core/grill_access.dart';
import '../../features/grillflow/presentation/grill_add_order_screen.dart';
import '../../features/grillflow/presentation/grill_cashier_dashboard.dart';
import '../../features/grillflow/presentation/grill_mesa_details_screen.dart';
import '../../features/grillflow/presentation/grill_sync_conflicts_screen.dart';
import '../../features/grillflow/presentation/grill_use_pdv_screen.dart';
import 'route_pages.dart';

/// O app é só do garçom; gestão fica no painel web e caixa no PDV Windows.
List<RouteBase> buildGrillflowRoutes() => [
  // === ROTAS: GRILL FLOW ===
  ShellRoute(
    builder: (context, state, child) =>
        Scaffold(backgroundColor: const Color(0xFF000000), body: child),
    routes: [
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
        path: '/grillflow/sync-conflicts',
        name: 'grill_sync_conflicts',
        pageBuilder: (context, state) => buildGrillPage(
          state: state,
          child: const GrillSyncConflictsScreen(),
        ),
      ),
      GoRoute(
        path: grillUsePdvRoute,
        name: 'grill_use_pdv',
        pageBuilder: (context, state) =>
            buildGrillPage(state: state, child: const GrillUsePdvScreen()),
      ),
    ],
  ),
];
