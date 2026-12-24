import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/alinhamento_repository.dart';
import '../data/zona_hub.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'piramide_screen.dart' show brl;
import 'services/planner_financeiro_pdf_service.dart';
import 'widgets/planner_mes_seletor_barra.dart';
import 'widgets/planner_relatorio_card.dart';
import 'package:flow_os/core/widgets/flow_error_view.dart';

const _kRelRoxo = Color(0xFF8B5CF6);
const _kRelMenta = Color(0xFF10B981);
const _kRelRosa = Color(0xFFF43F5E);
const _kRelCiano = Color(0xFF06B6D4);
const _kRelOuro = Color(0xFFF5C542);

/// Tela dedicada de Relatórios & Fechamento Financeiro dentro do Financeiro.
class RelatoriosScreen extends ConsumerWidget {
  const RelatoriosScreen({super.key});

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
                color: _kRelRoxo.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: _kRelRoxo.withValues(alpha: 0.35)),
              ),
              child: const Icon(Icons.assessment_rounded, color: _kRelRoxo, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Relatórios & Fechamento',
                style: alnText(18, weight: FontWeight.w800),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          if (asyncPlanner.hasValue) ...[
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: _kRelCiano,
                  side: BorderSide(color: _kRelCiano.withValues(alpha: 0.45)),
                ),
                onPressed: () => PlannerFinanceiroPdfService.gerarRelatorio(context, ref),
                icon: const Icon(Icons.picture_as_pdf_outlined, size: 17),
                label: const Text('PDF Geral', style: TextStyle(fontWeight: FontWeight.w700)),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: _kRelRoxo,
                  foregroundColor: Colors.white,
                ),
                onPressed: () => PlannerFinanceiroPdfService.gerarRelatorioExecutivoFechamento(context, ref),
                icon: const Icon(Icons.analytics_rounded, size: 18),
                label: const Text('Fechamento PDF', style: TextStyle(fontWeight: FontWeight.w800)),
              ),
            ),
          ],
        ],
      ),
      body: asyncPlanner.when(
        loading: () => const Center(child: CircularProgressIndicator(color: _kRelRoxo)),
        error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(plannerFinanceiroProvider)),
        data: (p) => RefreshIndicator(
          color: _kRelRoxo,
          onRefresh: () async => ref.invalidate(plannerFinanceiroProvider),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 96),
            children: [
              const PlannerMesSeletorBarra(),
              const SizedBox(height: 16),
              _buildHeroKpis(p),
              const SizedBox(height: 20),
              PlannerRelatorioCard(planner: p),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeroKpis(PlannerFinanceiro p) {
    final rel = p.relatorio;
    final balancoCor = rel.balancoMensal >= 0 ? _kRelMenta : _kRelRosa;
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        _kpiCard(
          'Orçamento do Mês',
          brl(rel.orcamentoMes),
          '${rel.orcamentoUsadoPct}% utilizado (${brl(rel.orcamentoUsado)})',
          _kRelCiano,
          Icons.pie_chart_rounded,
        ),
        _kpiCard(
          'Renda no Mês',
          brl(rel.renda),
          'Acumulado anual: ${brl(rel.rendaAnual)}',
          _kRelMenta,
          Icons.south_west_rounded,
        ),
        _kpiCard(
          'Total de Saídas',
          brl(rel.totalSaidas),
          'Custo diário: ${brl(rel.custoDiario)}',
          _kRelRosa,
          Icons.north_east_rounded,
        ),
        _kpiCard(
          'Balanço Mensal',
          brl(rel.balancoMensal),
          rel.positivo ? 'Fechamento positivo no mês' : 'Saldo negativo no mês',
          balancoCor,
          Icons.balance_rounded,
        ),
        _kpiCard(
          'Investimentos no Mês',
          brl(rel.investimentosMes),
          'Acumulado anual: ${brl(rel.investimentosAno)}',
          _kRelOuro,
          Icons.savings_rounded,
        ),
      ],
    );
  }

  Widget _kpiCard(String label, String valor, String sub, Color cor, IconData icon) {
    return Container(
      width: 220,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cor.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: cor, size: 17),
              const SizedBox(width: 8),
              Expanded(child: Text(label, style: alnText(12, color: kAlnTextSec), overflow: TextOverflow.ellipsis)),
            ],
          ),
          const SizedBox(height: 8),
          Text(valor, style: alnText(20, weight: FontWeight.w900, color: cor)),
          const SizedBox(height: 3),
          Text(sub, style: alnText(11, color: kAlnTextSec.withValues(alpha: 0.8))),
        ],
      ),
    );
  }
}
