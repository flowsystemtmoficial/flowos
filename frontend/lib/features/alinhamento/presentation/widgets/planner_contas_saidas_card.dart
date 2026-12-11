import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../financeiro/data/financeiro_repository.dart' show saidasProvider;
import '../../data/alinhamento_repository.dart';
import '../../data/zona_hub.dart';
import '../alinhamento_theme.dart';
import '../piramide_screen.dart' show brl;
import '../services/planner_financeiro_pdf_service.dart';
import 'planner_saida_detalhes_dialog.dart' show showDialogDetalhesSaida;
import 'planner_saida_dialog.dart' show showDialogEditarSaida;

/// Cores temáticas para as barras de categoria
const _kCoresCategorias = [
  Color(0xFF8B5CF6), // Roxo
  Color(0xFF06B6D4), // Ciano
  Color(0xFFF59E0B), // Âmbar
  Color(0xFFEC4899), // Rosa
  Color(0xFF10B981), // Esmeralda
  Color(0xFF3B82F6), // Azul
];

String _ddmm(DateTime d) => '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';

/// Card premium e aprimorado de Contas e Saídas do Mês.
/// Consolida compromissos, quitação, categorias e próximos vencimentos com ações rápidas.
class PlannerContasSaidasCard extends ConsumerWidget {
  final PlannerFinanceiro planner;

