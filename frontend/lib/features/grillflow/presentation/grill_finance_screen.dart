import 'dart:ui' as dart_ui;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../core/widgets/flow_header.dart';
import 'grill_theme.dart';
import 'providers/grill_finance_provider.dart';
import 'providers/grill_reports_provider.dart';
import 'widgets/grill_page_scaffold.dart';

const _kExpense = Color(0xFFFF5252);

class GrillFinanceScreen extends ConsumerStatefulWidget {
  const GrillFinanceScreen({super.key});

  @override
  ConsumerState<GrillFinanceScreen> createState() => _GrillFinanceScreenState();
}

class _GrillFinanceScreenState extends ConsumerState<GrillFinanceScreen> {
  final NumberFormat _currencyFormat = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');

  Future<void> _refreshAll() async {
    await Future.wait([
      ref.read(grillFinanceProvider.notifier).reload(),
      ref.read(grillReportsProvider.notifier).refresh(),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final financeState = ref.watch(grillFinanceProvider);
    final reportsState = ref.watch(grillReportsProvider);
    final primary = grillPrimary(context);
    final secondary = grillSecondary(context);

    return GrillPageScaffold(
      appBar: FlowHeader(
        title: 'Financeiro',
        icon: Icons.account_balance_wallet_rounded,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white70),
          onPressed: () => grillPopOrHome(context),
        ),
      ),
      body: financeState.when(
        data: (financeData) => RefreshIndicator(
          onRefresh: _refreshAll,
          color: primary,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildHeroCard(financeData, primary, secondary),
                const SizedBox(height: 28),
                reportsState.when(
                  data: (strategic) => Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _SectionHeader(eyebrow: 'HOJE', title: 'Indicadores', primary: primary),
                      const SizedBox(height: 14),
                      _buildKpiRow(strategic, primary),
                      const SizedBox(height: 28),
                      _SectionHeader(eyebrow: 'ANÁLISE', title: 'Gráficos', primary: primary),
                      const SizedBox(height: 14),
                      _buildSalesChart(strategic, primary, secondary),
                      const SizedBox(height: 16),
                      _buildCategoryChart(strategic, primary, secondary),
                      const SizedBox(height: 28),
                    ],
                  ),
                  loading: () => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 32),
                    child: Center(child: CircularProgressIndicator(color: primary)),
                  ),
                  error: (_, __) => const SizedBox.shrink(),
                ),
                _SectionHeader(eyebrow: 'SEMANA', title: 'Receitas vs Despesas', primary: primary),
                const SizedBox(height: 14),
                _buildBarChart(financeData, primary),
                const SizedBox(height: 28),
                _SectionHeader(eyebrow: 'MOVIMENTO', title: 'Transações Recentes', primary: primary),
                const SizedBox(height: 14),
                _buildRecentTransactions(financeData, primary),
                const SizedBox(height: 28),
                _buildReportsSection(context, ref, primary),
                const SizedBox(height: 28),
                _buildQuickLinks(context, primary, secondary),
              ],
            ),
          ),
        ),
        loading: () => Center(child: CircularProgressIndicator(color: primary)),
        error: (err, stack) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'Erro ao carregar finanças: $err',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white70),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildKpiRow(StrategicData data, Color primary) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isMobile = constraints.maxWidth < 600;
        if (isMobile) {
          return Column(
            children: [
              Row(
                children: [
                  Expanded(child: _buildKpiCard('Faturamento (Hoje)', _currencyFormat.format(data.totalRevenue), primary)),
                  const SizedBox(width: 12),
                  Expanded(child: _buildKpiCard('Ticket Médio', _currencyFormat.format(data.ticketMedio), primary)),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: _buildKpiCard('Clientes', '${data.customersServed}', primary)),
                  const SizedBox(width: 12),
                  Expanded(child: _buildKpiCard('Tempo de Mesa', '45 min', primary)),
                ],
              ),
            ],
          );
        }
        return Row(
          children: [
            Expanded(child: _buildKpiCard('Faturamento (Hoje)', _currencyFormat.format(data.totalRevenue), primary)),
            const SizedBox(width: 12),
            Expanded(child: _buildKpiCard('Ticket Médio', _currencyFormat.format(data.ticketMedio), primary)),
            const SizedBox(width: 12),
            Expanded(child: _buildKpiCard('Clientes Atendidos', '${data.customersServed}', primary)),
            const SizedBox(width: 12),
            Expanded(child: _buildKpiCard('Tempo de Mesa', '45 min', primary)),
          ],
        );
      },
    );
  }

  Widget _buildKpiCard(String title, String value, Color primary) {
    return _GlassCard(
      borderColor: primary.withValues(alpha: 0.2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: GoogleFonts.inter(
              color: Colors.white54,
              fontSize: 12,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.2,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: GoogleFonts.inter(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSalesChart(StrategicData data, Color primary, Color secondary) {
    final maxSales = data.salesByHour.reduce((a, b) => a > b ? a : b);
    return _GlassCard(
      borderColor: primary.withValues(alpha: 0.2),
      padding: const EdgeInsets.all(20),
      child: SizedBox(
        height: 260,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Pico de Vendas por Hora',
              style: GoogleFonts.inter(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 20),
            Expanded(
              child: LineChart(
                  LineChartData(
                    gridData: FlGridData(
                      show: true,
                      drawVerticalLine: false,
                      horizontalInterval: 1000,
                      getDrawingHorizontalLine: (value) => FlLine(color: Colors.white10, strokeWidth: 1),
                    ),
                    titlesData: FlTitlesData(
                      show: true,
                      rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                      topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 30,
                          interval: 1,
                          getTitlesWidget: (value, meta) {
                            const style = TextStyle(color: Colors.white54, fontSize: 12);
                            final text = switch (value.toInt()) {
                              11 => '11h',
                              13 => '13h',
                              15 => '15h',
                              18 => '18h',
                              20 => '20h',
                              22 => '22h',
                              _ => '',
                            };
                            return SideTitleWidget(axisSide: meta.axisSide, child: Text(text, style: style));
                          },
                        ),
                      ),
                      leftTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          interval: 1000,
                          reservedSize: 42,
                          getTitlesWidget: (value, meta) => Text(
                            '${(value / 1000).toStringAsFixed(0)}k',
                            style: const TextStyle(color: Colors.white54, fontSize: 12),
                            textAlign: TextAlign.left,
                          ),
                        ),
                      ),
                    ),
                    borderData: FlBorderData(show: false),
                    minX: 11,
                    maxX: 23,
                    minY: 0,
                    maxY: maxSales > 1000 ? maxSales + 500 : 2000,
                    lineBarsData: [
                      LineChartBarData(
                        spots: [
                          for (int i = 11; i <= 23; i++)
                            FlSpot(i.toDouble(), data.salesByHour[i]),
                        ],
                        isCurved: true,
                        gradient: LinearGradient(colors: [secondary, primary]),
                        barWidth: 4,
                        isStrokeCapRound: true,
                        dotData: const FlDotData(show: false),
                        belowBarData: BarAreaData(
                          show: true,
                          gradient: LinearGradient(
                            colors: [secondary.withValues(alpha: 0.3), primary.withValues(alpha: 0.0)],
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
    );
  }

  Widget _buildCategoryChart(StrategicData data, Color primary, Color secondary) {
    return _GlassCard(
      borderColor: primary.withValues(alpha: 0.2),
      padding: const EdgeInsets.all(20),
      child: SizedBox(
        height: 260,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Faturamento por Categoria',
              style: GoogleFonts.inter(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 20),
            Expanded(
              child: Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: (data.categoryCarnes == 0 && data.categoryBebidas == 0 && data.categoryExtras == 0)
                          ? const Center(
                              child: Text('Nenhuma venda hoje', style: TextStyle(color: Colors.white54)),
                            )
                          : PieChart(
                              PieChartData(
                                sectionsSpace: 2,
                                centerSpaceRadius: 40,
                                sections: [
                                  if (data.categoryCarnes > 0)
                                    PieChartSectionData(
                                      color: primary,
                                      value: data.categoryCarnes,
                                      title: '${(data.categoryCarnes / data.totalRevenue * 100).toStringAsFixed(0)}%',
                                      radius: 50,
                                      titleStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white),
                                    ),
                                  if (data.categoryBebidas > 0)
                                    PieChartSectionData(
                                      color: secondary,
                                      value: data.categoryBebidas,
                                      title: '${(data.categoryBebidas / data.totalRevenue * 100).toStringAsFixed(0)}%',
                                      radius: 45,
                                      titleStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white),
                                    ),
                                  if (data.categoryExtras > 0)
                                    PieChartSectionData(
                                      color: Colors.white.withValues(alpha: 0.35),
                                      value: data.categoryExtras,
                                      title: '${(data.categoryExtras / data.totalRevenue * 100).toStringAsFixed(0)}%',
                                      radius: 40,
                                      titleStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white),
                                    ),
                                ],
                              ),
                            ),
                    ),
                    Expanded(
                      flex: 1,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _Indicator(color: primary, text: 'Carnes'),
                          const SizedBox(height: 8),
                          _Indicator(color: secondary, text: 'Bebidas'),
                          const SizedBox(height: 8),
                          _Indicator(color: Colors.white.withValues(alpha: 0.35), text: 'Extras'),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
    );
  }

  Widget _buildQuickLinks(BuildContext context, Color primary, Color secondary) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader(eyebrow: 'PDV', title: 'Gestão Rápida', primary: primary),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: _QuickLinkTile(
                label: 'Fiado',
                icon: Icons.account_balance_outlined,
                primary: primary,
                secondary: secondary,
                onTap: () => context.push('/grillflow/fiado'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _QuickLinkTile(
                label: 'Estoque',
                icon: Icons.inventory_2_outlined,
                primary: primary,
                secondary: secondary,
                onTap: () => context.push('/grillflow/estoque'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildReportsSection(BuildContext context, WidgetRef ref, Color primary) {
    final primaryColor = primary;

    final reports = [
      {'title': 'Resultado do mês', 'icon': Icons.insights_rounded, 'type': 'resultado'},
      {'title': 'Vendas', 'icon': Icons.point_of_sale, 'type': 'sales'},
      {'title': 'Por Produto', 'icon': Icons.fastfood, 'type': 'byProduct'},
      {'title': 'Cancelamentos', 'icon': Icons.cancel_presentation, 'type': 'cancellations'},
      {'title': 'Curva ABC', 'icon': Icons.sort, 'type': 'abc'},
      {'title': 'Mapa de Vendas', 'icon': Icons.map, 'type': 'salesMap'},
      {'title': 'Taxas Funcionário', 'icon': Icons.people, 'type': 'employeeFees'},
      {'title': 'Caixa', 'icon': Icons.account_balance_wallet, 'type': 'cashRegister'},
      {'title': 'Pagamentos', 'icon': Icons.payment, 'type': 'payments'},
      {'title': 'Produtos', 'icon': Icons.inventory_2, 'type': 'products'},
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader(eyebrow: 'EXPORTAR', title: 'Relatórios', primary: primary),
        const SizedBox(height: 14),
        LayoutBuilder(
          builder: (context, constraints) {
            int crossAxisCount = 2;
            if (constraints.maxWidth > 900) {
              crossAxisCount = 4;
            } else if (constraints.maxWidth > 560) {
              crossAxisCount = 3;
            }

            return GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: crossAxisCount,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                mainAxisExtent: 72,
              ),
              itemCount: reports.length,
              itemBuilder: (context, index) {
                final report = reports[index];
                final type = report['type'] as String;
                final title = report['title'] as String;
                return _ReportCard(
                  title: title,
                  icon: report['icon'] as IconData,
                  primaryColor: primaryColor,
                  onTap: () {
                    context.push(
                      type == 'resultado'
                          ? '/grillflow/resultado'
                          : '/grillflow/relatorio/$type?title=${Uri.encodeComponent(title)}',
                    );
                  },
                );
              },
            );
          },
        ),
      ],
    );
  }

  Widget _buildHeroCard(FinanceData data, Color primary, Color secondary) {
    final double margemLiquida = data.totalRevenue > 0
        ? ((data.totalRevenue - data.totalExpenses) / data.totalRevenue) * 100
        : 0;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: Alignment.bottomLeft,
          end: Alignment.topRight,
          colors: [
            primary.withValues(alpha: 0.42),
            secondary.withValues(alpha: 0.22),
            const Color(0xFF09090B),
          ],
        ),
        border: Border.all(color: primary.withValues(alpha: 0.35)),
        boxShadow: [
          BoxShadow(
            color: primary.withValues(alpha: 0.22),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: primary.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: primary.withValues(alpha: 0.35)),
                ),
                child: Text(
                  'RESUMO FINANCEIRO',
                  style: GoogleFonts.inter(
                    color: primary,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.2,
                  ),
                ),
              ),
              const Spacer(),
              IconButton(
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                icon: Icon(Icons.refresh_rounded, color: Colors.white.withValues(alpha: 0.7), size: 20),
                onPressed: _refreshAll,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            'Saldo em Caixa',
            style: GoogleFonts.inter(color: Colors.white70, fontSize: 14, fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: 6),
          ShaderMask(
            shaderCallback: (bounds) => LinearGradient(colors: [Colors.white, secondary]).createShader(bounds),
            blendMode: BlendMode.srcIn,
            child: Text(
              _currencyFormat.format(data.balance),
              style: GoogleFonts.inter(
                fontSize: 36,
                fontWeight: FontWeight.w900,
                letterSpacing: -1,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(height: 22),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.25),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
            ),
            child: Row(
              children: [
                Expanded(child: _buildMiniKpi('Receitas (Mês)', _currencyFormat.format(data.totalRevenue), true)),
                _heroDivider(),
                Expanded(child: _buildMiniKpi('Despesas (Mês)', _currencyFormat.format(data.totalExpenses), false)),
                _heroDivider(),
                Expanded(child: _buildMiniKpi('Margem Líquida', '${margemLiquida.toStringAsFixed(1)}%', margemLiquida >= 0)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _heroDivider() {
    return Container(
      width: 1,
      height: 36,
      margin: const EdgeInsets.symmetric(horizontal: 8),
      color: Colors.white.withValues(alpha: 0.15),
    );
  }

  Widget _buildMiniKpi(String label, String value, bool isPositive) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(color: Colors.white60, fontSize: 12),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            color: isPositive ? Colors.white : const Color(0xFFFF8A80),
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }



  Widget _buildBarChart(FinanceData data, Color primary) {
    double maxY = 100;
    for (var i = 0; i < 7; i++) {
      if (data.incomeChart[i] > maxY) maxY = data.incomeChart[i];
      if (data.expenseChart[i] > maxY) maxY = data.expenseChart[i];
    }
    maxY = maxY * 1.2;

    return _GlassCard(
      borderColor: primary.withValues(alpha: 0.2),
      padding: const EdgeInsets.all(20),
      child: SizedBox(
        height: 300,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.bar_chart_rounded, color: primary, size: 18),
                const SizedBox(width: 8),
                Text(
                  'Comparativo Semanal',
                  style: GoogleFonts.inter(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Expanded(
              child: BarChart(
                BarChartData(
                  alignment: BarChartAlignment.spaceAround,
                  maxY: maxY,
                  barTouchData: BarTouchData(enabled: false),
                  titlesData: FlTitlesData(
                    show: true,
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        getTitlesWidget: (double value, TitleMeta meta) {
                          const style = TextStyle(color: Colors.white54, fontWeight: FontWeight.bold, fontSize: 11);
                          String text = switch (value.toInt()) {
                            0 => 'Seg',
                            1 => 'Ter',
                            2 => 'Qua',
                            3 => 'Qui',
                            4 => 'Sex',
                            5 => 'Sáb',
                            6 => 'Dom',
                            _ => '',
                          };
                          return SideTitleWidget(axisSide: meta.axisSide, child: Text(text, style: style));
                        },
                      ),
                    ),
                    leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  ),
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    horizontalInterval: (maxY / 4) == 0 ? 1 : maxY / 4,
                    getDrawingHorizontalLine: (value) {
                      return FlLine(color: Colors.white10, strokeWidth: 1);
                    },
                  ),
                  borderData: FlBorderData(show: false),
                  barGroups: List.generate(7, (i) => _makeGroupData(i, data.incomeChart[i], data.expenseChart[i], primary)),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _Indicator(color: primary, text: 'Receitas'),
                const SizedBox(width: 16),
                const _Indicator(color: _kExpense, text: 'Despesas'),
              ],
            ),
          ],
        ),
      ),
    );
  }

  BarChartGroupData _makeGroupData(int x, double income, double expense, Color primary) {
    return BarChartGroupData(
      x: x,
      barRods: [
        BarChartRodData(
          toY: income,
          color: primary,
          width: 8,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
        ),
        BarChartRodData(
          toY: expense,
          color: _kExpense,
          width: 8,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
        ),
      ],
    );
  }

  Widget _buildRecentTransactions(FinanceData data, Color primary) {
    if (data.recentTransactions.isEmpty) {
      return _GlassCard(
        borderColor: primary.withValues(alpha: 0.15),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Text(
              'Nenhuma transação recente.',
              style: GoogleFonts.inter(color: Colors.white54),
            ),
          ),
        ),
      );
    }

    return Column(
      children: data.recentTransactions.map((tx) {
        final isIncome = tx.type == 'income';
        return _buildTransactionTile(
          icon: isIncome ? Icons.add_circle_outline : Icons.remove_circle_outline,
          title: tx.description.isNotEmpty ? tx.description : 'Transação',
          date: DateFormat('dd/MM HH:mm').format(tx.date),
          amount: _currencyFormat.format(tx.amount),
          isIncome: isIncome,
          primary: primary,
        );
      }).toList(),
    );
  }

  Widget _buildTransactionTile({
    required IconData icon,
    required String title,
    required String date,
    required String amount,
    required bool isIncome,
    required Color primary,
  }) {
    final accent = isIncome ? primary : _kExpense;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: _GlassCard(
        borderColor: accent.withValues(alpha: 0.15),
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: accent, size: 20),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.inter(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    date,
                    style: GoogleFonts.inter(color: Colors.white54, fontSize: 12),
                  ),
                ],
              ),
            ),
            Text(
              '${isIncome ? '+' : '-'} $amount',
              style: GoogleFonts.inter(
                color: accent,
                fontSize: 14,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GlassCard extends StatelessWidget {
  final Widget child;
  final Color borderColor;
  final EdgeInsetsGeometry padding;

  const _GlassCard({
    required this.child,
    this.borderColor = const Color(0x14FFFFFF),
    this.padding = const EdgeInsets.all(16),
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: BackdropFilter(
        filter: dart_ui.ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: const Color(0xFF16161C).withValues(alpha: 0.72),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: borderColor),
          ),
          child: child,
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String eyebrow;
  final String title;
  final Color primary;

  const _SectionHeader({
    required this.eyebrow,
    required this.title,
    required this.primary,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          eyebrow,
          style: GoogleFonts.inter(
            color: primary,
            fontSize: 10,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.4,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          title,
          style: GoogleFonts.inter(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }
}

class _QuickLinkTile extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color primary;
  final Color secondary;
  final VoidCallback onTap;

  const _QuickLinkTile({
    required this.label,
    required this.icon,
    required this.primary,
    required this.secondary,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                primary.withValues(alpha: 0.18),
                secondary.withValues(alpha: 0.08),
              ],
            ),
            border: Border.all(color: primary.withValues(alpha: 0.28)),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: primary, size: 22),
                const SizedBox(width: 10),
                Text(
                  label,
                  style: GoogleFonts.inter(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Indicator extends StatelessWidget {
  final Color color;
  final String text;

  const _Indicator({required this.color, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(width: 12, height: 12, decoration: BoxDecoration(shape: BoxShape.circle, color: color)),
        const SizedBox(width: 8),
        Text(text, style: const TextStyle(color: Colors.white70, fontSize: 13)),
      ],
    );
  }
}

class _ReportCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color primaryColor;
  final VoidCallback onTap;

  const _ReportCard({
    required this.title,
    required this.icon,
    required this.primaryColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        splashColor: primaryColor.withValues(alpha: 0.2),
        highlightColor: primaryColor.withValues(alpha: 0.1),
        child: Ink(
          decoration: BoxDecoration(
            color: const Color(0xFF16161C).withValues(alpha: 0.72),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: primaryColor.withValues(alpha: 0.2)),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: primaryColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, color: primaryColor, size: 18),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      height: 1.2,
                    ),
                  ),
                ),
                Icon(Icons.chevron_right, color: Colors.white.withValues(alpha: 0.35), size: 18),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
