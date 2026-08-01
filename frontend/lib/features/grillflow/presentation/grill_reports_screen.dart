import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/flow_header.dart';

const _kBackground = Color(0xFF0B0C10);
const _kSurface = Color(0xFF1F2833);
const _kBrasa = Color(0xFFFF4500);
const _kAmbar = Color(0xFFFFB300);

class GrillReportsScreen extends StatefulWidget {
  const GrillReportsScreen({super.key});

  @override
  State<GrillReportsScreen> createState() => _GrillReportsScreenState();
}

class _GrillReportsScreenState extends State<GrillReportsScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: const FlowHeader(
        title: 'Visão Estratégica',
        icon: Icons.bar_chart_rounded,
        automaticallyImplyLeading: false,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildKpiRow(),
            const SizedBox(height: 24),
            _buildSalesChart(),
            const SizedBox(height: 24),
            _buildCategoryChart(),
            const SizedBox(height: 120),
          ],
        ),
      ),
    );
  }

  Widget _buildKpiRow() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isMobile = constraints.maxWidth < 600;
        if (isMobile) {
          return Column(
            children: [
              Row(
                children: [
                  Expanded(child: _buildKpiCard('Faturamento', 'R\$ 3.450', '+12%', true)),
                  const SizedBox(width: 16),
                  Expanded(child: _buildKpiCard('Ticket Médio', 'R\$ 125', '+5%', true)),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(child: _buildKpiCard('Clientes', '142', '-2%', false)),
                  const SizedBox(width: 16),
                  Expanded(child: _buildKpiCard('Tempo Médio', '45 min', '-5%', true)),
                ],
              ),
            ],
          );
        } else {
          return Row(
            children: [
              Expanded(child: _buildKpiCard('Faturamento (Hoje)', 'R\$ 3.450,00', '+12%', true)),
              const SizedBox(width: 16),
              Expanded(child: _buildKpiCard('Ticket Médio', 'R\$ 125,50', '+5%', true)),
              const SizedBox(width: 16),
              Expanded(child: _buildKpiCard('Clientes Atendidos', '142', '-2%', false)),
              const SizedBox(width: 16),
              Expanded(child: _buildKpiCard('Tempo de Mesa', '45 min', '-5%', true)),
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
            color: const Color(0xFF161B22).withOpacity(0.6),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withOpacity(0.05)),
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

  Widget _buildSalesChart() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          height: 300,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: const Color(0xFF161B22).withOpacity(0.6),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white.withOpacity(0.05)),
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
                    maxY: 4000,
                    lineBarsData: [
                      LineChartBarData(
                        spots: const [
                          FlSpot(11, 200),
                          FlSpot(12, 1200),
                          FlSpot(13, 2500),
                          FlSpot(14, 1800),
                          FlSpot(15, 800),
                          FlSpot(16, 500),
                          FlSpot(18, 1100),
                          FlSpot(19, 2100),
                          FlSpot(20, 3200),
                          FlSpot(21, 3800),
                          FlSpot(22, 2800),
                          FlSpot(23, 1000),
                        ],
                        isCurved: true,
                        gradient: const LinearGradient(colors: [_kAmbar, _kBrasa]),
                        barWidth: 4,
                        isStrokeCapRound: true,
                        dotData: const FlDotData(show: false),
                        belowBarData: BarAreaData(
                          show: true,
                          gradient: LinearGradient(
                            colors: [_kAmbar.withOpacity(0.3), _kBrasa.withOpacity(0.0)],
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

  Widget _buildCategoryChart() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          height: 300,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: const Color(0xFF161B22).withOpacity(0.6),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white.withOpacity(0.05)),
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
                      child: PieChart(
                        PieChartData(
                          sectionsSpace: 2,
                          centerSpaceRadius: 40,
                          sections: [
                            PieChartSectionData(
                              color: _kBrasa,
                              value: 55,
                              title: '55%',
                              radius: 50,
                              titleStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white),
                            ),
                            PieChartSectionData(
                              color: _kAmbar,
                              value: 25,
                              title: '25%',
                              radius: 45,
                              titleStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white),
                            ),
                            PieChartSectionData(
                              color: Colors.blueAccent,
                              value: 20,
                              title: '20%',
                              radius: 40,
                              titleStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const Expanded(
                      flex: 1,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _Indicator(color: _kBrasa, text: 'Carnes'),
                          SizedBox(height: 8),
                          _Indicator(color: _kAmbar, text: 'Bebidas'),
                          SizedBox(height: 8),
                          _Indicator(color: Colors.blueAccent, text: 'Extras'),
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
