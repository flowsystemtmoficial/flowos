import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:flow_os/features/grillflow/data/grill_restaurants.dart';
import 'package:flow_os/features/imobgrowth/data/imobgrowth_repository.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';
import 'clientes_unificados_view.dart';
import 'infra_grill_clients_screen.dart';
import 'infra_workspace_config.dart';
import 'triforce_imobgrowth_clients_screen.dart';

const kClientesLeadsRoute = '/alinhamento/operacao/clientes';

/// Rota da tela de clientes. [infra]: `todas` | `imobgrowth` | `growth-restaurante`.
String clientesLeadsPath({String infra = 'todas'}) {
  return Uri(
    path: kClientesLeadsRoute,
    queryParameters: infra == 'todas' ? null : {'infra': infra},
  ).toString();
}

/// Triforce › Operação › Clientes.
///
/// Só lista os clientes das duas infraestruturas (ImobGrowth e Growth Restaurante):
/// a carteira unificada ou, filtrando por infra, a tela completa dela.
/// Estado na URL: `?infra=...`.
class TriforceClientesLeadsScreen extends ConsumerWidget {
  final String infra; // 'todas' | kInfraImob | kInfraGrill
  const TriforceClientesLeadsScreen({super.key, this.infra = 'todas'});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nImob = ref.watch(imobAdminTenantsProvider).valueOrNull?.length;
    final nGrill = ref.watch(grillOperationProvider).valueOrNull?.summary.total;

    void ir(String novaInfra) => context.go(clientesLeadsPath(infra: novaInfra));

    return AlnScaffold(
      navIndex: AlnBottomNav.operacao,
      // O TRI é o único caminho para cadastrar clientes: o assistente fica disponível nesta página.
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
            decoration: const BoxDecoration(
              color: kAlnSurface,
              border: Border(bottom: BorderSide(color: kAlnBorder)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Novos clientes entram só pelo TRI: "cadastrar cliente imob" ou "cadastrar restaurante".',
                  style: alnText(12, color: kAlnTextSec),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _InfraChip(
                      label: 'Todas as infras',
                      icon: Icons.hub_rounded,
                      cor: const Color(0xFF00E5FF),
                      contagem: nImob == null && nGrill == null ? null : (nImob ?? 0) + (nGrill ?? 0),
                      selecionada: infra == 'todas',
                      onTap: () => ir('todas'),
                    ),
                    _InfraChip(
                      label: infraDisplayName(ref, InfraWorkspaceConfig.imobgrowth),
                      icon: Icons.real_estate_agent_rounded,
                      cor: kImobCor,
                      contagem: nImob,
                      selecionada: infra == kInfraImob,
                      onTap: () => ir(kInfraImob),
                    ),
                    _InfraChip(
                      label: infraDisplayName(ref, InfraWorkspaceConfig.growthRestaurante),
                      icon: Icons.restaurant_rounded,
                      cor: kGrillCor,
                      contagem: nGrill,
                      selecionada: infra == kInfraGrill,
                      onTap: () => ir(kInfraGrill),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(child: _corpo(context)),
        ],
      ),
    );
  }

  Widget _corpo(BuildContext context) {
    return switch (infra) {
      kInfraImob => const TriforceImobGrowthClientsScreen(key: ValueKey('clientes-imob'), embedded: true),
      kInfraGrill => InfraWorkspaceScope(
          config: InfraWorkspaceConfig.growthRestaurante,
          child: const InfraGrillClientsScreen(key: ValueKey('clientes-grill'), embedded: true),
        ),
      _ => ClientesUnificadosView(
          key: const ValueKey('clientes-todas'),
          onManageImob: (id) => context.go('/alinhamento/operacao/infra-ia/imobgrowth/clientes/$id'),
        ),
    };
  }
}

class _InfraChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color cor;
  final int? contagem;
  final bool selecionada;
  final VoidCallback onTap;
  const _InfraChip({
    required this.label,
    required this.icon,
    required this.cor,
    required this.contagem,
    required this.selecionada,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: selecionada ? cor.withValues(alpha: 0.16) : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: selecionada ? cor : Colors.white12),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 15, color: selecionada ? cor : kAlnTextSec),
          const SizedBox(width: 6),
          Text(label, style: alnText(12.5, weight: FontWeight.w700, color: selecionada ? cor : kAlnTextSec)),
          if (contagem != null) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(color: cor.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(10)),
              child: Text('$contagem', style: alnText(11, weight: FontWeight.w800, color: cor)),
            ),
          ],
        ]),
      ),
    );
  }
}
