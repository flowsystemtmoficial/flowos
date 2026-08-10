import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/widgets/flow_header.dart';
import 'planning_provider.dart';

class PlanningCycleDetailsScreen extends ConsumerStatefulWidget {
  final String cycleId;

  const PlanningCycleDetailsScreen({
    super.key,
    required this.cycleId,
  });

  @override
  ConsumerState<PlanningCycleDetailsScreen> createState() => _PlanningCycleDetailsScreenState();
}

class _PlanningCycleDetailsScreenState extends ConsumerState<PlanningCycleDetailsScreen> {
  late final Map<String, dynamic> _cycleMetadata;

  @override
  void initState() {
    super.initState();
    _cycleMetadata = _getCycleMetadata(widget.cycleId);
  }

  Map<String, dynamic> _getCycleMetadata(String id) {
    switch (id) {
      case 'estrategico':
        return {
          'label': 'Estratégico',
          'subtitle': '3 a 5 anos',
          'color': const Color(0xFFA855F7), // Roxo Neon
          'description': 'Visão, Propósito e Pilares Globais',
          'icon': Icons.rocket_launch_rounded,
        };
      case 'anual':
        return {
          'label': 'Anual',
          'subtitle': '1 ano',
          'color': const Color(0xFFF43F5E), // Rosa Neon
          'description': 'OKRs Globais e Metas do Ano',
          'icon': Icons.calendar_month_rounded,
        };
      case 'trimestral':
        return {
          'label': 'Trimestral',
          'subtitle': '3 meses (Q1, Q2...)',
          'color': const Color(0xFF3B82F6), // Azul Neon
          'description': 'OKRs Táticos e Iniciativas Chave',
          'icon': Icons.pie_chart_outline_rounded,
        };
      case 'mensal':
        return {
          'label': 'Mensal',
          'subtitle': '1 mês',
          'color': const Color(0xFF10B981), // Verde Neon
          'description': 'Metas de Curto Prazo e Sprints',
          'icon': Icons.track_changes_rounded,
        };
      default:
        return {
          'label': 'Personalizado',
          'subtitle': 'Ciclo Aberto',
          'color': Colors.white,
          'description': 'Planejamento Customizado',
          'icon': Icons.lightbulb_outline_rounded,
        };
    }
  }

