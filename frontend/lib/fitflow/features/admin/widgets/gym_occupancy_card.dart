import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';

class GymOccupancyCard extends StatelessWidget {
  final int currentOccupancy; // Percentage 0-100
  
  const GymOccupancyCard({
    super.key, 
    this.currentOccupancy = 68, // Fake default
  });

  @override
  Widget build(BuildContext context) {
    final isHigh = currentOccupancy >= 80;
    final primaryColor = isHigh ? const Color(0xFFFF3366) : const Color(0xFF00F0FF);
    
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
              Row(
                children: [
                  Icon(Icons.directions_run, color: primaryColor, size: 20),
                  const SizedBox(width: 8),
                  const Text(
                    'Lotação Atual',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      letterSpacing: -0.5,
                    ),
                  ),
                ],
              ),
              const Spacer(),
              Center(
                child: SizedBox(
                  height: 160,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      PieChart(
                        PieChartData(
                          sectionsSpace: 0,
                          centerSpaceRadius: 60,
                          startDegreeOffset: 270,
                          sections: [
                            PieChartSectionData(
                              color: primaryColor,
                              value: currentOccupancy.toDouble(),
                              title: '',
                              radius: 12,
                            ),
                            PieChartSectionData(
                              color: Colors.white.withValues(alpha: 0.05),
                              value: (100 - currentOccupancy).toDouble(),
                              title: '',
                              radius: 12,
                            ),
                          ],
                        ),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '$currentOccupancy%',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 32,
                              fontWeight: FontWeight.bold,
                              fontFamily: 'Montserrat',
                            ),
                          ),
                          Text(
                            isHigh ? 'Alta' : 'Tranquila',
                            style: TextStyle(
                              color: primaryColor,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const Spacer(),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Check-ins Hoje:',
                    style: TextStyle(color: Colors.white54, fontSize: 12),
                  ),
                  Text(
                    '248 alunos', // Fake data
                    style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: currentOccupancy / 100,
                  backgroundColor: Colors.white.withValues(alpha: 0.05),
                  valueColor: AlwaysStoppedAnimation<Color>(primaryColor),
                  minHeight: 4,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
