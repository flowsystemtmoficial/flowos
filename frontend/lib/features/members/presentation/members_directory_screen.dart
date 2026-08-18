import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import '../../../core/widgets/flow_app_bar_title.dart';
import '../../../core/theme/flow_background.dart';
import '../../dashboard/presentation/agenda_os_plans_provider.dart';
import '../../../core/config/dynamic_config_service.dart';
import '../../../core/auth/business_localization.dart';

class MembersDirectoryScreen extends ConsumerWidget {
  const MembersDirectoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mediaQuery = MediaQuery.of(context);
    final screenWidth = mediaQuery.size.width;
    double padding = 16.0;

    if (screenWidth >= 900) {
      padding = 40.0;
    } else if (screenWidth >= 600) {
      padding = 30.0;
    }

    final bool isWeb = screenWidth >= 900;
    final int crossAxisCount = isWeb ? 2 : 1;
    final double cardHeight = isWeb ? 220.0 : 160.0;

    // Calcula o aspect ratio dinamicamente para fixar a altura do card
    final double gridWidth = screenWidth - (padding * 2);
    final double totalSpacing = (crossAxisCount - 1) * 16.0;
    final double cellWidth = (gridWidth - totalSpacing) / crossAxisCount;
    final double childAspectRatio = cellWidth / cardHeight;

    final activePlan = ref.watch(agendaOsPlanProvider);
    final loc = ref.watch(businessLocalizationProvider);

    final modules = [
      _DirectoryItem(
        title: 'Clientes',
        subtitle: 'Histórico, contatos e fidelização',
        eyebrow: 'BASE DE CLIENTES',
        route: '/members/directory/list/cliente',
        glowColor: const Color(0xFF00F0FF), // Ciano
        coverPath: 'assets/capas/barberflow/membros_clientes.jpg',
        isPush: true,
      ),
      _DirectoryItem(
        title: loc.barbersText,
        subtitle: loc.teamSubtitle,
        eyebrow: loc.isTattoo ? 'EQUIPE DO ESTÚDIO' : 'EQUIPE DA BARBEARIA',
        route: '/members/directory/list/barbeiro',
        glowColor: const Color(0xFFA855F7), // Roxo
        coverPath: loc.isTattoo 
            ? 'assets/capas/tattooflow/membros_barbeiros.jpg'
            : 'assets/capas/barberflow/membros_barbeiros.jpg',
        isPush: true,
      ),
      _DirectoryItem(
        title: 'Admins',
        subtitle: 'Parâmetros e permissões de acesso',
        eyebrow: 'ADMINISTRAÇÃO DO SISTEMA',
        route: '/members/directory/list/admin',
        glowColor: const Color(0xFFE57373), // Coral/Vermelho
        coverPath: 'assets/capas/barberflow/membros_admins.jpg',
        isPush: true,
      ),
    ];

    final featuresMap = ref.watch(agendaOsFeaturesProvider);
    final basicPlanOnlyBarbers = featuresMap?['basicPlanOnlyBarbers'] as bool? ?? true;

    final filteredModules = (activePlan == AgendaOsPlan.appointmentsOnly && basicPlanOnlyBarbers)
        ? modules.where((m) => m.route == '/members/directory/list/barbeiro').toList()
        : modules;

    return FlowBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          title: FlowAppBarTitle(
            title: loc.isTattoo ? 'Artistas & Equipe' : 'Membros', 
            icon: Icons.people_outline, 
            gradientColors: const [Colors.purpleAccent, Colors.deepPurple],
          ),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back, color: Colors.white),
            onPressed: () => context.pop(),
          ),
        ),
        body: SafeArea(
          child: GridView.builder(
            padding: EdgeInsets.symmetric(horizontal: padding, vertical: 16),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: crossAxisCount,
              crossAxisSpacing: 16.0,
              mainAxisSpacing: 16.0,
              childAspectRatio: childAspectRatio,
            ),
            itemCount: filteredModules.length,
            itemBuilder: (context, index) {
              final mod = filteredModules[index];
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
                                      Colors.black.withValues(alpha: 0.55),
                                      Colors.transparent,
                                    ],
                                  ).createShader(rect);
                                },
                                blendMode: BlendMode.dstIn,
                                child: Image.asset(
                                  mod.coverPath,
                                  fit: BoxFit.cover,
                                  errorBuilder: (context, error, stackTrace) =>
                                      Container(color: Colors.transparent),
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
                              onTap: () {
                                if (mod.isPush) {
                                  context.push(mod.route);
                                } else {
                                  context.go(mod.route);
                                }
                              },
                              borderRadius: BorderRadius.circular(24),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 22.0,
                                  vertical: 20.0,
                                ),
                                child: Row(
                                  children: [
                                    // Conteúdo de Textos
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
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
                                          const SizedBox(height: 8),
                                          // Título Principal
                                          Text(
                                            mod.title,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: GoogleFonts.inter(
                                              color: Colors.white,
                                              fontSize: isWeb ? 22 : 20, // ligeiramente maior na web
                                              fontWeight: FontWeight.bold,
                                              letterSpacing: -0.2,
                                            ),
                                          ),
                                          const SizedBox(height: 6),
                                          // Descrição do Módulo
                                          Text(
                                            mod.subtitle,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: GoogleFonts.inter(
                                              color: Colors.white.withValues(
                                                alpha: 0.6,
                                              ),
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
                                        color: mod.glowColor.withValues(
                                          alpha: 0.1,
                                        ),
                                        border: Border.all(
                                          color: mod.glowColor.withValues(
                                            alpha: 0.15,
                                          ),
                                          width: 1,
                                        ),
                                      ),
                                      child: Icon(
                                        Icons.chevron_right_rounded,
                                        color: mod.glowColor,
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
            },
          ),
        ),
      ),
    );
  }
}

class _DirectoryItem {
  final String title;
  final String subtitle;
  final String eyebrow;
  final String route;
  final Color glowColor;
  final String coverPath;
  final bool isPush;

  _DirectoryItem({
    required this.title,
    required this.subtitle,
    required this.eyebrow,
    required this.route,
    required this.glowColor,
    required this.coverPath,
    this.isPush = true,
  });
}
