import 'dart:ui';
import 'package:flutter/material.dart';
import '../graduation_journey_page.dart';
import '../../../core/config/client_config.dart';

class GraduationProgress extends StatelessWidget {
  const GraduationProgress({super.key});

  @override
  Widget build(BuildContext context) {
    // Simulating graduation data (this should come from backend)
    const currentBelt = 'Branca';
    const nextBelt = 'Azul';
    const progress = 0.65; // 65% progress
    const classesAttended = 26;
    const classesNeeded = 40;

    return GestureDetector(
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute(builder: (context) => const GraduationJourneyPage()),
        );
      },
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.03),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: Colors.white.withValues(alpha: 0.08), width: 1.2),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.15),
                  blurRadius: 20,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'GRADUAÇÃO',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.4),
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.5,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: ClientConfig.primaryColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: ClientConfig.primaryColor.withValues(alpha: 0.15), width: 1),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.auto_awesome_rounded, size: 12, color: ClientConfig.primaryColor),
                          const SizedBox(width: 6),
                          Text(
                            'Ver Jornada',
                            style: TextStyle(color: ClientConfig.primaryColor, fontSize: 10, fontWeight: FontWeight.w900),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _buildBeltIndicator(currentBelt),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Icon(Icons.arrow_forward_ios_rounded, color: Colors.white.withValues(alpha: 0.1), size: 16),
                    ),
                    _buildBeltIndicator(nextBelt, isNext: true),
                  ],
                ),
                const SizedBox(height: 32),
                Stack(
                  children: [
                    Container(
                      height: 10,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.05),
                        borderRadius: BorderRadius.circular(5),
                      ),
                    ),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        return AnimatedContainer(
                          duration: const Duration(milliseconds: 1000),
                          curve: Curves.easeOutCubic,
                          height: 10,
                          width: constraints.maxWidth * progress,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [ClientConfig.primaryColor, ClientConfig.secondaryColor],
                            ),
                            borderRadius: BorderRadius.circular(5),
                            boxShadow: [
                              BoxShadow(
                                color: ClientConfig.primaryColor.withValues(alpha: 0.3),
                                blurRadius: 10,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    RichText(
                      text: TextSpan(
                        children: [
                          const TextSpan(
                            text: '$classesAttended',
                            style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold),
                          ),
                          TextSpan(
                            text: ' de $classesNeeded aulas',
                            style: TextStyle(color: Colors.white.withValues(alpha: 0.4), fontSize: 12, fontWeight: FontWeight.w500),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      '${(progress * 100).toInt()}%',
                      style: TextStyle(
                        color: ClientConfig.primaryColor, 
                        fontSize: 15, 
                        fontWeight: FontWeight.w900,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBeltIndicator(String beltName, {bool isNext = false}) {
    final beltColor = _getBeltColor(beltName);
    return Column(
      children: [
        Container(
          width: 50,
          height: 12,
          decoration: BoxDecoration(
            color: beltColor,
            borderRadius: BorderRadius.circular(3),
            border: Border.all(color: Colors.white.withValues(alpha: 0.2), width: 1),
            boxShadow: [
              if (!isNext)
                BoxShadow(
                  color: beltColor.withValues(alpha: 0.4),
                  blurRadius: 12,
                  spreadRadius: -2,
                ),
            ],
          ),
          child: Center(
            child: Container(
              width: 12,
              height: 12,
              color: Colors.black.withValues(alpha: 0.8),
              margin: const EdgeInsets.only(left: 25),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          beltName.toUpperCase(),
          style: TextStyle(
            color: isNext ? Colors.white.withValues(alpha: 0.3) : Colors.white,
            fontSize: 10,
            fontWeight: FontWeight.w900,
            letterSpacing: 0.5,
          ),
        ),
      ],
    );
  }

  Color _getBeltColor(String beltName) {
    switch (beltName.toLowerCase()) {
      case 'branca': return Colors.white;
      case 'azul': return Colors.blueAccent;
      case 'roxa': return Colors.purple;
      case 'marrom': return Colors.brown;
      case 'preta': return Colors.black;
      default: return Colors.white;
    }
  }
}

