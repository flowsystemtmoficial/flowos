import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

class FlowOSCumulativeCashFlowChart extends StatelessWidget {
  final double cac; // Custo de Aquisição (Total de Despesas)
  final double mrr; // Monthly Recurring Revenue * Margin
  final double setupFee;

  const FlowOSCumulativeCashFlowChart({
    super.key,
    required this.cac,
    required this.mrr,
    this.setupFee = 0.0,
  });

  @override
  Widget build(BuildContext context) {
    // Calcula os valores cumulativos para os 12 meses
    final List<double> cumulativeValues = List.generate(12, (index) {
      // Mês 1 (index 0) = setupFee - cac
      // Mês i (index i-1) = (setupFee - cac) + (index * mrr)
      return (setupFee - cac) + (index * mrr);
    });

    // Encontra o maior e menor valor para definir a escala do gráfico
    double maxVal = 100.0;
    double minVal = -100.0;

    for (var val in cumulativeValues) {
      if (val > maxVal) maxVal = val;
      if (val < minVal) minVal = val;
    }

    // Margens de folga para os limites do gráfico
    maxVal = maxVal * 1.2;
    minVal = minVal * 1.2;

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
          const Text(
            'Fluxo de Caixa Cumulativo (Payback)',
            style: TextStyle(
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
                maxY: maxVal,
                minY: minVal,
                barTouchData: BarTouchData(
                  enabled: true,
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipColor: (group) => Colors.blueGrey.shade900,
                    getTooltipItem: (group, groupIndex, rod, rodIndex) {
                      return BarTooltipItem(
                        'Acumulado: R\$ ${rod.toY.toStringAsFixed(2)}',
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
                      reservedSize: 45,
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
                  final yValue = cumulativeValues[index];
                  final barColor = yValue >= 0 ? Colors.green : Colors.redAccent;

                  return BarChartGroupData(
                    x: index,
                    barRods: [
                      BarChartRodData(
                        fromY: 0,
                        toY: yValue,
                        color: barColor,
                        width: 14,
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
              _buildLegend(Colors.green, 'Lucro Acumulado'),
              const SizedBox(width: 16),
              _buildLegend(Colors.redAccent, 'Prejuízo Acumulado'),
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
