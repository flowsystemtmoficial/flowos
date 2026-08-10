import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

class FlowOSCashFlowChart extends StatelessWidget {
  final double cac; // Custo de Aquisição (Total de Despesas)
  final double mrr; // Monthly Recurring Revenue * Margin
  final double setupFee;
  final double marginPercent;

  const FlowOSCashFlowChart({
    super.key,
    required this.cac,
    required this.mrr,
    required this.marginPercent,
    this.setupFee = 0.0,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 300,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1F2833).withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Fluxo de Caixa - Cliente Único (Projeção 12 Meses | Margem: ${(marginPercent * 100).toStringAsFixed(0)}%)',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          Expanded(
            child: BarChart(
              BarChartData(
                alignment: BarChartAlignment.spaceAround,
                maxY: (mrr * 1.5) < 100 ? 100 : (mrr * 1.5),
                minY: (setupFee - cac) * 1.2 > -100 ? -100 : (setupFee - cac) * 1.2,
                barTouchData: BarTouchData(
                  enabled: true,
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipColor: (group) => Colors.blueGrey.shade900,
                    getTooltipItem: (group, groupIndex, rod, rodIndex) {
                      return BarTooltipItem(
                        'R\$ ${rod.toY.toStringAsFixed(2)}',
                        const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                      );
                    },
                  ),
                ),
                titlesData: FlTitlesData(
                  show: true,
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (double value, TitleMeta meta) {
                        return Padding(
                          padding: const EdgeInsets.only(top: 8.0),
                          child: Text(
                            'M${value.toInt() + 1}',
                            style: const TextStyle(color: Colors.white70, fontSize: 10),
                          ),
                        );
                      },
                    ),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 40,
                      getTitlesWidget: (value, meta) {
                        if (value == 0) return const SizedBox.shrink();
                        return Text(
                          '${value >= 0 ? '+' : ''}${value.toInt()}',
                          style: const TextStyle(color: Colors.white54, fontSize: 10),
                          textAlign: TextAlign.right,
                        );
                      },
                    ),
                  ),
                  rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                ),
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  getDrawingHorizontalLine: (value) {
                    if (value == 0) {
                      return const FlLine(color: Colors.white54, strokeWidth: 1.5);
                    }
                    return FlLine(color: Colors.white.withValues(alpha: 0.1), strokeWidth: 1);
                  },
                ),
                borderData: FlBorderData(show: false),
                barGroups: List.generate(12, (index) {
                  double yValue;
                  Color barColor;
                  
                  if (index == 0) {
                    // Mês 1: Receita do Setup Fee - CAC
                    yValue = setupFee - cac;
                    barColor = yValue >= 0 ? Colors.green : Colors.redAccent;
                  } else {
                    // Mês 2-12: Assinatura * Margem (Positivo)
                    yValue = mrr;
                    barColor = Colors.green;
                  }

                  return BarChartGroupData(
                    x: index,
                    barRods: [
                      BarChartRodData(
                        fromY: 0,
                        toY: yValue,
                        color: barColor,
                        width: 16,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ],
                  );
                }),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _buildLegend(Colors.green, 'Assinaturas * Margem'),
              const SizedBox(width: 16),
              _buildLegend(Colors.redAccent, 'Custo de Aquisição (CAC)'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLegend(Color color, String text) {
    return Row(
      children: [
        Container(width: 12, height: 12, color: color),
        const SizedBox(width: 4),
        Text(text, style: const TextStyle(color: Colors.white70, fontSize: 10)),
      ],
    );
  }
}
