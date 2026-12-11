import 'dart:math' as math;
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../data/zona_hub.dart';
import '../alinhamento_theme.dart';
import '../piramide_screen.dart' show brl;
import '../../../financeiro/presentation/financeiro_theme.dart' show categoriaColor, categoriaIcon;

enum _VisaoGrafico {
  todos('Todos', Icons.grid_view_rounded),
  fluxo('Fluxo de Caixa', Icons.swap_vert_rounded),
  categorias('Categorias', Icons.pie_chart_rounded),
  timeline('Linha do Tempo', Icons.show_chart_rounded),
  metas('Planos & Metas', Icons.flag_rounded);

  final String label;
  final IconData icon;
  const _VisaoGrafico(this.label, this.icon);
}

/// Suíte estratégica de gráficos do Planner Financeiro Triforce:
/// 1. Fluxo de Caixa & Margem Livre (Entradas vs Contas vs Saldo Livre)
/// 2. Distribuição de Despesas por Categoria (Donut Neon)
/// 3. Linha do Tempo de Liquidez e Vencimentos (Timeline Mensal)
/// 4. Energia nos Planos e Metas (Orçado vs Investido)
class PlannerGraficosCard extends StatefulWidget {
  final PlannerFinanceiro planner;

  const PlannerGraficosCard({super.key, required this.planner});

  @override
  State<PlannerGraficosCard> createState() => _PlannerGraficosCardState();
}

class _PlannerGraficosCardState extends State<PlannerGraficosCard> {
  _VisaoGrafico _visao = _VisaoGrafico.todos;
  int _categoriaHoverIndex = -1;

