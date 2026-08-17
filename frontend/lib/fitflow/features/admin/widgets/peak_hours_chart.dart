import 'dart:ui';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

class PeakHoursChart extends StatelessWidget {
  const PeakHoursChart({super.key});

  @override
  Widget build(BuildContext context) {
    // Fake data for peak hours (6h to 22h)
    final barGroups = [
      _makeGroupData(0, 6, 20),
      _makeGroupData(1, 7, 50),
      _makeGroupData(2, 8, 80),
      _makeGroupData(3, 9, 60),
      _makeGroupData(4, 10, 40),
      _makeGroupData(5, 11, 30),
      _makeGroupData(6, 12, 45),
      _makeGroupData(7, 13, 35),
      _makeGroupData(8, 14, 25),
      _makeGroupData(9, 15, 30),
      _makeGroupData(10, 16, 50),
      _makeGroupData(11, 17, 75),
      _makeGroupData(12, 18, 100),
      _makeGroupData(13, 19, 90),
      _makeGroupData(14, 20, 70),
      _makeGroupData(15, 21, 40),
      _makeGroupData(16, 22, 15),
    ];

    return Container(
      height: 300,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: const Color(0xFF111827).withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.access_time_filled, color: Color(0xFFFF3366), size: 20),
                  SizedBox(width: 8),
                  Text(
                    'Horários de Pico (Hoje)',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      letterSpacing: -0.5,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              Expanded(
                child: BarChart(
                  BarChartData(
                    alignment: BarChartAlignment.spaceAround,
                    maxY: 100,
                    barTouchData: BarTouchData(
                      enabled: true,
                      touchTooltipData: BarTouchTooltipData(
                        getTooltipColor: (group) => Colors.black87,
                        getTooltipItem: (group, groupIndex, rod, rodIndex) {
                          return BarTooltipItem(
                            '${groupIndex + 6}h\n',
                            const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                            children: [
                              TextSpan(
                                text: '${rod.toY.toInt()}% de ocupação',
                                style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.normal),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                    titlesData: FlTitlesData(
                      show: true,
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          getTitlesWidget: (value, meta) {
                            if (value % 2 != 0) return const SizedBox.shrink(); // Show every 2 hours
                            return Padding(
                              padding: const EdgeInsets.only(top: 8.0),
                              child: Text(
                                '${value.toInt() + 6}h',
                                style: const TextStyle(color: Colors.white54, fontSize: 10),
                              ),
                            );
                          },
                          reservedSize: 28,
                        ),
                      ),
                      leftTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      topTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      rightTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                    ),
                    gridData: FlGridData(
                      show: true,
                      drawVerticalLine: false,
                      getDrawingHorizontalLine: (value) {
                        return FlLine(
                          color: Colors.white.withValues(alpha: 0.05),
                          strokeWidth: 1,
                          dashArray: [4, 4],
                        );
                      },
                    ),
                    borderData: FlBorderData(show: false),
                    barGroups: barGroups,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  BarChartGroupData _makeGroupData(int x, int hour, double y) {
    bool isPeak = y >= 80;
    return BarChartGroupData(
      x: x,
      barRods: [
        BarChartRodData(
          toY: y,
          color: isPeak ? const Color(0xFFFF3366) : const Color(0xFF00F0FF),
          width: 12,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
          backDrawRodData: BackgroundBarChartRodData(
            show: true,
            toY: 100,
            color: Colors.white.withValues(alpha: 0.05),
          ),
        ),
      ],
    );
  }
}
