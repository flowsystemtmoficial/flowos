import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/widgets/flow_app_bar_title.dart';
import '../../../core/theme/flow_background.dart';

class ServicesHubScreen extends StatelessWidget {
  const ServicesHubScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return FlowBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded,
                color: Colors.white70),
            onPressed: () => context.pop(),
          ),
          title: const FlowAppBarTitle(
            title: 'Serviços',
            icon: Icons.content_cut,
            gradientColors: [Colors.purpleAccent, Colors.deepPurple],
          ),
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Subtítulo
                Text(
                  'O QUE DESEJA GERENCIAR?',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.35),
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.5,
                  ),
                ),
                const SizedBox(height: 20),

                // Cards
                _HubCard(
                  title: 'Serviços',
                  subtitle: 'Gerencie cortes, barbas e tratamentos',
                  eyebrow: 'GERENCIAR SERVIÇOS',
                  coverPath: 'assets/capas/barberflow/cover_servicos.png',
                  glowColor: const Color(0xFFEC4899), // Magenta/Rosa Neon
                  onTap: () => context.push('/members/services/list'),
                ),
                const SizedBox(height: 16),
                _HubCard(
                  title: 'Categorias',
                  subtitle: 'Organize seus serviços por categoria',
                  eyebrow: 'ORGANIZAÇÃO POR CATEGORIAS',
                  coverPath: 'assets/capas/barberflow/cover_categorias.png',
                  glowColor: const Color(0xFFA855F7), // Roxo Neon
                  onTap: () => context.push('/members/services/categories'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ── Card de hub (Design Command Center) ───────────────────────────────────────
class _HubCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final String eyebrow;
  final String coverPath;
  final Color glowColor;
  final VoidCallback onTap;

  const _HubCard({
    required this.title,
    required this.subtitle,
    required this.eyebrow,
    required this.coverPath,
    required this.glowColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12.0, sigmaY: 12.0),
        child: Container(
          height: 160,
          decoration: BoxDecoration(
            color: const Color(0xFF16161C).withValues(alpha: 0.85), // Fundo preto escuro translúcido
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.06), // Borda cinza suave
              width: 1.0,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.2), // Sombra escura
                blurRadius: 15,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Stack(
            children: [
              // Imagem de capa com Fade à direita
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
                        coverPath,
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
                    onTap: onTap,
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
                                  eyebrow,
                                  style: GoogleFonts.inter(
                                    color: glowColor,
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 1.5,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                // Título Principal
                                Text(
                                  title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.inter(
                                    color: Colors.white,
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: -0.2,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                // Descrição do Módulo
                                Text(
                                  subtitle,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.inter(
                                    color: Colors.white.withValues(alpha: 0.6),
                                    fontSize: 12,
                                    fontWeight: FontWeight.w400,
                                    height: 1.3,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 16),
                          // Chevron à direita iluminado na cor do glow
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: glowColor.withValues(alpha: 0.1),
                              border: Border.all(
                                color: glowColor.withValues(alpha: 0.15),
                                width: 1,
                              ),
                            ),
                            child: Icon(
                              Icons.chevron_right_rounded,
                              color: glowColor,
                              size: 20,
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