  @override
  Widget build(BuildContext context) {
    final p = widget.planner;
    final isDesktop = MediaQuery.sizeOf(context).width >= 900;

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
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Header do Dashboard ──
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF8B5CF6), Color(0xFF00E5FF)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF8B5CF6).withValues(alpha: 0.35),
                      blurRadius: 10,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: const Icon(Icons.insights_rounded, size: 20, color: Colors.white),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Inteligência & Gráficos Estratégicos', style: alnText(16, weight: FontWeight.w800)),
                    Text(
                      'Visão holística de fluxo, alocação de energia e queima do mês',
                      style: alnText(11.5, color: kAlnTextSec),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // ── Barra de Abas / Filtro ──
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final v in _VisaoGrafico.values) ...[
                  InkWell(
                    onTap: () => setState(() => _visao = v),
                    borderRadius: BorderRadius.circular(999),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: _visao == v
                            ? const Color(0xFF8B5CF6).withValues(alpha: 0.22)
                            : Colors.white.withValues(alpha: 0.04),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: _visao == v
                              ? const Color(0xFF8B5CF6).withValues(alpha: 0.6)
                              : Colors.white.withValues(alpha: 0.08),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            v.icon,
                            size: 14,
                            color: _visao == v ? const Color(0xFF8B5CF6) : kAlnTextSec,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            v.label,
                            style: alnText(
                              12,
                              weight: _visao == v ? FontWeight.w700 : FontWeight.w500,
                              color: _visao == v ? Colors.white : kAlnTextSec,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
          const SizedBox(height: 18),

          // ── Conteúdo dos Gráficos ──
          _buildConteudo(p, isDesktop),
        ],
      ),
    );
  }

  Widget _buildConteudo(PlannerFinanceiro p, bool isDesktop) {
    final entradasTotal = p.entradas.totalMes > 0 ? p.entradas.totalMes : (p.financas.rendaMensal ?? 0);
    final pagoNoMes = p.pagoNoMes ?? 0.0;
    final aPagarNoMes = p.aPagarNoMes ?? 0.0;
    final compromissoBase = p.compromissoMensal ?? (p.financas.compromissoMensal ?? 0.0);
    final saidasTotal = math.max(compromissoBase, pagoNoMes + aPagarNoMes);
    final saldoLivre = entradasTotal - saidasTotal;

    switch (_visao) {
      case _VisaoGrafico.fluxo:
        return _CardGraficoFluxo(
          entradasTotal: entradasTotal,
          saidasTotal: saidasTotal,
          saldoLivre: saldoLivre,
          entradas: p.entradas,
          pagoNoMes: pagoNoMes,
          aPagarNoMes: aPagarNoMes,
        );
      case _VisaoGrafico.categorias:
        return _CardGraficoCategorias(
          porCategoria: p.porCategoria,
          saidasTotal: saidasTotal,
          touchedIndex: _categoriaHoverIndex,
          onTouch: (i) => setState(() => _categoriaHoverIndex = i),
        );
      case _VisaoGrafico.timeline:
        return _CardGraficoTimeline(planner: p);
      case _VisaoGrafico.metas:
        return _CardGraficoPlanos(planner: p);
      case _VisaoGrafico.todos:
        if (isDesktop) {
          return Column(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _CardGraficoFluxo(
                      entradasTotal: entradasTotal,
                      saidasTotal: saidasTotal,
                      saldoLivre: saldoLivre,
                      entradas: p.entradas,
                      pagoNoMes: pagoNoMes,
                      aPagarNoMes: aPagarNoMes,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: _CardGraficoCategorias(
                      porCategoria: p.porCategoria,
                      saidasTotal: saidasTotal,
                      touchedIndex: _categoriaHoverIndex,
                      onTouch: (i) => setState(() => _categoriaHoverIndex = i),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: _CardGraficoTimeline(planner: p)),
                  const SizedBox(width: 14),
                  Expanded(child: _CardGraficoPlanos(planner: p)),
                ],
              ),
            ],
          );
        } else {
          return Column(
            children: [
              _CardGraficoFluxo(
                entradasTotal: entradasTotal,
                saidasTotal: saidasTotal,
                saldoLivre: saldoLivre,
                entradas: p.entradas,
                pagoNoMes: pagoNoMes,
                aPagarNoMes: aPagarNoMes,
              ),
              const SizedBox(height: 14),
              _CardGraficoCategorias(
                porCategoria: p.porCategoria,
                saidasTotal: saidasTotal,
                touchedIndex: _categoriaHoverIndex,
                onTouch: (i) => setState(() => _categoriaHoverIndex = i),
              ),
              const SizedBox(height: 14),
              _CardGraficoTimeline(planner: p),
              const SizedBox(height: 14),
              _CardGraficoPlanos(planner: p),
            ],
          );
        }
    }
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// 1. CARD GRAFICO: FLUXO DE CAIXA & MARGEM LIVRE
// ─────────────────────────────────────────────────────────────────────────────

class _CardGraficoFluxo extends StatelessWidget {
  final double entradasTotal;
  final double saidasTotal;
  final double saldoLivre;
  final ResumoEntradas entradas;
  final double pagoNoMes;
  final double aPagarNoMes;

  const _CardGraficoFluxo({
    required this.entradasTotal,
    required this.saidasTotal,
    required this.saldoLivre,
    required this.entradas,
    required this.pagoNoMes,
    required this.aPagarNoMes,
  });

