import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';
import 'business_leads_screen.dart';
import 'triforce_imobgrowth_clients_screen.dart';

const kClientesLeadsRoute = '/alinhamento/operacao/clientes';

/// Triforce › Operação › Clientes & Leads.
///
/// Junta o antigo "Leads & Diagnósticos" com o "Clientes" do ImobGrowth numa
/// só tela, com duas abas. A aba ativa vem de `?aba=leads|clientes`.
class TriforceClientesLeadsScreen extends StatelessWidget {
  final String aba; // 'clientes' | 'leads'
  const TriforceClientesLeadsScreen({super.key, this.aba = 'clientes'});

  @override
  Widget build(BuildContext context) {
    final leads = aba == 'leads';
    return AlnScaffold(
      navIndex: AlnBottomNav.operacao,
      mostrarAssistente: false,
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
            decoration: const BoxDecoration(
              color: kAlnSurface,
              border: Border(bottom: BorderSide(color: kAlnBorder)),
            ),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text('Clientes & Leads', style: alnText(18, weight: FontWeight.w900)),
                const SizedBox(width: 12),
                _Aba(
                  label: 'Clientes',
                  icon: Icons.people_outline_rounded,
                  selecionada: !leads,
                  onTap: () => context.go(kClientesLeadsRoute),
                ),
                _Aba(
                  label: 'Leads & Diagnósticos',
                  icon: Icons.person_pin_circle_rounded,
                  selecionada: leads,
                  onTap: () => context.go('$kClientesLeadsRoute?aba=leads'),
                ),
              ],
            ),
          ),
          Expanded(
            child: leads
                ? const BusinessLeadsScreen()
                : const TriforceImobGrowthClientsScreen(embedded: true),
          ),
        ],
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
