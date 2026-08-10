import 'dart:ui';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

class RevenueEvolutionChart extends StatelessWidget {
  final List<double> revenueData;
  final List<String> labels;
  const RevenueEvolutionChart({super.key, required this.revenueData, required this.labels});

  @override
  Widget build(BuildContext context) {
    double maxRevenue = 1000.0;
    for (var val in revenueData) {
      if (val > maxRevenue) maxRevenue = val;
    }
    final calculatedMaxY = (maxRevenue * 1.2).ceilToDouble();

    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12.0, sigmaY: 12.0),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: const Color(0xFF09090B),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: const Color(0xFF1F2937),
              width: 1.0,
            ),
          ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "Evolução (Últimos 6 meses)",
            style: TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 32),
          SizedBox(
            height: 240, // Deixei ligeiramente mais alto para combinar melhor ao lado da pizza na web
            child: LineChart(
              LineChartData(
                minY: 0,
                maxY: calculatedMaxY,
                lineTouchData: LineTouchData(
                  enabled: true,
                  touchTooltipData: LineTouchTooltipData(
                    getTooltipColor: (touchedSpot) => const Color(0xFF0B0C10),
                    getTooltipItems: (touchedSpots) {
                      return touchedSpots.map((LineBarSpot touchedSpot) {
                        return LineTooltipItem(
                          'R\$ ${(touchedSpot.y).toInt()}',
                          const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                        );
                      }).toList();
                    },
                  ),
                ),
                titlesData: FlTitlesData(
                  show: true,
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: _bottomTitles,
                      reservedSize: 30,
                    ),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 45,
                      getTitlesWidget: _leftTitles,
                    ),
                  ),
                  topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                ),
                gridData: FlGridData(
                  show: true,
                  checkToShowHorizontalLine: (value) => value % (calculatedMaxY / 3).ceil() == 0,
                  getDrawingHorizontalLine: (value) => FlLine(
                    color: Colors.white.withValues(alpha: 0.1),
                    strokeWidth: 1,
                  ),
                  drawVerticalLine: false,
                ),
                borderData: FlBorderData(show: false),
                lineBarsData: [
                  LineChartBarData(
                    spots: List.generate(revenueData.length, (index) {
                      return FlSpot(index.toDouble(), revenueData[index]);
                    }),
                    isCurved: true,
                    color: const Color(0xFF00F0FF), // Neon Cyan
                    barWidth: 4,
                    isStrokeCapRound: true,
                    dotData: FlDotData(
                      show: true,
                      getDotPainter: (spot, percent, barData, index) =>
                          FlDotCirclePainter(
                            radius: 5,
                            color: const Color(0xFF0B0C10),
                            strokeWidth: 2,
                            strokeColor: const Color(0xFF00F0FF),
                          ),
                    ),
                    belowBarData: BarAreaData(
                      show: true,
                      color: const Color(0xFF00F0FF).withValues(alpha: 0.15),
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

  Widget _bottomTitles(double value, TitleMeta meta) {
    const style = TextStyle(color: Colors.white54, fontSize: 12, fontWeight: FontWeight.bold);
    final index = value.toInt();
    final text = (index >= 0 && index < labels.length) ? labels[index] : '';
    return SideTitleWidget(
      axisSide: meta.axisSide,
      space: 10,
      child: Text(text, style: style),
    );
  }

  Widget _leftTitles(double value, TitleMeta meta) {
    if (value == 0) return const SizedBox.shrink();
    return SideTitleWidget(
      axisSide: meta.axisSide,
      space: 10,
      child: Text(
        '${(value / 1000).toInt()}k',
        style: const TextStyle(color: Colors.white54, fontSize: 12, fontWeight: FontWeight.bold),
      ),
    );
  }
}
