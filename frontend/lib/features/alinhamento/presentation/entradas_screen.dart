import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/alinhamento_repository.dart';
import '../data/zona_hub.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'piramide_screen.dart' show brl;
import 'services/planner_financeiro_pdf_service.dart';
import 'widgets/planner_entradas_card.dart';
import 'widgets/planner_entradas_dialog.dart';
import 'widgets/planner_mes_seletor_barra.dart';
import 'package:flow_os/core/widgets/flow_error_view.dart';

const _kEntMenta = Color(0xFF10B981);
const _kEntCiano = Color(0xFF06B6D4);
const _kEntOuro = Color(0xFFF5C542);
const _kEntRoxo = Color(0xFF8B5CF6);

/// Tela dedicada de Entradas & Receitas do Mês dentro do Financeiro.
class EntradasScreen extends ConsumerWidget {
  const EntradasScreen({super.key});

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
                color: _kEntMenta.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: _kEntMenta.withValues(alpha: 0.35)),
              ),
              child: const Icon(Icons.south_west_rounded, color: _kEntMenta, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Entradas & Receitas do Mês',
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
                  foregroundColor: _kEntMenta,
                  side: BorderSide(color: _kEntMenta.withValues(alpha: 0.45)),
                ),
                onPressed: () => PlannerFinanceiroPdfService.gerarRelatorioEntradas(context, ref),
                icon: const Icon(Icons.picture_as_pdf_rounded, size: 17),
                label: const Text('PDF Entradas', style: TextStyle(fontWeight: FontWeight.w700)),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: _kEntMenta,
                  foregroundColor: const Color(0xFF041812),
                ),
                onPressed: () => showDialogEntrada(context, ref),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Nova Entrada', style: TextStyle(fontWeight: FontWeight.w800)),
              ),
            ),
          ],
        ],
      ),
      body: asyncPlanner.when(
        loading: () => const Center(child: CircularProgressIndicator(color: _kEntMenta)),
        error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(plannerFinanceiroProvider)),
        data: (p) => RefreshIndicator(
          color: _kEntMenta,
          onRefresh: () async => ref.invalidate(plannerFinanceiroProvider),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 96),
            children: [
              const PlannerMesSeletorBarra(),
              const SizedBox(height: 16),
              _buildResumoHero(p),
              const SizedBox(height: 16),
              PlannerEntradasCard(planner: p),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildResumoHero(PlannerFinanceiro p) {
    final totalPrevisto = p.entradas.totalMes;
    final recebido = p.entradas.totalRecebido;
    final aReceber = p.entradas.totalPrevisto;
    final saidas = p.compromissoMensal ?? ((p.pagoNoMes ?? 0) + (p.aPagarNoMes ?? 0));
    final coberturaGastos = saidas > 0
        ? ((totalPrevisto / saidas) * 100).clamp(0.0, 999.0)
        : 0.0;
    final recorrentes = p.entradas.itens.where((e) => e.recorrencia != 'unica').toList();
    final totalRecorrente = recorrentes.fold<double>(0, (s, e) => s + e.valor);

    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        _kpiCard(
          'Previsto no Mês',
          brl(totalPrevisto),
          '${p.entradas.itens.length} lançamento(s)',
          _kEntCiano,
          Icons.account_balance_wallet_rounded,
        ),
        _kpiCard(
          'Já na Conta',
          brl(recebido),
          totalPrevisto > 0 ? '${((recebido / totalPrevisto) * 100).toStringAsFixed(0)}% recebido' : '0% recebido',
          _kEntMenta,
          Icons.check_circle_outline_rounded,
        ),
        _kpiCard(
          'A Receber',
          brl(aReceber),
          'Pendente neste mês',
          _kEntOuro,
          Icons.schedule_rounded,
        ),
        _kpiCard(
          'Base Recorrente',
          brl(totalRecorrente),
          '${recorrentes.length} fonte(s) recorrente(s)',
          _kEntRoxo,
          Icons.repeat_rounded,
        ),
        _kpiCard(
          'Cobertura das Saídas',
          '${coberturaGastos.toStringAsFixed(0)}%',
          'Das despesas de ${brl(saidas)}',
          coberturaGastos >= 100 ? _kEntMenta : _kEntOuro,
          Icons.shield_outlined,
        ),
      ],
    );
  }

  Widget _kpiCard(String label, String valor, String sub, Color cor, IconData icon) {
    return Container(
      width: 235,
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
