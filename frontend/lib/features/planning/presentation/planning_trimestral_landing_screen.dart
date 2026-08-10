import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/widgets/flow_header.dart';

class PlanningTrimestralLandingScreen extends ConsumerWidget {
  const PlanningTrimestralLandingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const cycleColor = Color(0xFF3B82F6); // Azul Neon
    
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: FlowHeader(
        title: 'Planejamento Trimestral',
        icon: Icons.pie_chart_outline_rounded,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white),
          onPressed: () => context.pop(),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: cycleColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: cycleColor.withOpacity(0.3)),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: cycleColor.withOpacity(0.2),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.pie_chart_outline_rounded, color: cycleColor, size: 32),
                  ),
                  const SizedBox(width: 24),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '3 meses (Q1, Q2...)',
                          style: GoogleFonts.inter(
                            color: cycleColor,
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.2,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'OKRs Táticos e Iniciativas Chave',
                          style: GoogleFonts.inter(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 40),
            Text(
              'Escolha a visualização',
              style: GoogleFonts.inter(
                color: Colors.white54,
                fontSize: 14,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 16),
            
            // Card de OKRs e Agrupamentos
            _buildActionCard(
              context: context,
              icon: Icons.flag_rounded,
              title: 'OKRs e Agrupamentos',
              description: 'Gerencie os Objetivos Táticos e Resultados-Chave do Trimestre, agrupados por departamento ou tema.',
              color: cycleColor,
              route: '/admin/planning/trimestral/okrs',
            ),
            const SizedBox(height: 16),
            
            // Card de Projetos
            _buildActionCard(
              context: context,
              icon: Icons.rocket_launch_rounded,
              title: 'Projetos Trimestrais',
              description: 'Iniciativas que possuem início, meio e fim, responsáveis por movimentar os OKRs.',
              color: const Color(0xFF10B981), // Verde para diferenciar um pouco
              route: '/admin/planning/trimestral/projects',
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionCard({
    required BuildContext context,
    required IconData icon,
    required String title,
    required String description,
    required Color color,
    required String route,
  }) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => context.push(route),
            child: Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.03),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white.withOpacity(0.1)),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: color.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: color.withOpacity(0.3)),
                    ),
                    child: Icon(icon, color: color, size: 32),
                  ),
                  const SizedBox(width: 24),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: GoogleFonts.inter(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          description,
                          style: GoogleFonts.inter(
                            color: Colors.white54,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  const Icon(Icons.chevron_right_rounded, color: Colors.white54, size: 32),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
