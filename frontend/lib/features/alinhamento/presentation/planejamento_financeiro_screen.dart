import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/alinhamento_repository.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'widgets/planner_mes_seletor_barra.dart';
import 'widgets/planner_planejamento_card.dart';
import 'package:flow_os/core/widgets/flow_error_view.dart';

const _kPlanRosa = Color(0xFFEC4899);

/// Tela dedicada de Planejamento Financeiro & Desejos dentro do Financeiro.
class PlanejamentoFinanceiroScreen extends ConsumerWidget {
  const PlanejamentoFinanceiroScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncPlanner = ref.watch(plannerFinanceiroProvider);

    return AlnScaffold(
      navIndex: AlnBottomNav.financeiro,
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        titleSpacing: 16,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: _kPlanRosa.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: _kPlanRosa.withValues(alpha: 0.35)),
              ),
              child: const Icon(Icons.flag_rounded, color: _kPlanRosa, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Planejamento & Desejos',
                style: alnText(18, weight: FontWeight.w800),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
      body: asyncPlanner.when(
        loading: () => const Center(child: CircularProgressIndicator(color: _kPlanRosa)),
        error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(plannerFinanceiroProvider)),
        data: (p) => RefreshIndicator(
          color: _kPlanRosa,
          onRefresh: () async => ref.invalidate(plannerFinanceiroProvider),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 96),
            children: [
              const PlannerMesSeletorBarra(),
              const SizedBox(height: 16),
              PlannerPlanejamentoCard(planner: p),
            ],
          ),
        ),
      ),
    );
  }
}
