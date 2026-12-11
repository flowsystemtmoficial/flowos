import 'package:go_router/go_router.dart';
import '../../features/alinhamento/presentation/assistente_bot.dart';
import '../../features/financeiro/presentation/saidas_screen.dart';
import '../../features/financeiro/presentation/saida_form_screen.dart';
import '../../features/financeiro/presentation/saida_detail_screen.dart';

List<RouteBase> buildFinanceiroRoutes() => [
  // === ROTAS: FINANCEIRO APP ===
  GoRoute(
    path: '/financeiro/saidas',
    name: 'financeiro_saidas',
    builder: (context, state) => const SaidasScreen(),
  ),
  GoRoute(
    path: '/financeiro/saidas/nova',
    name: 'financeiro_saida_nova',
    builder: (context, state) => const AssistenteRedirectScreen(fluxo: 'saida'),
  ),
  GoRoute(
    path: '/financeiro/entradas/nova',
    name: 'financeiro_entrada_nova',
    builder: (context, state) =>
        const AssistenteRedirectScreen(fluxo: 'entrada'),
  ),
  GoRoute(
    path: '/financeiro/saidas/:id/editar',
    name: 'financeiro_saida_editar',
    builder: (context, state) =>
        SaidaFormScreen(saidaId: state.pathParameters['id']!),
  ),
  GoRoute(
    path: '/financeiro/saidas/:id',
    name: 'financeiro_saida_detalhe',
    builder: (context, state) =>
        SaidaDetailScreen(saidaId: state.pathParameters['id']!),
  ),
];