  const PlannerContasSaidasCard({
    super.key,
    required this.planner,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = planner;
    final compromissoBase = p.compromissoMensal ?? 0.0;
    final pago = p.pagoNoMes ?? 0.0;
    final aPagar = p.aPagarNoMes ?? (compromissoBase > pago ? compromissoBase - pago : 0.0);
    final compromisso = math.max(compromissoBase, pago + aPagar);

    final totalReal = (pago + aPagar) > 0 ? (pago + aPagar) : compromisso;
    final pctQuitado = totalReal > 0
        ? ((pago / totalReal) * 100).clamp(0, aPagar > 0 ? 99 : 100).toInt()
        : 0;
    final atrasadasCount = p.proximas.where((s) => s.status == 'atrasado').length;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: kAlnBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Header Principal ─────────────────────────────────────────────
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFF43F5E), Color(0xFFE11D48)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFF43F5E).withValues(alpha: 0.3),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: const Icon(Icons.arrow_upward_rounded, size: 20, color: Colors.white),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('💸 Contas e saídas do mês', style: alnText(15.5, weight: FontWeight.w800)),
                    const SizedBox(height: 1),
                    Text(
                      'Gastos fixos, variáveis e parcelamentos',
                      style: alnText(11.5, color: kAlnTextSec),
                    ),
                  ],
                ),
              ),
              if (atrasadasCount > 0)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEF4444).withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.4)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.warning_amber_rounded, size: 13, color: Color(0xFFEF4444)),
                      const SizedBox(width: 4),
                      Text(
                        '$atrasadasCount em atraso',
                        style: alnText(10.5, weight: FontWeight.w700, color: const Color(0xFFEF4444)),
                      ),
                    ],
                  ),
                )
              else if (compromisso > 0)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: (aPagar <= 0 && pctQuitado >= 100
                            ? const Color(0xFF10B981)
                            : const Color(0xFF8B5CF6))
                        .withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: (aPagar <= 0 && pctQuitado >= 100
                              ? const Color(0xFF10B981)
                              : const Color(0xFF8B5CF6))
                          .withValues(alpha: 0.4),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        aPagar <= 0 && pctQuitado >= 100
                            ? Icons.check_circle_outline_rounded
                            : Icons.timelapse_rounded,
                        size: 13,
                        color: aPagar <= 0 && pctQuitado >= 100
                            ? const Color(0xFF10B981)
                            : const Color(0xFF8B5CF6),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        aPagar <= 0 && pctQuitado >= 100
                            ? '100% quitado'
                            : '$pctQuitado% pago',
                        style: alnText(
                          10.5,
                          weight: FontWeight.w700,
                          color: aPagar <= 0 && pctQuitado >= 100
                              ? const Color(0xFF10B981)
                              : const Color(0xFF8B5CF6),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),

          const SizedBox(height: 16),

          // ── Painel de KPIs das Saídas ────────────────────────────────────
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: kAlnSurfaceAlt,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: kAlnBorder.withValues(alpha: 0.7)),
            ),
            child: Column(
              children: [
                LayoutBuilder(
                  builder: (context, constraints) {
                    final isCompact = constraints.maxWidth < 420;
                    if (isCompact) {
                      return Column(
                        children: [
                          _kpiItem(
                            label: 'Compromisso Mensal',
                            valor: brl(compromisso),
                            corValor: Colors.white,
                            subtexto: 'Total previsto no mês',
                            icone: Icons.receipt_long_rounded,
                            corIcone: Colors.white70,
                          ),
                          const Divider(color: kAlnBorder, height: 16),
                          Row(
                            children: [
                              Expanded(
                                child: _kpiItem(
                                  label: 'Pago no Mês',
                                  valor: brl(pago),
                                  corValor: const Color(0xFF10B981),
                                  subtexto: '$pctQuitado% quitado',
                                  icone: Icons.check_circle_rounded,
                                  corIcone: const Color(0xFF10B981),
                                ),
                              ),
                              Container(width: 1, height: 40, color: kAlnBorder, margin: const EdgeInsets.symmetric(horizontal: 8)),
                              Expanded(
                                child: _kpiItem(
                                  label: 'A Pagar',
                                  valor: brl(aPagar),
                                  corValor: const Color(0xFFF59E0B),
                                  subtexto: '${p.proximas.length} pendentes',
                                  icone: Icons.schedule_rounded,
                                  corIcone: const Color(0xFFF59E0B),
                                ),
                              ),
                            ],
                          ),
                        ],
                      );
                    }

                    return Row(
                      children: [
                        Expanded(
                          child: _kpiItem(
                            label: 'Compromisso',
                            valor: brl(compromisso),
                            corValor: Colors.white,
                            subtexto: 'Total no mês',
                            icone: Icons.receipt_long_rounded,
                            corIcone: Colors.white70,
                          ),
                        ),
                        Container(width: 1, height: 44, color: kAlnBorder, margin: const EdgeInsets.symmetric(horizontal: 10)),
                        Expanded(
                          child: _kpiItem(
                            label: 'Pago no Mês',
                            valor: brl(pago),
                            corValor: const Color(0xFF10B981),
                            subtexto: '$pctQuitado% quitado',
                            icone: Icons.check_circle_rounded,
                            corIcone: const Color(0xFF10B981),
                          ),
                        ),
                        Container(width: 1, height: 44, color: kAlnBorder, margin: const EdgeInsets.symmetric(horizontal: 10)),
                        Expanded(
                          child: _kpiItem(
                            label: 'A Pagar',
                            valor: brl(aPagar),
                            corValor: const Color(0xFFF59E0B),
                            subtexto: '${p.proximas.length} pendentes',
                            icone: Icons.schedule_rounded,
                            corIcone: const Color(0xFFF59E0B),
                          ),
                        ),
                      ],
                    );
                  },
                ),

                if (compromisso > 0) ...[
                  const SizedBox(height: 14),
                  // Barra de Progresso de Quitação
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Progresso de quitação do mês',
                            style: alnText(11.5, color: kAlnTextSec, weight: FontWeight.w600),
                          ),
                          Text(
                            '$pctQuitado%',
                            style: alnText(
                              12,
                              color: pctQuitado >= 100 ? const Color(0xFF10B981) : const Color(0xFF06B6D4),
                              weight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: (totalReal > 0 ? (pago / totalReal) : 0.0).clamp(0.0, 1.0),
                          minHeight: 7,
                          backgroundColor: kAlnBorder,
                          valueColor: AlwaysStoppedAnimation(
                            (aPagar <= 0 && pctQuitado >= 100) ? const Color(0xFF10B981) : const Color(0xFF06B6D4),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        (aPagar <= 0 && pctQuitado >= 100)
                            ? '🎉 Todas as contas do mês foram quitadas!'
                            : 'Faltam ${brl(aPagar)} para quitar o compromisso total.',
                        style: alnText(11, color: kAlnTextSec),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),

          // ── Distribuição por Categorias ───────────────────────────────────
          if (p.porCategoria.isNotEmpty) ...[
            const SizedBox(height: 16),
            Row(
              children: [
                const Icon(Icons.pie_chart_outline_rounded, size: 15, color: kAlnTextSec),
                const SizedBox(width: 6),
                Text('Gastos por Categoria', style: alnText(12.5, weight: FontWeight.w700, color: kAlnTextSec)),
                const Spacer(),
                Text('${p.porCategoria.length} categorias', style: alnText(11, color: kAlnTextSec)),
              ],
            ),
            const SizedBox(height: 10),
            for (var i = 0; i < p.porCategoria.length; i++) ...[
              _buildCategoriaLinha(
                categoria: p.porCategoria[i].categoria,
                total: p.porCategoria[i].total,
                compromisso: compromisso,
                cor: _kCoresCategorias[i % _kCoresCategorias.length],
              ),
              const SizedBox(height: 7),
            ],
          ],

          // ── Próximos Vencimentos ──────────────────────────────────────────
          const SizedBox(height: 16),
          Row(
            children: [
              const Icon(Icons.calendar_month_rounded, size: 16, color: Color(0xFFF59E0B)),
              const SizedBox(width: 6),
              Text('Próximos Vencimentos', style: alnText(13.5, weight: FontWeight.w700)),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${p.proximas.length}',
                  style: alnText(11, weight: FontWeight.w700, color: Colors.white70),
                ),
              ),
              const Spacer(),
              TextButton.icon(
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: () => PlannerFinanceiroPdfService.gerarRelatorioSaidas(context, ref),
                icon: const Icon(Icons.picture_as_pdf_rounded, size: 15, color: Color(0xFFF43F5E)),
                label: Text(
                  'PDF Saídas',
                  style: alnText(11.5, color: const Color(0xFFF43F5E), weight: FontWeight.w700),
                ),
              ),
              const SizedBox(width: 4),
              TextButton(
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: () async {
                  await context.push('/financeiro/saidas');
                  ref.invalidate(plannerFinanceiroProvider);
                },
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Ver todas', style: alnText(12, color: kAlnPrimary, weight: FontWeight.w600)),
                    const SizedBox(width: 2),
                    const Icon(Icons.chevron_right_rounded, size: 16, color: kAlnPrimary),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          if (p.proximas.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
              decoration: BoxDecoration(
                color: kAlnSurfaceAlt.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: kAlnBorder.withValues(alpha: 0.5)),
              ),
              child: Column(
                children: [
                  const Icon(Icons.task_alt_rounded, size: 28, color: Color(0xFF10B981)),
                  const SizedBox(height: 8),
                  Text('Nenhum vencimento pendente!', style: alnText(13, weight: FontWeight.w700)),
                  const SizedBox(height: 3),
                  Text(
                    'Não há saídas a vencer registradas para os próximos dias.',
                    textAlign: TextAlign.center,
                    style: alnText(11.5, color: kAlnTextSec),
                  ),
                ],
              ),
            )
          else
            for (final s in p.proximas) ...[
              _ItemVencimentoAprimorado(saida: s),
              const SizedBox(height: 6),
            ],

          // ── Botão de Rodapé ──────────────────────────────────────────────
          const SizedBox(height: 12),
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () async {
              await context.push('/financeiro/saidas');
              ref.invalidate(plannerFinanceiroProvider);
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.03),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: kAlnPrimary.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.list_alt_rounded, size: 16, color: kAlnPrimary),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Gerenciar todas as saídas e parcelamentos', style: alnText(12.5, weight: FontWeight.w700)),
                        Text('Controle status, pagamentos e datas de vencimento', style: alnText(10.5, color: kAlnTextSec)),
                      ],
                    ),
                  ),
                  const Icon(Icons.arrow_forward_ios_rounded, size: 13, color: Colors.white38),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _kpiItem({
    required String label,
    required String valor,
    required Color corValor,
    required String subtexto,
    required IconData icone,
    required Color corIcone,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icone, size: 12.5, color: corIcone),
            const SizedBox(width: 4),
            Text(label, style: alnText(11, color: kAlnTextSec, weight: FontWeight.w600)),
          ],
        ),
        const SizedBox(height: 3),
        Text(valor, style: alnText(16, weight: FontWeight.w900, color: corValor)),
        const SizedBox(height: 1),
        Text(subtexto, style: alnText(10.5, color: kAlnTextSec)),
      ],
    );
  }

  Widget _buildCategoriaLinha({
    required String categoria,
    required double total,
    required double compromisso,
    required Color cor,
  }) {
    final pct = compromisso > 0 ? (total / compromisso).clamp(0.0, 1.0) : 0.0;
    final pctFormatado = (pct * 100).toStringAsFixed(0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: cor, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                categoria,
                style: alnText(12, weight: FontWeight.w600),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Text(brl(total), style: alnText(12, weight: FontWeight.w700)),
            const SizedBox(width: 8),
            Text('$pctFormatado%', style: alnText(11, color: kAlnTextSec)),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: pct,
            minHeight: 5,
            backgroundColor: kAlnBorder,
            valueColor: AlwaysStoppedAnimation(cor),
          ),
        ),
      ],
    );
  }
}

