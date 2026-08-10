import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/widgets/flow_header.dart';
import 'planning_provider.dart';

class _PlanningModuleItem {
  final String id;
  final String title;
  final String subtitle;
  final String eyebrow;
  final String route;
  final Color glowColor;
  final IconData icon;
  final String coverPath;

  _PlanningModuleItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.eyebrow,
    required this.route,
    required this.glowColor,
    required this.icon,
    required this.coverPath,
  });
}

class PlanningScreen extends ConsumerWidget {
  const PlanningScreen({super.key});

  String _generateFullReport(PlanningState state) {
    final sb = StringBuffer();
    sb.writeln('# Planejamento Estratégico (FGA)');
    sb.writeln();
    sb.writeln('## 1. Cultura & Propósito');
    sb.writeln('**Propósito:** ${state.purpose}');
    sb.writeln('**Visão:** ${state.vision}');
    sb.writeln('**Pilares:** ${state.pillars}');
    sb.writeln();

    void appendItems(String cycleId, String title) {
      final items = state.items.where((i) => i.cycle == cycleId).toList();
      if (items.isEmpty && cycleId != 'trimestral') return;
      if (items.isNotEmpty) {
        sb.writeln('## $title');
        
        final groups = items.where((i) => i.type == 'group').toList();
        final orphans = items.where((i) => i.type == 'objective' && i.parentId == null).toList();

        for (final g in groups) {
          sb.writeln('### Agrupamento: ${g.title}');
          if (g.description.isNotEmpty) sb.writeln(g.description);
          
          final children = items.where((i) => i.parentId == g.id).toList();
          for (final c in children) {
            sb.writeln('- OKR: ${c.title}');
            if (c.goalType == 'numeric') {
              sb.writeln('  - Meta: ${c.goalCurrent}/${c.goalTarget}');
            } else {
              for (final s in c.subItems) {
                sb.writeln('  - [${s.isCompleted ? 'x' : ' '}] ${s.title}');
              }
            }
          }
          sb.writeln();
        }

        if (orphans.isNotEmpty) {
          sb.writeln('### OKRs Globais / Gerais');
          for (final o in orphans) {
            sb.writeln('- OKR: ${o.title}');
            if (o.goalType == 'numeric') {
              sb.writeln('  - Meta: ${o.goalCurrent}/${o.goalTarget}');
            } else {
              for (final s in o.subItems) {
                sb.writeln('  - [${s.isCompleted ? 'x' : ' '}] ${s.title}');
              }
            }
          }
          sb.writeln();
        }
      }
    }

    appendItems('estrategico', '2. Estratégico (3 a 5 anos)');
    appendItems('anual', '3. Anual (1 ano)');
    appendItems('trimestral', '4. Trimestral (3 meses)');
    
    final trimestralProjects = state.projects.where((p) => p.cycleId == 'trimestral').toList();
    if (trimestralProjects.isNotEmpty) {
      sb.writeln('### Projetos Trimestrais');
      for (final p in trimestralProjects) {
        sb.writeln('- [${p.status.toUpperCase()}] ${p.title}');
        if (p.description.isNotEmpty) sb.writeln('  ${p.description}');
      }
      sb.writeln();
    }

    appendItems('mensal', '5. Mensal (KPIs, Ação e Sprints)');
    
    return sb.toString();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final double screenWidth = MediaQuery.of(context).size.width;
    final bool isWeb = screenWidth >= 900;
    final int crossAxisCount = isWeb ? 2 : 1;
    final double cardHeight = isWeb ? 220.0 : 160.0;
    final double padding = 24.0;

    final double gridWidth = screenWidth - (padding * 2);
    final double totalSpacing = (crossAxisCount - 1) * 16.0;
    final double cellWidth = (gridWidth - totalSpacing) / crossAxisCount;
    final double childAspectRatio = cellWidth / cardHeight;
    final allItems = ref.watch(planningProvider).items;

    final modules = [
      _PlanningModuleItem(
        id: 'culture',
        title: 'Cultura & Propósito',
        subtitle: 'Por que a FGA existe? Onde estaremos?',
        eyebrow: 'ESSÊNCIA',
        route: '/admin/planning/culture',
        glowColor: const Color(0xFF00E5FF), // Cyan Neon
        icon: Icons.favorite_rounded,
        coverPath: 'assets/imagens/fga_culture_cover.jpg',
      ),
      _PlanningModuleItem(
        id: 'estrategico',
        title: 'Estratégico',
        subtitle: 'Visão, Propósito e Pilares Globais',
        eyebrow: '3 a 5 anos',
        route: '/admin/planning/estrategico',
        glowColor: const Color(0xFFA855F7), // Roxo Neon
        icon: Icons.rocket_launch_rounded,
        coverPath: 'assets/imagens/fga_strategic_cover.jpg',
      ),
      _PlanningModuleItem(
        id: 'anual',
        title: 'Anual',
        subtitle: 'OKRs Globais e Metas do Ano',
        eyebrow: '1 ano',
        route: '/admin/planning/anual',
        glowColor: const Color(0xFFEC4899), // Rosa Neon
        icon: Icons.calendar_month_rounded,
        coverPath: 'assets/imagens/fga_annual_cover.jpg',
      ),
      _PlanningModuleItem(
        id: 'trimestral',
        title: 'Trimestral',
        subtitle: 'OKRs de Departamento e Projetos Chave',
        eyebrow: '3 meses',
        route: '/admin/planning/trimestral',
        glowColor: const Color(0xFF3B82F6), // Azul
        icon: Icons.pie_chart_rounded,
        coverPath: 'assets/imagens/fga_trimestral_cover.jpg',
      ),
      _PlanningModuleItem(
        id: 'mensal',
        title: 'Mensal',
        subtitle: 'KPIs, Planos de Ação e Sprints',
        eyebrow: '1 mês',
        route: '/admin/planning/mensal',
        glowColor: const Color(0xFF10B981), // Verde
        icon: Icons.assignment_turned_in_rounded,
        coverPath: 'assets/imagens/fga_monthly_cover.jpg',
      ),
    ];

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: FlowHeader(
        title: 'Planejamento FGA',
        icon: Icons.track_changes_rounded,
        actions: [
          IconButton(
            icon: const Icon(Icons.copy_all_rounded, color: Colors.white),
            tooltip: 'Copiar Planejamento FGA Completo',
            onPressed: () {
              final report = _generateFullReport(ref.read(planningProvider));
              Clipboard.setData(ClipboardData(text: report));
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Todo o planejamento foi copiado para a área de transferência!'),
                  backgroundColor: Color(0xFF10B981),
                  duration: Duration(seconds: 3),
                ),
              );
            },
          ),
          const SizedBox(width: 16),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24.0),
              child: Text(
                'Ciclos de Planejamento',
                style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
            ),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24.0),
              child: GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: crossAxisCount,
                  crossAxisSpacing: 16.0,
                  mainAxisSpacing: 16.0,
                  childAspectRatio: childAspectRatio,
                ),
                itemCount: modules.length,
                itemBuilder: (context, index) {
                  final mod = modules[index];
                  
                  // Calcular progresso desse ciclo especificamente
                  final items = allItems.where((i) => i.cycle == mod.id).toList();
                  int totalSubs = 0;
                  int completedSubs = 0;
                  for (var item in items) {
                    totalSubs += item.subItems.length;
                    completedSubs += item.subItems.where((s) => s.isCompleted).length;
                  }
                  double progress = totalSubs == 0 ? 0 : completedSubs / totalSubs;
                  
                  return ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 12.0, sigmaY: 12.0),
                      child: Container(
                        decoration: BoxDecoration(
                          color: const Color(0xFF16161C).withOpacity(0.85),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: Colors.white.withOpacity(0.06),
                            width: 1.0,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.2),
                              blurRadius: 15,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: Stack(
                          children: [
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
                                          Colors.black.withOpacity(0.55),
                                          Colors.transparent,
                                        ],
                                      ).createShader(rect);
                                    },
                                    blendMode: BlendMode.dstIn,
                                    child: Image.asset(
                                      mod.coverPath,
                                      fit: BoxFit.cover,
                                      errorBuilder: (context, error, stackTrace) => Container(
                                        color: mod.glowColor.withOpacity(0.2),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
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
                                        // Container do ícone
                                        Container(
                                          padding: const EdgeInsets.all(16),
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: mod.glowColor.withOpacity(0.15),
                                          ),
                                          child: Icon(
                                            mod.icon,
                                            color: mod.glowColor,
                                            size: 32,
                                          ),
                                        ),
                                        const SizedBox(width: 16),
                                        // Textos
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            mainAxisAlignment: MainAxisAlignment.center,
                                            children: [
                                              Text(
                                                mod.eyebrow.toUpperCase(),
                                                style: GoogleFonts.inter(
                                                  color: mod.glowColor,
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.w800,
                                                  letterSpacing: 1.5,
                                                ),
                                              ),
                                              const SizedBox(height: 8),
                                              Text(
                                                mod.title,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: GoogleFonts.inter(
                                                  color: Colors.white,
                                                  fontSize: isWeb ? 22 : 20,
                                                  fontWeight: FontWeight.bold,
                                                  letterSpacing: -0.2,
                                                ),
                                              ),
                                              const SizedBox(height: 6),
                                              Text(
                                                mod.subtitle,
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                                style: GoogleFonts.inter(
                                                  color: Colors.white.withOpacity(0.6),
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w400,
                                                  height: 1.3,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 16),
                                        // Progresso circular
                                        Stack(
                                          alignment: Alignment.center,
                                          children: [
                                            SizedBox(
                                              width: 50,
                                              height: 50,
                                              child: CircularProgressIndicator(
                                                value: progress,
                                                backgroundColor: Colors.white.withOpacity(0.1),
                                                color: mod.glowColor,
                                                strokeWidth: 4,
                                              ),
                                            ),
                                            Text(
                                              '${(progress * 100).toInt()}%',
                                              style: GoogleFonts.inter(
                                                color: Colors.white,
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
          ],
        ),
      ),
    );
  }
}
