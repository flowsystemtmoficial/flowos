import 'dart:ui';
import 'package:flutter/material.dart';

class BusinessHealthCard extends StatelessWidget {
  final int score;
  final List<String> insights;

  const BusinessHealthCard({
    super.key,
    required this.score,
    required this.insights,
  });

  @override
  Widget build(BuildContext context) {
    // Determinar a cor baseada no score
    Color healthColor;
    if (score >= 90) {
      healthColor = const Color(0xFF00F0FF); // Excellent (Azul Neon)
    } else if (score >= 70) {
      healthColor = const Color(0xFFFFC107); // Warning (Amarelo)
    } else {
      healthColor = const Color(0xFFFF3366); // Danger (Rosa/Vermelho)
    }

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: const Color(0xFF111827).withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.1),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: healthColor.withValues(alpha: 0.15),
            blurRadius: 20,
            spreadRadius: 2,
            offset: const Offset(0, 4),
          ),
        ],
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
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.health_and_safety_outlined,
                                color: Colors.white70,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'SAÚDE DO NEGÓCIO',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white.withValues(alpha: 0.7),
                                  letterSpacing: 1.5,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                '$score',
                                style: TextStyle(
                                  fontFamily: 'Montserrat',
                                  fontSize: 48,
                                  fontWeight: FontWeight.w800,
                                  color: healthColor,
                                  height: 1,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                '/ 100',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white.withValues(alpha: 0.5),
                                  height: 1.8,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            score >= 90
                                ? 'Excelente desempenho! Seu CT está saudável.'
                                : score >= 70
                                    ? 'Bom desempenho, mas com pontos de atenção.'
                                    : 'Atenção necessária em métricas vitais.',
                            style: const TextStyle(
                              fontSize: 14,
                              color: Colors.white,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Gráfico Circular de Progresso Simples
                    SizedBox(
                      width: 80,
                      height: 80,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          CircularProgressIndicator(
                            value: score / 100,
                            strokeWidth: 8,
                            backgroundColor: Colors.white.withValues(alpha: 0.05),
                            valueColor: AlwaysStoppedAnimation<Color>(healthColor),
                            strokeCap: StrokeCap.round,
                          ),
                          Center(
                            child: Icon(
                              score >= 90
                                  ? Icons.thumb_up_alt_outlined
                                  : score >= 70
                                      ? Icons.warning_amber_rounded
                                      : Icons.trending_down,
                              color: healthColor,
                              size: 32,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (insights.isNotEmpty) ...[
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Divider(color: Colors.white12, height: 1),
                  ),
                  Row(
                    children: [
                      const Icon(Icons.auto_awesome, color: Color(0xFFFFC107), size: 16),
                      const SizedBox(width: 8),
                      Text(
                        'INSIGHTS INTELIGENTES',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFFFFC107).withValues(alpha: 0.9),
                          letterSpacing: 1.2,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ...insights.map((insight) => Padding(
                        padding: const EdgeInsets.only(bottom: 8.0),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('•', style: TextStyle(color: Colors.white54, fontSize: 16)),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                insight,
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 14,
                                  height: 1.4,
                                ),
                              ),
                            ),
                          ],
                        ),
                      )),
                ]
              ],
            ),
          ),
        ),
      ),
    );
  }
}
