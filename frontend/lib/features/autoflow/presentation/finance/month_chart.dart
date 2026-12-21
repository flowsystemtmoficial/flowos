import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

/// Barras por mês. Cada série lê uma chave numérica de cada linha do histórico.
class MonthChart extends StatelessWidget {
  const MonthChart({super.key, required this.rows, required this.series, required this.money});
  final List<Map<String, dynamic>> rows;
  final List<({String key, String label, Color color})> series;
  final String Function(num) money;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodySmall;
    return Column(
      children: [
        SizedBox(
          height: 200,
          child: BarChart(
            BarChartData(
              gridData: const FlGridData(show: false),
              borderData: FlBorderData(show: false),
              barTouchData: BarTouchData(
                touchTooltipData: BarTouchTooltipData(
                  fitInsideHorizontally: true,
                  fitInsideVertically: true,
                  getTooltipItem: (group, groupIndex, rod, rodIndex) => BarTooltipItem(
                    '${rows[group.x]['label']} · ${series[rodIndex].label}\n${money(rod.toY)}',
                    const TextStyle(color: Colors.white, fontSize: 12),
                  ),
                ),
              ),
              titlesData: FlTitlesData(
                leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 24,
                    getTitlesWidget: (value, meta) => Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(rows[value.toInt()]['label'] as String, style: style?.copyWith(fontSize: 10)),
                    ),
                  ),
                ),
              ),
              barGroups: [
                for (var i = 0; i < rows.length; i++)
                  BarChartGroupData(
                    x: i,
                    barsSpace: 2,
                    barRods: [
                      for (final s in series)
                        BarChartRodData(toY: (rows[i][s.key] as num).toDouble(), color: s.color, width: series.length > 1 ? 6 : 12),
                    ],
                  ),
              ],
            ),
          ),
        ),
        if (series.length > 1)
          Wrap(
            spacing: 12,
            children: [
              for (final s in series)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.square, size: 12, color: s.color),
                    const SizedBox(width: 4),
                    Text(s.label, style: style),
                  ],
                ),
            ],
          ),
      ],
    );
  }
}
