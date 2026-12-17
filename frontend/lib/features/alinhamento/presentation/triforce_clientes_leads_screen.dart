import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:flow_os/features/grillflow/data/grill_restaurants.dart';
import 'package:flow_os/features/imobgrowth/data/imobgrowth_repository.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';
import 'business_leads_screen.dart';
import 'clientes_unificados_view.dart';
import 'infra_grill_clients_screen.dart';
import 'infra_workspace_config.dart';
import 'triforce_imobgrowth_clients_screen.dart';
import 'triforce_platform_users_screen.dart';

const kClientesLeadsRoute = '/alinhamento/operacao/clientes';

/// Rota da página unificada. [aba]: `clientes` | `usuarios` | `leads`.
/// [infra]: `todas` | `imobgrowth` | `growth-restaurante`. [org]: slug do cliente para filtrar os usuários.
String clientesLeadsPath({String aba = 'clientes', String infra = 'todas', String? org}) {
  final q = <String, String>{
    if (aba != 'clientes') 'aba': aba,
    if (infra != 'todas') 'infra': infra,
    if (org != null && org.isNotEmpty) 'org': org,
  };
  return Uri(path: kClientesLeadsRoute, queryParameters: q.isEmpty ? null : q).toString();
}

/// Triforce › Operação › Clientes & Leads.
///
/// Uma só página para as duas infraestruturas (ImobGrowth e Growth Restaurante):
/// - **Clientes**: visão unificada da carteira (ou só uma infra, com a tela completa dela);
/// - **Usuários**: contas de acesso de cada infra, com criar, ativar/bloquear e filtro por cliente;
/// - **Leads & Diagnósticos**.
/// Estado na URL: `?aba=...&infra=...&org=...`.
class TriforceClientesLeadsScreen extends ConsumerWidget {
  final String aba; // 'clientes' | 'usuarios' | 'leads'
  final String infra; // 'todas' | kInfraImob | kInfraGrill
  final String? org;
  const TriforceClientesLeadsScreen({super.key, this.aba = 'clientes', this.infra = 'todas', this.org});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final leads = aba == 'leads';
    final usuarios = aba == 'usuarios';
    // Usuários é sempre de uma infra: "todas" cai no Growth Restaurante.
    final infraAtiva = usuarios && infra == 'todas' ? kInfraGrill : infra;
    final nImob = ref.watch(imobAdminTenantsProvider).valueOrNull?.length;
    final nGrill = ref.watch(grillOperationProvider).valueOrNull?.summary.total;

    void ir({String? novaAba, String? novaInfra, String? novoOrg}) => context.go(clientesLeadsPath(
          aba: novaAba ?? aba,
          infra: novaInfra ?? infraAtiva,
          org: novoOrg,
        ));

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
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text('Clientes & Leads', style: alnText(18, weight: FontWeight.w900)),
                    const SizedBox(width: 12),
                    _Aba(
                      label: 'Clientes',
                      icon: Icons.people_outline_rounded,
                      selecionada: !leads && !usuarios,
                      onTap: () => ir(novaAba: 'clientes'),
                    ),
                    _Aba(
                      label: 'Usuários',
                      icon: Icons.manage_accounts_rounded,
                      selecionada: usuarios,
                      onTap: () => ir(novaAba: 'usuarios'),
                    ),
                    _Aba(
                      label: 'Leads & Diagnósticos',
                      icon: Icons.person_pin_circle_rounded,
                      selecionada: leads,
                      onTap: () => ir(novaAba: 'leads'),
                    ),
                  ],
                ),
                if (!leads) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Novos clientes entram só pelo TRI: "cadastrar cliente imob" ou "cadastrar restaurante".',
                    style: alnText(12, color: kAlnTextSec),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (!usuarios)
                        _InfraChip(
                          label: 'Todas as infras',
                          icon: Icons.hub_rounded,
                          cor: const Color(0xFF00E5FF),
                          contagem: nImob == null && nGrill == null ? null : (nImob ?? 0) + (nGrill ?? 0),
                          selecionada: infraAtiva == 'todas',
                          onTap: () => ir(novaInfra: 'todas'),
                        ),
                      _InfraChip(
                        label: infraDisplayName(ref, InfraWorkspaceConfig.imobgrowth),
                        icon: Icons.real_estate_agent_rounded,
                        cor: kImobCor,
                        contagem: nImob,
                        selecionada: infraAtiva == kInfraImob,
                        onTap: () => ir(novaInfra: kInfraImob),
                      ),
                      _InfraChip(
                        label: infraDisplayName(ref, InfraWorkspaceConfig.growthRestaurante),
                        icon: Icons.restaurant_rounded,
                        cor: kGrillCor,
                        contagem: nGrill,
                        selecionada: infraAtiva == kInfraGrill,
                        onTap: () => ir(novaInfra: kInfraGrill),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          Expanded(child: _corpo(context, leads: leads, usuarios: usuarios, infraAtiva: infraAtiva)),
        ],
      ),
    );
  }

  Widget _corpo(BuildContext context, {required bool leads, required bool usuarios, required String infraAtiva}) {
    if (leads) return const BusinessLeadsScreen();

    String ir(String aba, String infra, [String? org]) => clientesLeadsPath(aba: aba, infra: infra, org: org);

    if (usuarios) {
      return TriforcePlatformUsersScreen(
        key: ValueKey('usuarios-$infraAtiva-${org ?? ''}'),
        platformSlug: infraAtiva == kInfraImob ? 'imobgrowth' : 'grillflow',
        embedded: true,
        initialOrgSlug: org,
      );
    }

    return switch (infraAtiva) {
      kInfraImob => const TriforceImobGrowthClientsScreen(key: ValueKey('clientes-imob'), embedded: true),
      kInfraGrill => InfraWorkspaceScope(
          config: InfraWorkspaceConfig.growthRestaurante,
          child: InfraGrillClientsScreen(
            key: const ValueKey('clientes-grill'),
            embedded: true,
            onOpenUsers: (slug) => context.go(ir('usuarios', kInfraGrill, slug)),
          ),
        ),
      _ => ClientesUnificadosView(
          key: const ValueKey('clientes-todas'),
          onOpenUsers: (infra, slug) => context.go(ir('usuarios', infra, slug)),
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

class _Aba extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selecionada;
  final VoidCallback onTap;
  const _Aba({
    required this.label,
    required this.icon,
    required this.selecionada,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    const cor = Color(0xFF00E5FF);
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selecionada ? cor.withValues(alpha: 0.15) : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: selecionada ? cor : Colors.white12),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 16, color: selecionada ? cor : kAlnTextSec),
          const SizedBox(width: 6),
          Text(
            label,
            style: alnText(13,
                weight: FontWeight.w700, color: selecionada ? cor : kAlnTextSec),
          ),
        ]),
      ),
    );
  }
}
