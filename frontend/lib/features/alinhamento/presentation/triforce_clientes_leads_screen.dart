import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'aln_page_widgets.dart';
import 'clientes_unificados_view.dart';
import 'triforce_growth_restaurante_client_detail_screen.dart' show growthRestauranteClientePath;

const kClientesLeadsRoute = '/alinhamento/operacao/clientes';

/// Rota da tela de clientes (sempre a carteira unificada).
String clientesLeadsPath() => kClientesLeadsRoute;

/// Triforce › Operação › Clientes.
///
/// Só lista os clientes de todas as infraestruturas (ImobGrowth e Growth Restaurante),
/// numa carteira unificada, sem filtros nem cabeçalho.
class TriforceClientesLeadsScreen extends StatelessWidget {
  const TriforceClientesLeadsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // O TRI é o único caminho para cadastrar clientes: o assistente fica disponível nesta página.
    return AlnScaffold(
      navIndex: AlnBottomNav.operacao,
      body: ClientesUnificadosView(
        key: const ValueKey('clientes-todas'),
        onManageImob: (id) => context.go('/alinhamento/operacao/infra-ia/imobgrowth/clientes/$id'),
        onManageGrill: (slug) => context.go(growthRestauranteClientePath(slug)),
      ),
    );
  }
}
