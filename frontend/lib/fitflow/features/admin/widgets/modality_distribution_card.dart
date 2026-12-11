import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';

class ModalityDistributionCard extends StatelessWidget {
  final int martialArtsOnlyCount;
  final int bodybuildingOnlyCount;
  final int bothCount;

  const ModalityDistributionCard({
    super.key,
    required this.martialArtsOnlyCount,
    required this.bodybuildingOnlyCount,
    required this.bothCount,
  });

  @override
  Widget build(BuildContext context) {
    final total = martialArtsOnlyCount + bodybuildingOnlyCount + bothCount;
    final double martialArtsPercentage = total > 0 ? (martialArtsOnlyCount / total) * 100 : 0;
    final double bodybuildingPercentage = total > 0 ? (bodybuildingOnlyCount / total) * 100 : 0;
    final double bothPercentage = total > 0 ? (bothCount / total) * 100 : 0;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: const Color(0xFF111827).withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.1),
          width: 1,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.pie_chart_outline,
                      color: Colors.white70,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'DISTRIBUIÇÃO DE ALUNOS',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Colors.white.withValues(alpha: 0.7),
                        letterSpacing: 1.5,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                SizedBox(
                  height: 180,
                  child: Row(
                    children: [
                      Expanded(
                        flex: 5,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            PieChart(
                              PieChartData(
                                pieTouchData: PieTouchData(enabled: false),
                                sectionsSpace: 4,
                                centerSpaceRadius: 45,
                                sections: [
                                  if (martialArtsPercentage > 0 || total == 0)
                                    PieChartSectionData(
                                      color: const Color(0xFF00F0FF),
                                      value: total == 0 ? 33.3 : martialArtsPercentage,
                                      title: '',
                                      radius: 20,
                                      badgeWidget: _Badge(
                                        'assets/images/martial-art.png',
                                        size: 32,
                                        borderColor: const Color(0xFF00F0FF),
                                      ),
                                      badgePositionPercentageOffset: 1.1,
                                    ),
                                  if (bodybuildingPercentage > 0 || total == 0)
                                    PieChartSectionData(
                                      color: const Color(0xFFFF3366),
                                      value: total == 0 ? 33.3 : bodybuildingPercentage,
                                      title: '',
                                      radius: 20,
                                      badgeWidget: _Badge(
                                        'assets/images/bodybuilding.png',
                                        size: 32,
                                        borderColor: const Color(0xFFFF3366),
                                      ),
                                      badgePositionPercentageOffset: 1.1,
                                    ),
                                  if (bothPercentage > 0 || total == 0)
                                    PieChartSectionData(
                                      color: const Color(0xFFFFC107),
                                      value: total == 0 ? 33.4 : bothPercentage,
                                      title: '',
                                      radius: 20,
                                      badgeWidget: _Badge(
                                        'star', // Pass 'star' to trigger the Icon logic
                                        size: 32,
                                        borderColor: const Color(0xFFFFC107),
                                      ),
                                      badgePositionPercentageOffset: 1.1,
                                    ),
                                ],
                              ),
                            ),
                            Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  total.toString(),
                                  style: const TextStyle(
                                    fontFamily: 'Montserrat',
                                    fontSize: 28,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                    height: 1.0,
                                  ),
                                ),
                                const Text(
                                  'Total',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.white54,
                                  ),
                                ),
                              ],
                            )
                          ],
                        ),
                      ),
                      const SizedBox(width: 24),
                      Expanded(
                        flex: 4,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildLegend(
                              color: const Color(0xFF00F0FF),
                              title: 'Artes Marciais',
                              percentage: martialArtsPercentage,
                            ),
                            const SizedBox(height: 8),
                            _buildLegend(
                              color: const Color(0xFFFF3366),
                              title: 'Musculação',
                              percentage: bodybuildingPercentage,
                            ),
                            const SizedBox(height: 8),
                            _buildLegend(
                              color: const Color(0xFFFFC107),
                              title: 'Ambos',
                              percentage: bothPercentage,
                            ),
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
      ),
    );
  }

  Widget _buildLegend({
    required Color color,
    required String title,
    required double percentage,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: color.withValues(alpha: 0.5),
                    blurRadius: 4,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 14,
                  color: Colors.white70,
                  fontWeight: FontWeight.w500,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          '${percentage.toStringAsFixed(1)}%',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
      ],
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge(
    this.assetName, {
    required this.size,
    required this.borderColor,
  });
  final String assetName;
  final double size;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    // If the assetName doesn't contain 'assets', it means we want to use an Icon instead (for the star)
    final isIcon = assetName == 'star';

    return AnimatedContainer(
      duration: PieChart.defaultDuration,
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: const Color(0xFF09090B),
        shape: BoxShape.circle,
        border: Border.all(
          color: borderColor,
          width: 2,
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withValues(alpha: .5),
            offset: const Offset(3, 3),
            blurRadius: 3,
          ),
        ],
      ),
      padding: EdgeInsets.all(size * .15),
      child: Center(
        child: isIcon 
            ? Icon(Icons.star_rounded, color: borderColor, size: size * 0.6)
            : Image.asset(
                assetName,
                color: borderColor,
              ),
      ),
    );
  }
}