  void _showAddGroupModal(BuildContext context, String cycleId, Color cycleColor) {
    final titleTc = TextEditingController();
    final descriptionTc = TextEditingController();

    InputDecoration buildInputDecoration(String hint) {
      return InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: Colors.white.withOpacity(0.4)),
        filled: true,
        fillColor: Colors.white.withOpacity(0.05),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.white.withOpacity(0.1)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: cycleColor),
        ),
      );
    }

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        return _buildGlassModal(
          child: Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
              top: 24,
              left: 24,
              right: 24,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Novo Agrupamento (Ex: Ano, Trimestre)',
                  style: GoogleFonts.inter(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: titleTc,
                  autofocus: true,
                  style: const TextStyle(color: Colors.white),
                  decoration: buildInputDecoration('Título do Agrupamento (Ex: 2026)'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: descriptionTc,
                  style: const TextStyle(color: Colors.white),
                  decoration: buildInputDecoration('Tema / Descrição Opcional (Ex: Ano da Expansão)'),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: cycleColor,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: () {
                      if (titleTc.text.trim().isNotEmpty) {
                        ref.read(planningProvider.notifier).addGroup(
                          cycleId, 
                          titleTc.text.trim(),
                          description: descriptionTc.text.trim(),
                        );
                        Navigator.pop(ctx);
                      }
                    },
                    child: Text('CRIAR AGRUPAMENTO', style: GoogleFonts.inter(fontWeight: FontWeight.bold, color: Colors.white)),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showAddObjectiveModal(BuildContext context, String cycleId, Color cycleColor, {String? groupId}) {
    final titleTc = TextEditingController();
    final descriptionTc = TextEditingController();
    final executionTc = TextEditingController();
    final goalTargetTc = TextEditingController();
    
    String goalType = 'boolean';

    InputDecoration buildInputDecoration(String hint) {
      return InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: Colors.white.withOpacity(0.4)),
        filled: true,
        fillColor: Colors.white.withOpacity(0.05),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.white.withOpacity(0.1)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: cycleColor),
        ),
      );
    }

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setState) {
            return _buildGlassModal(
              child: Padding(
                padding: EdgeInsets.only(
                  bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
                  top: 24,
                  left: 24,
                  right: 24,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Novo Objetivo / OKR',
                      style: GoogleFonts.inter(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: titleTc,
                      autofocus: true,
                      style: const TextStyle(color: Colors.white),
                      decoration: buildInputDecoration('Ex: Expandir para o mercado internacional'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: descriptionTc,
                      style: const TextStyle(color: Colors.white),
                      maxLines: 2,
                      decoration: buildInputDecoration('Descrição e escopo detalhado...'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: executionTc,
                      style: const TextStyle(color: Colors.white),
                      decoration: buildInputDecoration('Responsáveis / Metodologia de execução...'),
                    ),
                    const SizedBox(height: 24),
                    
                    // Goal Type Selection
                    Text(
                      'Tipo de Meta',
                      style: GoogleFonts.inter(color: Colors.white, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: RadioListTile<String>(
                            title: const Text('Qualitativa (Checkboxes)', style: TextStyle(color: Colors.white, fontSize: 13)),
                            value: 'boolean',
                            groupValue: goalType,
                            activeColor: cycleColor,
                            contentPadding: EdgeInsets.zero,
                            onChanged: (val) {
                              if (val != null) setState(() => goalType = val);
                            },
                          ),
                        ),
                        Expanded(
                          child: RadioListTile<String>(
                            title: const Text('Numérica', style: TextStyle(color: Colors.white, fontSize: 13)),
                            value: 'numeric',
                            groupValue: goalType,
                            activeColor: cycleColor,
                            contentPadding: EdgeInsets.zero,
                            onChanged: (val) {
                              if (val != null) setState(() => goalType = val);
                            },
                          ),
                        ),
                      ],
                    ),
                    
                    if (goalType == 'numeric') ...[
                      const SizedBox(height: 12),
                      TextField(
                        controller: goalTargetTc,
                        style: const TextStyle(color: Colors.white),
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: buildInputDecoration('Valor Alvo (Ex: 100000)'),
                      ),
                    ],

                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: cycleColor,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: () {
                          if (titleTc.text.trim().isNotEmpty) {
                            double? target;
                            if (goalType == 'numeric') {
                              target = double.tryParse(goalTargetTc.text.trim().replaceAll(',', '.'));
                            }
                            ref.read(planningProvider.notifier).addObjective(
                              cycleId, 
                              titleTc.text.trim(),
                              description: descriptionTc.text.trim(),
                              execution: executionTc.text.trim(),
                              parentId: groupId,
                              goalType: goalType,
                              goalTarget: target,
                            );
                            Navigator.pop(ctx);
                          }
                        },
                        child: Text('SALVAR OBJETIVO', style: GoogleFonts.inter(fontWeight: FontWeight.bold, color: Colors.white)),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }
        );
      },
    );
  }

  Widget _buildGlassModal({required Widget child}) {
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFF16161C).withOpacity(0.9),
            border: Border(
              top: BorderSide(color: Colors.white.withOpacity(0.1), width: 1),
            ),
          ),
          child: child,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final allItems = ref.watch(planningProvider).items;
    final items = allItems.where((i) => i.cycle == widget.cycleId).toList();
    
    // Separando grupos e objetivos orfãos
    final groups = items.where((i) => i.type == 'group').toList();
    final orphans = items.where((i) => i.type == 'objective' && i.parentId == null).toList();

    final color = _cycleMetadata['color'] as Color;
    final label = _cycleMetadata['label'] as String;
    final subtitle = _cycleMetadata['subtitle'] as String;
    final description = _cycleMetadata['description'] as String;
    final icon = _cycleMetadata['icon'] as IconData;

    // Calculando progresso total geral
    int totalSubs = 0;
    int completedSubs = 0;
    for (var item in items.where((i) => i.type == 'objective')) {
      if (item.goalType == 'numeric') {
        // Numeric progress goes from 0.0 to 1.0 (we will count each as 100 max points)
        totalSubs += 100;
        double target = item.goalTarget ?? 1;
        double current = item.goalCurrent ?? 0;
        double progress = target == 0 ? 0 : current / target;
        completedSubs += (progress * 100).toInt();
      } else {
        totalSubs += item.subItems.length;
        completedSubs += item.subItems.where((s) => s.isCompleted).length;
      }
    }
    double progress = totalSubs == 0 ? 0 : completedSubs / totalSubs;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: FlowHeader(
        title: 'Planejamento $label',
        icon: icon,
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
            // Cycle Header
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: color.withOpacity(0.3)),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: color.withOpacity(0.2),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(icon, color: color, size: 28),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          subtitle,
                          style: GoogleFonts.inter(
                            color: color,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.2,
                          ),
                        ),
                        Text(
                          description,
                          style: GoogleFonts.inter(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Circular Progress
                  Stack(
                    alignment: Alignment.center,
                    children: [
                      SizedBox(
                        width: 50,
                        height: 50,
                        child: CircularProgressIndicator(
                          value: progress,
                          backgroundColor: Colors.white.withOpacity(0.1),
                          color: color,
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
            
            const SizedBox(height: 32),
            
            // Renderizar Grupos
            for (var group in groups) ...[
              _buildGroupSection(group, items, color),
              const SizedBox(height: 32),
            ],

            // Renderizar Objetivos Orfãos
            if (orphans.isNotEmpty) ...[
              Text(
                'Objetivos Globais / Desvinculados',
                style: GoogleFonts.inter(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 16),
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: orphans.length,
                separatorBuilder: (ctx, i) => const SizedBox(height: 16),
                itemBuilder: (ctx, i) => _buildObjectiveCard(orphans[i], color),
              ),
              const SizedBox(height: 32),
            ],

            if (items.isEmpty)
              Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 40),
                  child: Column(
                    children: [
                      Icon(Icons.flag_outlined, size: 48, color: Colors.white.withOpacity(0.2)),
                      const SizedBox(height: 16),
                      Text(
                        'Nenhum objetivo definido.',
                        style: TextStyle(color: Colors.white.withOpacity(0.5)),
                      ),
                    ],
                  ),
                ),
              ),
            
            // Botões de Adicionar
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Expanded(
                  child: TextButton.icon(
                    onPressed: () => _showAddGroupModal(context, widget.cycleId, color),
                    icon: Icon(Icons.create_new_folder_outlined, color: color),
                    label: Text(
                      'CRIAR AGRUPAMENTO',
                      style: GoogleFonts.inter(
                        color: color,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: TextButton.icon(
                    onPressed: () => _showAddObjectiveModal(context, widget.cycleId, color),
                    icon: Icon(Icons.add_circle_outline, color: color),
                    label: Text(
                      'NOVO OBJETIVO GERAL',
                      style: GoogleFonts.inter(
                        color: color,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _buildGroupSection(PlanningItem group, List<PlanningItem> allItems, Color color) {
    final children = allItems.where((i) => i.parentId == group.id).toList();
    final total = children.length;
    final completed = children.where((c) {
      if (c.goalType == 'numeric') {
        final current = c.goalCurrent ?? 0;
        final target = c.goalTarget ?? 1;
        return current >= target;
      }
      final subs = c.subItems;
      if (subs.isEmpty) return false;
      return subs.where((s) => s.isCompleted).length == subs.length;
    }).length;

    double progress = total == 0 ? 0 : completed / total;

    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => context.push('/admin/planning/group/${group.id}'),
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
                    child: Icon(Icons.folder_open_rounded, color: color, size: 28),
                  ),
                  const SizedBox(width: 20),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          group.title,
                          style: GoogleFonts.inter(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        if (group.description.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            group.description,
                            style: GoogleFonts.inter(
                              color: Colors.white54,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '${(progress * 100).toInt()}%',
                        style: GoogleFonts.inter(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '$completed/$total OKRs',
                        style: GoogleFonts.inter(
                          color: Colors.white54,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 16),
                  const Icon(Icons.chevron_right_rounded, color: Colors.white54),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildObjectiveCard(PlanningItem item, Color color) {
    Widget progressWidget;
    String progressText;
    
    if (item.goalType == 'numeric') {
      double target = item.goalTarget ?? 1;
      double current = item.goalCurrent ?? 0;
      double progress = target == 0 ? 0 : current / target;
      progressWidget = LinearProgressIndicator(
        value: progress,
        backgroundColor: Colors.white.withOpacity(0.1),
        color: color,
        minHeight: 6,
      );
      progressText = '${current.toStringAsFixed(0)} / ${target.toStringAsFixed(0)} alcançado';
    } else {
      int totalSubs = item.subItems.length;
      int completedSubs = item.subItems.where((s) => s.isCompleted).length;
      double progress = totalSubs == 0 ? 0 : completedSubs / totalSubs;
      progressWidget = LinearProgressIndicator(
        value: progress,
        backgroundColor: Colors.white.withOpacity(0.1),
        color: color,
        minHeight: 6,
      );
      progressText = '$completedSubs/$totalSubs ações';
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => context.push('/admin/planning/objective/${item.id}'),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.03),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white.withOpacity(0.1)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header do Objetivo
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    child: Row(
                      children: [
                        Icon(Icons.flag_rounded, color: color, size: 20),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            item.title,
                            style: GoogleFonts.inter(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const Icon(Icons.chevron_right, color: Colors.white54, size: 24),
                      ],
                    ),
                  ),
                  
                  // Progress Section Compact
                  Padding(
                    padding: const EdgeInsets.only(left: 16, right: 16, bottom: 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: progressWidget,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          progressText,
                          style: GoogleFonts.inter(
                            color: Colors.white54,
                            fontSize: 12,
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
      ),
    );
  }
}
