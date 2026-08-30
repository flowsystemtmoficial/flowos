import 'dart:ui';
import 'package:flutter/material.dart';
import 'grill_theme.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/widgets/flow_header.dart';
import 'providers/grill_reports_provider.dart';

const _kBackground = Color(0xFF0B0C10);
const _kSurface = Color(0xFF1F2833);

class GrillReportsScreen extends ConsumerWidget {
  const GrillReportsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reportsAsync = ref.watch(grillReportsProvider);
    final primary = grillPrimary(context);
    final secondary = grillSecondary(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: const FlowHeader(
        title: 'Visão Estratégica',
        icon: Icons.bar_chart_rounded,
        automaticallyImplyLeading: false,
      ),
      body: reportsAsync.when(
        data: (data) => SingleChildScrollView(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildKpiRow(data),
              const SizedBox(height: 24),
              _buildSalesChart(data, primary, secondary),
              const SizedBox(height: 24),
              _buildCategoryChart(data, primary, secondary),
              const SizedBox(height: 120),
            ],
          ),
        ),
        loading: () => Center(
          child: CircularProgressIndicator(color: primary),
        ),
        error: (err, stack) => Center(
          child: Text('Erro ao carregar dados: $err', style: const TextStyle(color: Colors.white)),
        ),
      ),
    );
  }

  Widget _buildKpiRow(StrategicData data) {
    final NumberFormat currencyFormat = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');
    
    return LayoutBuilder(
      builder: (context, constraints) {
        final isMobile = constraints.maxWidth < 600;
        if (isMobile) {
          return Column(
            children: [
              Row(
                children: [
                  Expanded(child: _buildKpiCard('Faturamento', currencyFormat.format(data.totalRevenue), '', true)),
                  const SizedBox(width: 16),
                  Expanded(child: _buildKpiCard('Ticket Médio', currencyFormat.format(data.ticketMedio), '', true)),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(child: _buildKpiCard('Clientes', '${data.customersServed}', '', true)),
                  const SizedBox(width: 16),
                  Expanded(child: _buildKpiCard('Tempo Médio', '45 min', '', true)),
                ],
              ),
            ],
          );
        } else {
          return Row(
            children: [
              Expanded(child: _buildKpiCard('Faturamento (Hoje)', currencyFormat.format(data.totalRevenue), '', true)),
              const SizedBox(width: 16),
              Expanded(child: _buildKpiCard('Ticket Médio', currencyFormat.format(data.ticketMedio), '', true)),
              const SizedBox(width: 16),
              Expanded(child: _buildKpiCard('Clientes Atendidos', '${data.customersServed}', '', true)),
              const SizedBox(width: 16),
              Expanded(child: _buildKpiCard('Tempo de Mesa', '45 min', '', true)),
            ],
          );
        }
      },
    );
  }

  Widget _buildKpiCard(String title, String value, String variation, bool isPositive) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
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
                style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              if (variation.isNotEmpty)
                Row(
                  children: [
                    Icon(
                      isPositive ? Icons.trending_up : Icons.trending_down,
                      color: isPositive ? Colors.greenAccent : Colors.redAccent,
                      size: 16,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      variation,
                      style: TextStyle(
                        color: isPositive ? Colors.greenAccent : Colors.redAccent,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const Text(
                      ' vs ontem',
                      style: TextStyle(color: Colors.white38, fontSize: 12),
                    ),
                  ],
                )
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSalesChart(StrategicData data, Color primary, Color secondary) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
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
                      getDrawingHorizontalLine: (value) {
                        return FlLine(
                          color: Colors.white10,
                          strokeWidth: 1,
                        );
                      },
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
                            String text = '';
                            switch (value.toInt()) {
                              case 11: text = '11h'; break;
                              case 13: text = '13h'; break;
                              case 15: text = '15h'; break;
                              case 18: text = '18h'; break;
                              case 20: text = '20h'; break;
                              case 22: text = '22h'; break;
                            }
                            return SideTitleWidget(axisSide: meta.axisSide, child: Text(text, style: style));
                          },
                        ),
                      ),
                      leftTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          interval: 1000,
                          reservedSize: 42,
                          getTitlesWidget: (value, meta) {
                            return Text(
                              '${(value / 1000).toStringAsFixed(0)}k',
                              style: const TextStyle(color: Colors.white54, fontSize: 12),
                              textAlign: TextAlign.left,
                            );
                          },
                        ),
                      ),
                    ),
                    borderData: FlBorderData(show: false),
                    minX: 11,
                    maxX: 23,
                    minY: 0,
                    maxY: data.salesByHour.reduce((a, b) => a > b ? a : b) > 1000 
                        ? (data.salesByHour.reduce((a, b) => a > b ? a : b) + 500) 
                        : 2000,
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
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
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
                              child: Text(
                                'Nenhuma venda hoje',
                                style: TextStyle(color: Colors.white54),
                              ),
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
