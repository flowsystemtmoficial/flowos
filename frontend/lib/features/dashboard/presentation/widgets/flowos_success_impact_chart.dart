import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

class FlowOSSuccessImpactChart extends StatelessWidget {
  final double cac; // Custo de Aquisição (Total de Despesas)
  final double mrr; // Monthly Recurring Revenue * Margin
  final double setupFee;

  const FlowOSSuccessImpactChart({
    super.key,
    required this.cac,
    required this.mrr,
    this.setupFee = 0.0,
  });

  @override
  Widget build(BuildContext context) {
    // Calcula a curva de caixa cumulativa com a transição de crescimento (M1-M24: 1 cl/mês, M25-M42: 5 cl/mês)
    final List<FlSpot> spots = [];
    double cumulative = 0.0;
    int activeClients = 0;

    for (int t = 1; t <= 42; t++) {
      final double growthRate = (t <= 24) ? 1.0 : 5.0;

      // Fluxo líquido do mês t
      final double acquisitionFlow = growthRate * (setupFee - cac);
      final double recurringFlow = activeClients * mrr;
      final double netFlow = acquisitionFlow + recurringFlow;

      cumulative += netFlow;
      spots.add(FlSpot(t.toDouble(), cumulative));

      // Novos clientes adicionados viram ativos para os próximos meses
      activeClients += growthRate.toInt();
    }

    // Calcula os limites de Y
    double maxVal = 1000.0;
    double minVal = -1000.0;

    for (var spot in spots) {
      if (spot.y > maxVal) maxVal = spot.y;
      if (spot.y < minVal) minVal = spot.y;
    }

    maxVal = maxVal * 1.1;
    minVal = minVal * 1.1;

    if (maxVal - minVal < 10) {
      maxVal = 100.0;
      minVal = -100.0;
    }

    return Container(
      height: 380,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: const Color(0xFF1F2833).withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Impacto do Sucesso: Curva de Crescimento (Tração)',
            style: TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          const Text(
            'Demonstração da Armadilha de Crescimento (J-Curve Dupla). Aceleração de 1 p/ 5 clientes/mês no Mês 25.',
            style: TextStyle(color: Colors.white54, fontSize: 12),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          Expanded(
            child: LineChart(
              LineChartData(
                maxY: maxVal,
                minY: minVal,
                lineTouchData: LineTouchData(
                  enabled: true,
                  touchTooltipData: LineTouchTooltipData(
                    getTooltipColor: (touchedSpot) => Colors.blueGrey.shade900,
                    getTooltipItems: (List<LineBarSpot> touchedSpots) {
                      return touchedSpots.map((barSpot) {
                        final phase = barSpot.x <= 24 ? 'Fase 1 (1/mês)' : 'Fase 2 (5/mês)';
                        return LineTooltipItem(
                          'Mês ${barSpot.x.toInt()}: R\$ ${barSpot.y.toStringAsFixed(2)} ($phase)',
                          const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                        );
                      }).toList();
                    },
                  ),
                ),
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: true,
                  checkToShowVerticalLine: (value) => value == 24, // Linha vertical marcando a transição
                  getDrawingVerticalLine: (value) => const FlLine(
                    color: Colors.purpleAccent,
                    strokeWidth: 1.5,
                    dashArray: [5, 5],
                  ),
                  getDrawingHorizontalLine: (value) {
                    if (value == 0) {
                      return const FlLine(color: Colors.white54, strokeWidth: 1.5);
                    }
                    return FlLine(color: Colors.white.withValues(alpha: 0.05), strokeWidth: 1);
                  },
                ),
                titlesData: FlTitlesData(
                  show: true,
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      interval: 6,
                      getTitlesWidget: (value, meta) {
                        if (value < 1 || value > 42) return const SizedBox.shrink();
                        return Padding(
                          padding: const EdgeInsets.only(top: 8.0),
                          child: Text(
                            'M${value.toInt()}',
                            style: const TextStyle(color: Colors.white70, fontSize: 10),
                          ),
                        );
                      },
                    ),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 70,
                      getTitlesWidget: (value, meta) {
                        if (value == 0) return const SizedBox.shrink();

                        String formatted = '';
                        if (value.abs() >= 1000000) {
                          formatted = '${(value / 1000000).toStringAsFixed(1)}M';
                        } else if (value.abs() >= 1000) {
                          formatted = '${(value / 1000).toStringAsFixed(0)}k';
                        } else {
                          formatted = value.toStringAsFixed(0);
                        }

                        return Text(
                          'R\$ $formatted',
                          style: const TextStyle(color: Colors.white54, fontSize: 10),
                          textAlign: TextAlign.right,
                        );
                      },
                    ),
                  ),
                  rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                ),
                borderData: FlBorderData(show: false),
                lineBarsData: [
                  LineChartBarData(
                    spots: spots,
                    isCurved: true,
                    color: Colors.purpleAccent,
                    barWidth: 3.5,
                    isStrokeCapRound: true,
                    dotData: const FlDotData(show: false),
                    belowBarData: BarAreaData(show: false),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _buildLegend(Colors.purpleAccent, 'Curva de Sucesso (Transição de Crescimento: 1 ➔ 5 clientes/mês)'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLegend(Color color, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 16,
          height: 3,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(1.5),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          text,
          style: const TextStyle(color: Colors.white70, fontSize: 11),
        ),
      ],
    );
  }
}
