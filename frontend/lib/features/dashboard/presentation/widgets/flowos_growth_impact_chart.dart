import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

class FlowOSGrowthImpactChart extends StatelessWidget {
  final double cac; // Custo de Aquisição (Total de Despesas)
  final double mrr; // Monthly Recurring Revenue * Margin
  final double setupFee;

  const FlowOSGrowthImpactChart({
    super.key,
    required this.cac,
    required this.mrr,
    this.setupFee = 0.0,
  });

  @override
  Widget build(BuildContext context) {
    // Calcula os pontos (spots) para cada taxa de crescimento (2, 5, 10 clientes/mês)
    List<FlSpot> getSpots(double growthRate) {
      return List.generate(60, (index) {
        final double t = (index + 1).toDouble();
        // Fórmula cumulativa: T * G * (Setup - CAC) + [T * (T - 1) / 2] * G * MRR
        final double val = t * growthRate * (setupFee - cac) +
            (t * (t - 1) / 2) * growthRate * mrr;
        return FlSpot(t, val);
      });
    }

    final spots2 = getSpots(2);
    final spots5 = getSpots(5);
    final spots10 = getSpots(10);

    // Calcula os limites de Y para enquadrar o gráfico
    double maxVal = 1000.0;
    double minVal = -1000.0;

    for (int i = 0; i < 60; i++) {
      final v2 = spots2[i].y;
      final v5 = spots5[i].y;
      final v10 = spots10[i].y;

      if (v2 > maxVal) maxVal = v2;
      if (v5 > maxVal) maxVal = v5;
      if (v10 > maxVal) maxVal = v10;

      if (v2 < minVal) minVal = v2;
      if (v5 < minVal) minVal = v5;
      if (v10 < minVal) minVal = v10;
    }

    maxVal = maxVal * 1.1;
    minVal = minVal * 1.1;

    // Se os limites forem muito próximos de zero, força um valor mínimo para evitar erros de renderização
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
            'Impacto do Crescimento Acelerado no Fluxo de Caixa',
            style: TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          const Text(
            'Simulação de caixa acumulado da empresa ao longo de 60 meses dependendo do ritmo de aquisição.',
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
                        final rate = barSpot.barIndex == 0
                            ? '2 novos/mês'
                            : barSpot.barIndex == 1
                                ? '5 novos/mês'
                                : '10 novos/mês';
                        return LineTooltipItem(
                          'Mês ${barSpot.x.toInt()}: R\$ ${barSpot.y.toStringAsFixed(2)} ($rate)',
                          const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                        );
                      }).toList();
                    },
                  ),
                ),
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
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
                      interval: 10,
                      getTitlesWidget: (value, meta) {
                        if (value < 1 || value > 60) return const SizedBox.shrink();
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
                    spots: spots2,
                    isCurved: true,
                    color: Colors.blueAccent,
                    barWidth: 3,
                    isStrokeCapRound: true,
                    dotData: const FlDotData(show: false),
                    belowBarData: BarAreaData(show: false),
                  ),
                  LineChartBarData(
                    spots: spots5,
                    isCurved: true,
                    color: Colors.redAccent,
                    barWidth: 3,
                    isStrokeCapRound: true,
                    dotData: const FlDotData(show: false),
                    belowBarData: BarAreaData(show: false),
                  ),
                  LineChartBarData(
                    spots: spots10,
                    isCurved: true,
                    color: Colors.green,
                    barWidth: 3,
                    isStrokeCapRound: true,
                    dotData: const FlDotData(show: false),
                    belowBarData: BarAreaData(show: false),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 16,
            runSpacing: 8,
            children: [
              _buildLegend(Colors.blueAccent, 'Crescimento: 2 novos clientes/mês'),
              _buildLegend(Colors.redAccent, 'Crescimento: 5 novos clientes/mês'),
              _buildLegend(Colors.green, 'Crescimento: 10 novos clientes/mês'),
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