  @override
  Widget build(BuildContext context) {
    final taxaSobra = entradasTotal > 0 ? (saldoLivre / entradasTotal * 100) : 0.0;
    final taxaComprometimento = entradasTotal > 0 ? (saidasTotal / entradasTotal * 100) : 0.0;
    final isPositivo = saldoLivre >= 0;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.025),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: const Color(0xFF10B981).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.account_balance_wallet_rounded, size: 16, color: Color(0xFF10B981)),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text('Fluxo de Caixa & Margem Livre', style: alnText(14, weight: FontWeight.w700)),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: (isPositivo ? const Color(0xFF10B981) : const Color(0xFFEF4444)).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: (isPositivo ? const Color(0xFF10B981) : const Color(0xFFEF4444)).withValues(alpha: 0.4),
                  ),
                ),
                child: Text(
                  isPositivo ? '+${taxaSobra.toStringAsFixed(0)}% Livre' : '${taxaSobra.toStringAsFixed(0)}% Déficit',
                  style: alnText(11, weight: FontWeight.w800, color: isPositivo ? const Color(0xFF10B981) : const Color(0xFFEF4444)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // KPIs em linha
          Row(
            children: [
              Expanded(
                child: _KpiMini(
                  titulo: 'Entradas do Mês',
                  valor: brl(entradasTotal),
                  cor: const Color(0xFF10B981),
                  icone: Icons.arrow_downward_rounded,
                  subtexto: entradas.totalRecebido > 0
                      ? 'Recebido: ${brl(entradas.totalRecebido)}'
                      : (entradas.totalPrevisto > 0 ? 'Previsto: ${brl(entradas.totalPrevisto)}' : null),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _KpiMini(
                  titulo: 'Saídas do Mês',
                  valor: brl(saidasTotal),
                  cor: const Color(0xFFEF4444),
                  icone: Icons.arrow_upward_rounded,
                  subtexto: 'Pago: ${brl(pagoNoMes)} · A pagar: ${brl(aPagarNoMes)}',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _KpiMini(
                  titulo: 'Sobra Livre',
                  valor: '${isPositivo ? '+' : ''}${brl(saldoLivre)}',
                  cor: isPositivo ? const Color(0xFF8B5CF6) : const Color(0xFFEF4444),
                  icone: isPositivo ? Icons.savings_rounded : Icons.warning_amber_rounded,
                  subtexto: '${taxaSobra.toStringAsFixed(0)}% de margem livre',
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Barra de proporção empilhada
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Comprometimento: ${taxaComprometimento.toStringAsFixed(0)}%',
                    style: alnText(11.5, color: kAlnTextSec),
                  ),
                  Text(
                    isPositivo ? 'Margem para metas: ${taxaSobra.toStringAsFixed(0)}%' : 'Em dívida / acima da renda',
                    style: alnText(11.5, weight: FontWeight.w700, color: isPositivo ? const Color(0xFF8B5CF6) : const Color(0xFFEF4444)),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: SizedBox(
                  height: 10,
                  child: Row(
                    children: [
                      Flexible(
                        flex: math.max(1, (taxaComprometimento * 10).toInt()),
                        child: Container(
                          decoration: const BoxDecoration(
                            gradient: LinearGradient(
                              colors: [Color(0xFFEF4444), Color(0xFFF59E0B)],
                            ),
                          ),
                        ),
                      ),
                      if (isPositivo && taxaSobra > 0)
                        Flexible(
                          flex: math.max(1, (taxaSobra * 10).toInt()),
                          child: Container(
                            decoration: const BoxDecoration(
                              gradient: LinearGradient(
                                colors: [Color(0xFF8B5CF6), Color(0xFF10B981)],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Gráfico de Barras fl_chart
          SizedBox(
            height: 140,
            child: BarChart(
              BarChartData(
                alignment: BarChartAlignment.spaceAround,
                maxY: math.max(100.0, math.max(entradasTotal, math.max(saidasTotal, saldoLivre.abs())) * 1.15),
                barTouchData: BarTouchData(
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipColor: (_) => const Color(0xFF1E202A),
                    getTooltipItem: (group, groupIndex, rod, rodIndex) {
                      final rotulos = ['Entradas', 'Saídas', 'Sobra'];
                      return BarTooltipItem(
                        '${rotulos[group.x]}\n',
                        alnText(11, color: kAlnTextSec),
                        children: [
                          TextSpan(
                            text: brl(rod.toY),
                            style: alnText(12, weight: FontWeight.w800, color: Colors.white),
                          ),
                        ],
                      );
                    },
                  ),
                ),
                titlesData: FlTitlesData(
                  show: true,
                  topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (val, meta) {
                        final labels = ['Entradas', 'Saídas', 'Sobra'];
                        final idx = val.toInt();
                        if (idx < 0 || idx >= labels.length) return const SizedBox.shrink();
                        return Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(labels[idx], style: alnText(11, color: kAlnTextSec, weight: FontWeight.w600)),
                        );
                      },
                    ),
                  ),
                ),
                gridData: const FlGridData(show: false),
                borderData: FlBorderData(show: false),
                barGroups: [
                  BarChartGroupData(
                    x: 0,
                    barRods: [
                      BarChartRodData(
                        toY: entradasTotal,
                        gradient: const LinearGradient(
                          colors: [Color(0xFF059669), Color(0xFF10B981)],
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                        ),
                        width: 22,
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
                      ),
                    ],
                  ),
                  BarChartGroupData(
                    x: 1,
                    barRods: [
                      BarChartRodData(
                        toY: saidasTotal,
                        gradient: const LinearGradient(
                          colors: [Color(0xFFDC2626), Color(0xFFEF4444)],
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                        ),
                        width: 22,
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
                      ),
                    ],
                  ),
                  BarChartGroupData(
                    x: 2,
                    barRods: [
                      BarChartRodData(
                        toY: math.max(0.0, saldoLivre),
                        gradient: LinearGradient(
                          colors: isPositivo
                              ? [const Color(0xFF6D28D9), const Color(0xFF8B5CF6)]
                              : [const Color(0xFFB91C1C), const Color(0xFFEF4444)],
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                        ),
                        width: 22,
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _KpiMini extends StatelessWidget {
  final String titulo;
  final String valor;
  final Color cor;
  final IconData icone;
  final String? subtexto;

  const _KpiMini({
    required this.titulo,
    required this.valor,
    required this.cor,
    required this.icone,
    this.subtexto,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.02),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icone, size: 12, color: cor),
              const SizedBox(width: 4),
              Expanded(
                child: Text(titulo, style: alnText(10.5, color: kAlnTextSec), overflow: TextOverflow.ellipsis),
              ),
            ],
          ),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(valor, style: alnText(12.5, weight: FontWeight.w800, color: cor)),
          ),
          if (subtexto != null && subtexto!.isNotEmpty) ...[
            const SizedBox(height: 3),
            Text(
              subtexto!,
              style: alnText(9.5, color: kAlnTextSec, weight: FontWeight.w500),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// 2. CARD GRAFICO: DISTRIBUIÇÃO DE DESPESAS POR CATEGORIA (DONUT NEON)
// ─────────────────────────────────────────────────────────────────────────────

class _CardGraficoCategorias extends StatelessWidget {
  final List<({String categoria, double total})> porCategoria;
  final double saidasTotal;
  final int touchedIndex;
  final ValueChanged<int> onTouch;

  const _CardGraficoCategorias({
    required this.porCategoria,
    required this.saidasTotal,
    required this.touchedIndex,
    required this.onTouch,
  });

  @override
  Widget build(BuildContext context) {
    final validos = porCategoria.where((c) => c.total > 0).toList();
    final total = validos.fold<double>(0, (a, b) => a + b.total);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.025),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: const Color(0xFF60A5FA).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.pie_chart_rounded, size: 16, color: Color(0xFF60A5FA)),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text('Distribuição por Categoria', style: alnText(14, weight: FontWeight.w700)),
              ),
              Text(
                '${validos.length} categorias',
                style: alnText(11.5, color: kAlnTextSec),
              ),
            ],
          ),
          const SizedBox(height: 14),

          if (validos.isEmpty)
            Container(
              height: 180,
              alignment: Alignment.center,
              child: Text('Nenhuma saída registrada com categoria este mês.', style: alnText(12, color: kAlnTextSec)),
            )
          else ...[
            SizedBox(
              height: 160,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  PieChart(
                    PieChartData(
                      pieTouchData: PieTouchData(
                        touchCallback: (FlTouchEvent event, pieTouchResponse) {
                          if (!event.isInterestedForInteractions ||
                              pieTouchResponse == null ||
                              pieTouchResponse.touchedSection == null) {
                            onTouch(-1);
                            return;
                          }
                          onTouch(pieTouchResponse.touchedSection!.touchedSectionIndex);
                        },
                      ),
                      borderData: FlBorderData(show: false),
                      sectionsSpace: 3,
                      centerSpaceRadius: 42,
                      sections: [
                        for (int i = 0; i < validos.length; i++) ...[
                          _sectionData(
                            validos[i],
                            total,
                            isTouched: touchedIndex == i,
                          ),
                        ],
                      ],
                    ),
                  ),
                  // Centro informativo do Donut
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        touchedIndex >= 0 && touchedIndex < validos.length
                            ? validos[touchedIndex].categoria
                            : 'Total',
                        style: alnText(10.5, color: kAlnTextSec, weight: FontWeight.w600),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        touchedIndex >= 0 && touchedIndex < validos.length
                            ? brl(validos[touchedIndex].total)
                            : brl(total),
                        style: alnText(12.5, weight: FontWeight.w800, color: Colors.white),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Legenda das Top Categorias
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (int i = 0; i < validos.length; i++) ...[
                  _CategoriaBadge(
                    item: validos[i],
                    total: total,
                    destaque: touchedIndex == i,
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }

  PieChartSectionData _sectionData(
    ({String categoria, double total}) item,
    double totalGeral, {
    required bool isTouched,
  }) {
    final cor = categoriaColor(item.categoria);
    final pct = totalGeral > 0 ? (item.total / totalGeral * 100) : 0.0;
    return PieChartSectionData(
      color: cor,
      value: item.total,
      title: isTouched ? '${pct.toStringAsFixed(0)}%' : '',
      radius: isTouched ? 30.0 : 22.0,
      titleStyle: alnText(11, weight: FontWeight.w900, color: Colors.white),
      badgePositionPercentageOffset: .98,
    );
  }
}

class _CategoriaBadge extends StatelessWidget {
  final ({String categoria, double total}) item;
  final double total;
  final bool destaque;

  const _CategoriaBadge({
    required this.item,
    required this.total,
    this.destaque = false,
  });

  @override
  Widget build(BuildContext context) {
    final cor = categoriaColor(item.categoria);
    final pct = total > 0 ? (item.total / total * 100) : 0.0;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: destaque ? cor.withValues(alpha: 0.25) : Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: destaque ? cor : cor.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(categoriaIcon(item.categoria), size: 12, color: cor),
          const SizedBox(width: 4),
          Text(item.categoria, style: alnText(11, weight: FontWeight.w600)),
          const SizedBox(width: 6),
          Text('${pct.toStringAsFixed(0)}%', style: alnText(10.5, weight: FontWeight.w800, color: cor)),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// 3. CARD GRAFICO: TIMELINE DE VENCIMENTOS E LIQUIDEZ NO MÊS
// ─────────────────────────────────────────────────────────────────────────────

class _CardGraficoTimeline extends StatelessWidget {
  final PlannerFinanceiro planner;

  const _CardGraficoTimeline({required this.planner});

  @override
  Widget build(BuildContext context) {
    // Mapeia eventos por dia do mês (1 a 31)
    final diasSaidas = <int, double>{};
    for (final s in planner.proximas) {
      if (s.dia != null && s.valor != null) {
        final d = s.dia!.day;
        diasSaidas[d] = (diasSaidas[d] ?? 0) + s.valor!;
      }
    }

    final diasEntradas = <int, double>{};
    for (final e in planner.entradas.itens) {
      if (e.data != null) {
        final d = e.data!.day;
        diasEntradas[d] = (diasEntradas[d] ?? 0) + e.valor;
      }
    }

    // Gera curva acumulada dia a dia
    double saldoAcumulado = 0;
    final spots = <FlSpot>[];
    for (int d = 1; d <= 31; d++) {
      final entradaDia = diasEntradas[d] ?? 0;
      final saidaDia = diasSaidas[d] ?? 0;
      saldoAcumulado += (entradaDia - saidaDia);
      spots.add(FlSpot(d.toDouble(), saldoAcumulado));
    }

    final maxY = spots.fold<double>(100, (m, s) => math.max(m, s.y));
    final minY = spots.fold<double>(0, (m, s) => math.min(m, s.y));

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.025),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: const Color(0xFF00E5FF).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.timeline_rounded, size: 16, color: Color(0xFF00E5FF)),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text('Curva de Liquidez & Vencimentos', style: alnText(14, weight: FontWeight.w700)),
              ),
              Text('Dia 1 ao 31', style: alnText(11, color: kAlnTextSec)),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Projeção do saldo de caixa acumulado conforme os dias de entrada e de contas a pagar.',
            style: alnText(11.5, color: kAlnTextSec),
          ),
          const SizedBox(height: 16),

          SizedBox(
            height: 150,
            child: LineChart(
              LineChartData(
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  getDrawingHorizontalLine: (_) => FlLine(
                    color: Colors.white.withValues(alpha: 0.05),
                    strokeWidth: 1,
                  ),
                ),
                titlesData: FlTitlesData(
                  rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 22,
                      interval: 5,
                      getTitlesWidget: (v, _) {
                        final d = v.toInt();
                        if (d == 1 || d == 5 || d == 10 || d == 15 || d == 20 || d == 25 || d == 30) {
                          return Text('d$d', style: alnText(10, color: kAlnTextSec));
                        }
                        return const SizedBox.shrink();
                      },
                    ),
                  ),
                ),
                borderData: FlBorderData(show: false),
                minX: 1,
                maxX: 31,
                minY: minY < 0 ? minY * 1.1 : 0,
                maxY: maxY * 1.15,
                lineTouchData: LineTouchData(
                  touchTooltipData: LineTouchTooltipData(
                    getTooltipColor: (_) => const Color(0xFF1E202A),
                    getTooltipItems: (touchedSpots) {
                      return touchedSpots.map((spot) {
                        final dia = spot.x.toInt();
                        final val = spot.y;
                        return LineTooltipItem(
                          'Dia $dia\n',
                          alnText(11, color: kAlnTextSec),
                          children: [
                            TextSpan(
                              text: 'Saldo: ${brl(val)}',
                              style: alnText(
                                12,
                                weight: FontWeight.w800,
                                color: val >= 0 ? const Color(0xFF10B981) : const Color(0xFFEF4444),
                              ),
                            ),
                          ],
                        );
                      }).toList();
                    },
                  ),
                ),
                lineBarsData: [
                  LineChartBarData(
                    spots: spots,
                    isCurved: true,
                    curveSmoothness: 0.35,
                    color: const Color(0xFF00E5FF),
                    barWidth: 2.5,
                    isStrokeCapRound: true,
                    dotData: FlDotData(
                      show: true,
                      checkToShowDot: (spot, barData) {
                        final d = spot.x.toInt();
                        return (diasEntradas[d] ?? 0) > 0 || (diasSaidas[d] ?? 0) > 0;
                      },
                      getDotPainter: (spot, percent, barData, index) {
                        final d = spot.x.toInt();
                        final temEntrada = (diasEntradas[d] ?? 0) > 0;
                        return FlDotCirclePainter(
                          radius: 3.5,
                          color: temEntrada ? const Color(0xFF10B981) : const Color(0xFFEF4444),
                          strokeWidth: 1.5,
                          strokeColor: Colors.white,
                        );
                      },
                    ),
                    belowBarData: BarAreaData(
                      show: true,
                      gradient: LinearGradient(
                        colors: [
                          const Color(0xFF00E5FF).withValues(alpha: 0.25),
                          const Color(0xFF00E5FF).withValues(alpha: 0.0),
                        ],
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),

          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _LegendaPonto(cor: const Color(0xFF10B981), rotulo: 'Entrada no dia'),
              const SizedBox(width: 16),
              _LegendaPonto(cor: const Color(0xFFEF4444), rotulo: 'Vencimento de conta'),
              const SizedBox(width: 16),
              _LegendaPonto(cor: const Color(0xFF00E5FF), rotulo: 'Curva acumulada'),
            ],
          ),
        ],
      ),
    );
  }
}

class _LegendaPonto extends StatelessWidget {
  final Color cor;
  final String rotulo;
  const _LegendaPonto({required this.cor, required this.rotulo});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 7, height: 7, decoration: BoxDecoration(shape: BoxShape.circle, color: cor)),
        const SizedBox(width: 5),
        Text(rotulo, style: alnText(10.5, color: kAlnTextSec)),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// 4. CARD GRAFICO: ENERGIA NOS PLANOS E METAS (ORÇADO VS INVESTIDO)
// ─────────────────────────────────────────────────────────────────────────────

class _CardGraficoPlanos extends StatelessWidget {
  final PlannerFinanceiro planner;

  const _CardGraficoPlanos({required this.planner});

  @override
  Widget build(BuildContext context) {
    final orc = planner.orcado;
    final inv = planner.investido;
    final pct = orc > 0 ? (inv / orc * 100).clamp(0.0, 100.0) : 0.0;
    final planos = [...planner.projetos, ...planner.metas];

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.025),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: const Color(0xFFFBBF24).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.rocket_launch_rounded, size: 16, color: Color(0xFFFBBF24)),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text('Combustível dos Sonhos & Metas', style: alnText(14, weight: FontWeight.w700)),
              ),
              Text(
                '${pct.toStringAsFixed(0)}% Alocado',
                style: alnText(11.5, weight: FontWeight.w800, color: const Color(0xFFFBBF24)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Investido ${brl(inv)} de ~${brl(orc)} orçados para concretizar sua Visão.',
            style: alnText(11.5, color: kAlnTextSec),
          ),
          const SizedBox(height: 12),

          // Barra geral de execução do orçamento
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: orc > 0 ? (inv / orc).clamp(0.0, 1.0) : 0,
              minHeight: 8,
              backgroundColor: Colors.white.withValues(alpha: 0.06),
              valueColor: const AlwaysStoppedAnimation(Color(0xFFFBBF24)),
            ),
          ),
          const SizedBox(height: 14),

          if (planos.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Center(
                child: Text(
                  'Defina orçamento em seus Planos de Ação e Metas para visualizar o avanço financeiro aqui.',
                  textAlign: TextAlign.center,
                  style: alnText(11.5, color: kAlnTextSec),
                ),
              ),
            )
          else ...[
            for (final item in planos.take(4)) ...[
              _ItemPlanoProgresso(item: item),
              const SizedBox(height: 8),
            ],
          ],
        ],
      ),
    );
  }
}

class _ItemPlanoProgresso extends StatelessWidget {
  final DinheiroPlano item;
  const _ItemPlanoProgresso({required this.item});

  @override
  Widget build(BuildContext context) {
    final orc = item.orcamento ?? 0;
    final inv = item.investido ?? 0;
    final ratio = orc > 0 ? (inv / orc).clamp(0.0, 1.0) : 0.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(item.icone ?? '🎯', style: const TextStyle(fontSize: 13)),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                item.titulo,
                style: alnText(12, weight: FontWeight.w600),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Text(
              '${brl(inv)}${orc > 0 ? ' / ${brl(orc)}' : ''}',
              style: alnText(11, color: kAlnTextSec, weight: FontWeight.w500),
            ),
          ],
        ),
        const SizedBox(height: 3),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: ratio,
            minHeight: 4,
            backgroundColor: Colors.white.withValues(alpha: 0.05),
            valueColor: AlwaysStoppedAnimation(
              inv >= orc && orc > 0 ? const Color(0xFF10B981) : const Color(0xFF8B5CF6),
            ),
          ),
        ),
      ],
    );
  }
}