/// Item aprimorado da lista de próximos vencimentos com destaque e ações rápidas.
class _ItemVencimentoAprimorado extends ConsumerWidget {
  final SaidaItemResumo saida;

  const _ItemVencimentoAprimorado({required this.saida});

  Future<void> _alternarSaiuDaConta(BuildContext context, WidgetRef ref) async {
    try {
      await ref.read(alinhamentoRepositoryProvider).toggleSaiuDaConta(saida.id);
      ref.invalidate(plannerFinanceiroProvider);
      ref.invalidate(saidasProvider);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro: ${e.toString().replaceFirst("Exception: ", "")}')),
        );
      }
    }
  }

  Future<void> _excluir(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kAlnSurfaceAlt,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: kAlnBorder),
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: const Color(0xFFEF4444).withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.delete_outline_rounded, color: Color(0xFFEF4444), size: 20),
            ),
            const SizedBox(width: 10),
            Text('Excluir saída?', style: alnText(17, weight: FontWeight.w800)),
          ],
        ),
        content: Text(
          'Deseja excluir "${saida.descricao}"?\n\nTodo o histórico de pagamentos dessa conta será removido. Essa ação não pode ser desfeita.',
          style: alnText(13, color: kAlnTextSec),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Cancelar', style: alnText(13, color: Colors.white70)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Excluir', style: alnText(13, weight: FontWeight.w800, color: Colors.white)),
          ),
        ],
      ),
    );

    if (ok != true || !context.mounted) return;

    try {
      await ref.read(alinhamentoRepositoryProvider).removerSaida(saida.id);
      ref.invalidate(plannerFinanceiroProvider);
      ref.invalidate(saidasProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Saída "${saida.descricao}" excluída com sucesso.'),
            backgroundColor: const Color(0xFFEF4444),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceFirst('Exception: ', '')),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = saida;
    final atrasado = s.status == 'atrasado';

    // Cálculo amigável de dias restantes para o vencimento
    String textoVencimento = '';
    Color corVencimento = Colors.white70;

    if (s.dia != null) {
      final hoje = DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day);
      final dataVenc = DateTime(s.dia!.year, s.dia!.month, s.dia!.day);
      final diffDias = dataVenc.difference(hoje).inDays;

      if (atrasado || diffDias < 0) {
        final diasAtraso = diffDias < 0 ? -diffDias : 0;
        textoVencimento = diasAtraso > 0 ? 'Atrasado há $diasAtraso ${diasAtraso == 1 ? 'dia' : 'dias'}' : 'Atrasado';
        corVencimento = const Color(0xFFEF4444);
      } else if (diffDias == 0) {
        textoVencimento = 'Vence hoje';
        corVencimento = const Color(0xFFF59E0B);
      } else if (diffDias == 1) {
        textoVencimento = 'Vence amanhã';
        corVencimento = const Color(0xFF06B6D4);
      } else {
        textoVencimento = 'Vence em $diffDias dias (${_ddmm(s.dia!)})';
        corVencimento = kAlnTextSec;
      }
    }

    return Container(
      decoration: BoxDecoration(
        color: atrasado
            ? const Color(0xFFEF4444).withValues(alpha: 0.05)
            : Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: atrasado
              ? const Color(0xFFEF4444).withValues(alpha: 0.35)
              : Colors.white.withValues(alpha: 0.07),
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () async {
            if (s.id.isNotEmpty) {
              await showDialogDetalhesSaida(context, ref, saidaId: s.id);
              ref.invalidate(plannerFinanceiroProvider);
              ref.invalidate(saidasProvider);
            }
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                // Ícone indicador
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: atrasado
                        ? const Color(0xFFEF4444).withValues(alpha: 0.15)
                        : Colors.white.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Icon(
                    atrasado ? Icons.warning_rounded : Icons.receipt_outlined,
                    size: 16,
                    color: atrasado ? const Color(0xFFEF4444) : Colors.white70,
                  ),
                ),
                const SizedBox(width: 10),

                // Descrição, data e badges Notion
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        s.descricao,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: alnText(13, weight: FontWeight.w700),
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          if (textoVencimento.isNotEmpty) ...[
                            Text(
                              textoVencimento,
                              style: alnText(11, weight: FontWeight.w600, color: corVencimento),
                            ),
                            Text(' · ', style: alnText(11, color: kAlnTextSec)),
                          ],
                          Flexible(
                            child: Text(
                              s.categoria,
                              style: alnText(11, color: kAlnTextSec),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (s.subcategoria != null && s.subcategoria!.isNotEmpty) ...[
                            const SizedBox(width: 4),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.06),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                '↳ ${s.subcategoria}',
                                style: alnText(9, color: Colors.white70, weight: FontWeight.w600),
                              ),
                            ),
                          ],
                          if (s.formaPagamento.isNotEmpty) ...[
                            const SizedBox(width: 4),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                              decoration: BoxDecoration(
                                color: const Color(0xFF8B5CF6).withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                s.formaPagamento.toUpperCase(),
                                style: alnText(8.5, color: const Color(0xFFC4B5FD), weight: FontWeight.w700),
                              ),
                            ),
                          ],
                          if (s.parcelado) ...[
                            const SizedBox(width: 4),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF59E0B).withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                '${s.parcelasPagas}/${s.totalParcelas ?? "?"}',
                                style: alnText(8.5, color: const Color(0xFFFBBF24), weight: FontWeight.w700),
                              ),
                            ),
                          ],
                          if (s.significado > 0) ...[
                            const SizedBox(width: 4),
                            Text('⭐${s.significado}', style: alnText(10, color: const Color(0xFFFBBF24), weight: FontWeight.w700)),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),

                // Valor e Toggle "Saiu da Conta"
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (s.valor != null)
                      Text(
                        brl(s.valor!),
                        style: alnText(12.5, weight: FontWeight.w900, color: const Color(0xFFEF4444)),
                      ),
                    const SizedBox(height: 3),
                    InkWell(
                      onTap: () => _alternarSaiuDaConta(context, ref),
                      borderRadius: BorderRadius.circular(6),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                        decoration: BoxDecoration(
                          color: s.saiuDaConta
                              ? const Color(0xFFEF4444).withValues(alpha: 0.18)
                              : Colors.white.withValues(alpha: 0.04),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: s.saiuDaConta
                                ? const Color(0xFFEF4444).withValues(alpha: 0.4)
                                : Colors.white.withValues(alpha: 0.12),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              s.saiuDaConta ? Icons.check_circle_rounded : Icons.schedule_rounded,
                              size: 10,
                              color: s.saiuDaConta ? const Color(0xFFEF4444) : Colors.white60,
                            ),
                            const SizedBox(width: 2),
                            Text(
                              s.saiuDaConta ? 'Saiu da conta' : 'Pendente débito',
                              style: alnText(
                                9,
                                weight: FontWeight.w700,
                                color: s.saiuDaConta ? const Color(0xFFEF4444) : Colors.white60,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(width: 4),

                // Botões de Ação Rápida
                if (s.id.isNotEmpty) ...[
                  IconButton(
                    tooltip: 'Editar saída',
                    icon: const Icon(Icons.edit_outlined, size: 16, color: Colors.white70),
                    splashRadius: 16,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                    onPressed: () async {
                      await showDialogEditarSaida(
                        context,
                        ref,
                        saidaId: s.id,
                        descricaoInicial: s.descricao,
                        valorInicial: s.valor,
                        dataInicial: s.dia,
                      );
                    },
                  ),
                  IconButton(
                    tooltip: 'Ver detalhes',
                    icon: const Icon(Icons.open_in_new_rounded, size: 16, color: Colors.white38),
                    splashRadius: 16,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                    onPressed: () async {
                      await showDialogDetalhesSaida(context, ref, saidaId: s.id);
                      ref.invalidate(plannerFinanceiroProvider);
                      ref.invalidate(saidasProvider);
                    },
                  ),
                  IconButton(
                    tooltip: 'Excluir saída',
                    icon: const Icon(Icons.delete_outline_rounded, size: 17, color: Color(0xFFEF4444)),
                    splashRadius: 16,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                    onPressed: () => _excluir(context, ref),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
