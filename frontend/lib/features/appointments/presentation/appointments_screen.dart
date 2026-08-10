import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/flow_background.dart';
import '../../../core/config/app_config.dart';
import '../../../core/widgets/flow_header.dart';
import 'package:google_fonts/google_fonts.dart';

class AppointmentsScreen extends ConsumerWidget {
  const AppointmentsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appConfig = ref.watch(appConfigProvider);
    final primaryColor = appConfig.primaryColor;

    final screenWidth = MediaQuery.of(context).size.width;
    double padding = screenWidth >= 600 ? 30.0 : 20.0;
    
    final bool isWeb = screenWidth >= 900;
    final int crossAxisCount = isWeb ? 3 : 1;
    final double cardHeight = isWeb ? 220.0 : 160.0;
    
    final double gridWidth = screenWidth - (padding * 2);
    final double totalSpacing = (crossAxisCount - 1) * 16.0;
    final double cellWidth = (gridWidth - totalSpacing) / crossAxisCount;
    final double childAspectRatio = cellWidth / cardHeight;

    final modules = [
      _AppointModule(
        title: 'Visão Diária',
        subtitle: 'Gerencie os horários do dia atual',
        eyebrow: 'AGENDA DIÁRIA',
        route: '/appointments/calendar?view=day',
        glowColor: primaryColor,
        imagePath: 'assets/capas/barberflow/cover_diaria.jpg',
      ),
      _AppointModule(
        title: 'Visão Semanal',
        subtitle: 'Acompanhe a agenda de toda a semana',
        eyebrow: 'AGENDA SEMANAL',
        route: '/appointments/calendar?view=week',
        glowColor: const Color(0xFFA855F7), // Roxo Neon
        imagePath: 'assets/capas/barberflow/cover_semanal.jpg',
      ),
      _AppointModule(
        title: 'Visão Mensal',
        subtitle: 'Visualize os compromissos do mês',
        eyebrow: 'AGENDA MENSAL',
        route: '/appointments/calendar?view=month',
        glowColor: const Color(0xFF10B981), // Verde Esmeralda
        imagePath: 'assets/capas/barberflow/cover_mensal.jpg',
      ),
    ];

    return FlowBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: FlowHeader(
          title: "Agendamentos",
          icon: Icons.event_note,
          automaticallyImplyLeading: true,
        ),
        body: SafeArea(
          child: CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: EdgeInsets.all(padding),
                sliver: SliverGrid(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: crossAxisCount,
                    crossAxisSpacing: 16.0,
                    mainAxisSpacing: 16.0,
                    childAspectRatio: childAspectRatio,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final mod = modules[index];
                      return _buildCard(context, mod);
                    },
                    childCount: modules.length,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCard(BuildContext context, _AppointModule mod) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12.0, sigmaY: 12.0),
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFF16161C).withValues(alpha: 0.85),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.06),
              width: 1.0,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.2),
                blurRadius: 15,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Stack(
            children: [
              // Imagem de capa com Fade à direita
              if (mod.imagePath != null)
                Positioned.fill(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: FractionallySizedBox(
                      widthFactor: 0.7,
                      child: ShaderMask(
                        shaderCallback: (rect) {
                          return LinearGradient(
                            begin: Alignment.centerRight,
                            end: Alignment.centerLeft,
                            colors: [
                              Colors.black.withValues(alpha: 0.55), // Imagem nítida mas não ofuscante
                              Colors.transparent,
                            ],
                          ).createShader(rect);
                        },
                        blendMode: BlendMode.dstIn,
                        child: Image.asset(
                          mod.imagePath!,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                  ),
                ),
              // InkWell interativo
              Positioned.fill(
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () => context.push(mod.route),
                    borderRadius: BorderRadius.circular(24),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 22.0, vertical: 20.0),
                      child: Row(
                        children: [
                          // Conteúdo de Textos
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                // Eyebrow neon superior
                                Text(
                                  mod.eyebrow,
                                  style: GoogleFonts.inter(
                                    color: mod.glowColor,
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 1.5,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  mod.title,
                                  style: GoogleFonts.inter(
                                    color: Colors.white,
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: -0.5,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  mod.subtitle,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.inter(
                                    color: Colors.white.withValues(alpha: 0.6),
                                    fontSize: 11,
                                    fontWeight: FontWeight.w400,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          // Botão seta direcional à direita
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.05),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.1),
                                width: 1.0,
                              ),
                            ),
                            child: Icon(
                              Icons.arrow_forward_ios,
                              size: 14,
                              color: Colors.white.withValues(alpha: 0.5),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AppointModule {
  final String title;
  final String subtitle;
  final String eyebrow;
  final String route;
  final Color glowColor;
  final String? imagePath;

  _AppointModule({
    required this.title,
    required this.subtitle,
    required this.eyebrow,
    required this.route,
    required this.glowColor,
    this.imagePath,
  });
}
