import 'dart:ui' as dart_ui;
import 'package:flutter/material.dart';
import 'grill_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/config/app_config.dart';

import '../../../core/widgets/flow_header.dart';
import 'grill_theme.dart';
import 'providers/grill_finance_provider.dart';
import 'providers/grill_reports_provider.dart';

const _kBackground = Color(0xFF0B0C10);
const _kSurface = Color(0xFF1F2833);
const _kGreen = Color(0xFF00E676);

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

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: const FlowHeader(
        title: 'Financeiro',
        icon: Icons.account_balance_wallet_rounded,
        automaticallyImplyLeading: false,
      ),
      body: financeState.when(
        data: (financeData) => RefreshIndicator(
          onRefresh: _refreshAll,
          color: primary,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildHeroCard(financeData),
                const SizedBox(height: 24),
                reportsState.when(
                  data: (strategic) => Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildKpiRow(strategic),
                      const SizedBox(height: 24),
                      _buildSalesChart(strategic, primary, secondary),
                      const SizedBox(height: 24),
                      _buildCategoryChart(strategic, primary, secondary),
                      const SizedBox(height: 32),
                    ],
                  ),
                  loading: () => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 32),
                    child: Center(child: CircularProgressIndicator(color: primary)),
                  ),
                  error: (_, __) => const SizedBox.shrink(),
                ),
                _buildBarChart(financeData),
                const SizedBox(height: 32),
                _buildRecentTransactions(financeData),
                const SizedBox(height: 32),
                _buildReportsSection(context, ref),
                const SizedBox(height: 32),
                _buildQuickLinks(context, ref),
                const SizedBox(height: 120),
              ],
            ),
          ),
        ),
        loading: () => const Center(child: CircularProgressIndicator(color: _kGreen)),
        error: (err, stack) => Center(child: Text('Erro ao carregar finanças: $err', style: const TextStyle(color: Colors.white))),
      ),
    );
  }

  Widget _buildKpiRow(StrategicData data) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isMobile = constraints.maxWidth < 600;
        if (isMobile) {
          return Column(
            children: [
              Row(
                children: [
                  Expanded(child: _buildKpiCard('Faturamento (Hoje)', _currencyFormat.format(data.totalRevenue))),
                  const SizedBox(width: 16),
                  Expanded(child: _buildKpiCard('Ticket Médio', _currencyFormat.format(data.ticketMedio))),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(child: _buildKpiCard('Clientes', '${data.customersServed}')),
                  const SizedBox(width: 16),
                  Expanded(child: _buildKpiCard('Tempo de Mesa', '45 min')),
                ],
              ),
            ],
          );
        }
        return Row(
          children: [
            Expanded(child: _buildKpiCard('Faturamento (Hoje)', _currencyFormat.format(data.totalRevenue))),
            const SizedBox(width: 16),
            Expanded(child: _buildKpiCard('Ticket Médio', _currencyFormat.format(data.ticketMedio))),
            const SizedBox(width: 16),
            Expanded(child: _buildKpiCard('Clientes Atendidos', '${data.customersServed}')),
            const SizedBox(width: 16),
            Expanded(child: _buildKpiCard('Tempo de Mesa', '45 min')),
          ],
        );
      },
    );
  }

  Widget _buildKpiCard(String title, String value) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: BackdropFilter(
        filter: dart_ui.ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF161B22).withValues(alpha: 0.6),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(color: Colors.white54, fontSize: 13, fontWeight: FontWeight.w600),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 8),
              Text(
                value,
                style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSalesChart(StrategicData data, Color primary, Color secondary) {
    final maxSales = data.salesByHour.reduce((a, b) => a > b ? a : b);
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: BackdropFilter(
        filter: dart_ui.ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          height: 300,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: const Color(0xFF161B22).withValues(alpha: 0.6),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Pico de Vendas por Hora',
                style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 24),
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
      ),
    );
  }

  Widget _buildCategoryChart(StrategicData data, Color primary, Color secondary) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: BackdropFilter(
        filter: dart_ui.ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          height: 300,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: const Color(0xFF161B22).withValues(alpha: 0.6),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Faturamento por Categoria',
                style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 24),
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
                                      color: Colors.blueAccent,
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
                          const _Indicator(color: Colors.blueAccent, text: 'Extras'),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildQuickLinks(BuildContext context, WidgetRef ref) {
    final primary = ref.watch(appConfigProvider).primaryColor;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Gestão PDV', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => context.push('/grillflow/fiado'),
                icon: Icon(Icons.account_balance_outlined, color: primary),
                label: const Text('Fiado', style: TextStyle(color: Colors.white)),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => context.push('/grillflow/estoque'),
                icon: Icon(Icons.inventory_2_outlined, color: primary),
                label: const Text('Estoque', style: TextStyle(color: Colors.white)),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildReportsSection(BuildContext context, WidgetRef ref) {
    final appConfig = ref.watch(appConfigProvider);
    final primaryColor = appConfig.primaryColor;

    final reports = [
      {'title': 'Relatório de Vendas', 'icon': Icons.point_of_sale, 'type': 'sales'},
      {'title': 'Relatório de Vendas por Produto', 'icon': Icons.fastfood, 'type': 'byProduct'},
      {'title': 'Relatório de Cancelamento de Vendas', 'icon': Icons.cancel_presentation, 'type': 'cancellations'},
      {'title': 'Curva ABC das Vendas', 'icon': Icons.sort, 'type': 'abc'},
      {'title': 'Mapa de Vendas', 'icon': Icons.map, 'type': 'salesMap'},
      {'title': 'Relatório de Taxas por Funcionário', 'icon': Icons.people, 'type': 'employeeFees'},
      {'title': 'Relatório de Caixa', 'icon': Icons.account_balance_wallet, 'type': 'cashRegister'},
      {'title': 'Relatório de Pagamentos', 'icon': Icons.payment, 'type': 'payments'},
      {'title': 'Relatório de Produtos', 'icon': Icons.inventory_2, 'type': 'products'},
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Relatórios',
          style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, constraints) {
            int crossAxisCount = 2;
            if (constraints.maxWidth > 800) {
              crossAxisCount = 4;
            } else if (constraints.maxWidth > 500) {
              crossAxisCount = 3;
            }

            return GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: crossAxisCount,
                crossAxisSpacing: 16,
                mainAxisSpacing: 16,
                childAspectRatio: 1.1,
              ),
              itemCount: reports.length,
              itemBuilder: (context, index) {
                final report = reports[index];
                return _ReportCard(
                  title: report['title'] as String,
                  icon: report['icon'] as IconData,
                  primaryColor: primaryColor,
                  onTap: () {
                    context.push('/grillflow/relatorio/${report['type']}', extra: report['title']);
                  },
                );
              },
            );
          },
        ),
      ],
    );
  }

  Widget _buildHeroCard(FinanceData data) {
    final double margemLiquida = data.totalRevenue > 0
        ? ((data.totalRevenue - data.totalExpenses) / data.totalRevenue) * 100
        : 0;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          colors: [Color(0xFF0A3D2F), Color(0xFF075E4D), Color(0xFF1A8C6F)],
          begin: Alignment.bottomLeft,
          end: Alignment.topRight,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF075E4D).withValues(alpha: 0.4),
            blurRadius: 15,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Saldo em Caixa',
                style: TextStyle(color: Colors.white70, fontSize: 16, fontWeight: FontWeight.w500),
              ),
              IconButton(
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                icon: const Icon(Icons.refresh, color: Colors.white70, size: 20),
                onPressed: _refreshAll,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            _currencyFormat.format(data.balance),
            style: const TextStyle(color: Colors.white, fontSize: 36, fontWeight: FontWeight.bold, letterSpacing: -1),
          ),
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _buildMiniKpi('Receitas (Mês)', _currencyFormat.format(data.totalRevenue), true),
              Container(width: 1, height: 40, color: Colors.white24),
              _buildMiniKpi('Despesas (Mês)', _currencyFormat.format(data.totalExpenses), false),
              Container(width: 1, height: 40, color: Colors.white24),
              _buildMiniKpi('Margem Líquida', '${margemLiquida.toStringAsFixed(1)}%', margemLiquida >= 0),
            ],
          ),
        ],
      ),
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



  Widget _buildBarChart(FinanceData data) {
    double maxY = 100;
    for (var i = 0; i < 7; i++) {
      if (data.incomeChart[i] > maxY) maxY = data.incomeChart[i];
      if (data.expenseChart[i] > maxY) maxY = data.expenseChart[i];
    }
    // Add 20% padding
    maxY = maxY * 1.2;

    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: Container(
        height: 320,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: const Color(0xFF161B22).withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Receitas vs Despesas (Semana)',
                  style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                ),
                Icon(Icons.more_horiz, color: Colors.white54),
              ],
            ),
            const SizedBox(height: 24),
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
                          const style = TextStyle(color: Colors.white54, fontWeight: FontWeight.bold, fontSize: 12);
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
                  barGroups: List.generate(7, (i) => _makeGroupData(i, data.incomeChart[i], data.expenseChart[i])),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _Indicator(color: _kGreen, text: 'Receitas'),
                SizedBox(width: 16),
                _Indicator(color: Colors.redAccent, text: 'Despesas'),
              ],
            ),
          ],
        ),
      ),
    );
  }

  BarChartGroupData _makeGroupData(int x, double income, double expense) {
    return BarChartGroupData(
      x: x,
      barRods: [
        BarChartRodData(
          toY: income,
          color: _kGreen,
          width: 8,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
        ),
        BarChartRodData(
          toY: expense,
          color: Colors.redAccent,
          width: 8,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
        ),
      ],
    );
  }

  Widget _buildRecentTransactions(FinanceData data) {
    if (data.recentTransactions.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 32),
        child: Center(
          child: Text('Nenhuma transação recente.', style: TextStyle(color: Colors.white54)),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Transações Recentes',
          style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 16),
        ...data.recentTransactions.map((tx) {
          final isIncome = tx.type == 'income';
          return _buildTransactionTile(
            icon: isIncome ? Icons.add_circle_outline : Icons.remove_circle_outline,
            title: tx.description.isNotEmpty ? tx.description : 'Transação',
            date: DateFormat('dd/MM HH:mm').format(tx.date),
            amount: _currencyFormat.format(tx.amount),
            isIncome: isIncome,
          );
        }),
      ],
    );
  }

  Widget _buildTransactionTile({
    required IconData icon,
    required String title,
    required String date,
    required String amount,
    required bool isIncome,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF161B22).withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: (isIncome ? _kGreen : Colors.redAccent).withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: isIncome ? _kGreen : Colors.redAccent, size: 20),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                Text(
                  date,
                  style: const TextStyle(color: Colors.white54, fontSize: 13),
                ),
              ],
            ),
          ),
          Text(
            '${isIncome ? '+' : '-'} $amount',
            style: TextStyle(
              color: isIncome ? _kGreen : Colors.redAccent,
              fontSize: 15,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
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
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: BackdropFilter(
        filter: dart_ui.ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            splashColor: primaryColor.withValues(alpha: 0.2),
            highlightColor: primaryColor.withValues(alpha: 0.1),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF161B22).withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: primaryColor.withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      icon,
                      color: primaryColor,
                      size: 32,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
