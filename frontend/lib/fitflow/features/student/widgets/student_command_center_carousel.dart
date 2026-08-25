import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/widgets/glass_container.dart';
import 'weekly_goal_card.dart';
import 'ranking_card.dart';
import 'graduation_progress.dart';

class StudentCommandCenterCarousel extends ConsumerWidget {
  final double padding;

  const StudentCommandCenterCarousel({
    super.key,
    required this.padding,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Lista de avisos mockados do CT
    final announcements = [
      {
        'title': 'Novo Professor de BJJ',
        'desc': 'Mestre Carlos Silva assume as turmas de terça e quinta.',
        'icon': Icons.person_add_rounded,
        'color': Colors.blueAccent,
      },
      {
        'title': 'Exame de Faixa',
        'desc': 'As inscrições para o exame de dezembro estão abertas!',
        'icon': Icons.military_tech_rounded,
        'color': Colors.orangeAccent,
      },
      {
        'title': 'Seminário de Muay Thai',
        'desc': 'Não perca o seminário técnico com o Grão-Mestre em 15/11.',
        'icon': Icons.sports_martial_arts_rounded,
        'color': Colors.redAccent,
      },
    ];

    return SizedBox(
      height: 220,
      child: ListView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: EdgeInsets.symmetric(horizontal: padding),
        children: [
          // CARD 1: Meta da Semana
          Container(
            width: 320,
            margin: const EdgeInsets.only(right: 16),
            child: const WeeklyGoalCard(classesAttendedThisWeek: 2),
          ),

          // CARD 2: Ranking do Mês
          Container(
            width: 320,
            margin: const EdgeInsets.only(right: 16),
            child: const RankingCard(),
          ),

          // CARD 3: Progresso de Graduação
          Container(
            width: 320,
            margin: const EdgeInsets.only(right: 16),
            child: const GraduationProgress(),
          ),

          // CARDS 4+: Avisos Individuais do CT
          ...announcements.map((item) => _buildAnnouncementCard(context, item)),
        ],
      ),
    );
  }

  Widget _buildAnnouncementCard(BuildContext context, Map<String, dynamic> item) {
    final title = item['title'] as String;
    final desc = item['desc'] as String;
    final icon = item['icon'] as IconData;
    final color = item['color'] as Color;

    return Container(
      width: 320,
      margin: const EdgeInsets.only(right: 16),
      child: GlassContainer(
        borderRadius: BorderRadius.circular(24),
        mobileWebBgColor: const Color(0xFF16161C),
        nativeBgColor: const Color(0xFF16161C).withValues(alpha: 0.85),
        blurSigma: 12.0,
        border: Border.all(
          color: color.withValues(alpha: 0.15),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            // Header do Card
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(Icons.campaign_rounded, color: color, size: 16),
                    const SizedBox(width: 8),
                    Text(
                      'AVISO DO CT',
                      style: GoogleFonts.inter(
                        color: Colors.white70,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.0,
                      ),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'Novidade',
                    style: TextStyle(
                      color: color,
                      fontSize: 8,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),

            // Conteúdo (Título e Descrição)
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.outfit(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    desc,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      color: Colors.white.withValues(alpha: 0.65),
                      fontSize: 12,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // Rodapé do Card
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: color, size: 16),
                ),
                const Spacer(),
                Text(
                  'Ver detalhes',
                  style: GoogleFonts.inter(
                    color: color,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(width: 4),
                Icon(Icons.chevron_right_rounded, color: color, size: 14),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
