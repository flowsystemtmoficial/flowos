import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/widgets/flow_header.dart';
import 'planning_provider.dart';

class PlanningGroupDetailsScreen extends ConsumerStatefulWidget {
  final String groupId;

  const PlanningGroupDetailsScreen({super.key, required this.groupId});

  @override
  ConsumerState<PlanningGroupDetailsScreen> createState() => _PlanningGroupDetailsScreenState();
}

class _PlanningGroupDetailsScreenState extends ConsumerState<PlanningGroupDetailsScreen> {
  Color _getCycleColor(String cycle) {
    switch (cycle) {
      case 'estrategico':
        return const Color(0xFF6366F1);
      case 'anual':
        return const Color(0xFFF59E0B);
      case 'trimestral':
        return const Color(0xFF3B82F6);
      case 'mensal':
        return const Color(0xFF10B981);
      default:
        return Colors.white;
    }
  }

  void _showAddObjectiveModal(BuildContext context, String cycleId, Color cycleColor, String groupId) {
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
                          'Novo OKR',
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
                          decoration: buildInputDecoration('Título do OKR'),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: descriptionTc,
                          style: const TextStyle(color: Colors.white),
                          decoration: buildInputDecoration('Descrição (Opcional)'),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: executionTc,
                          style: const TextStyle(color: Colors.white),
                          decoration: buildInputDecoration('Plano de Execução (Opcional)'),
                        ),
                        const SizedBox(height: 16),
                        
                        Text('Tipo de Meta', style: GoogleFonts.inter(color: Colors.white54, fontWeight: FontWeight.bold)),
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
                ),
              ),
            );
          }
        );
      },
    );
  }

  Widget _buildObjectiveCard(PlanningItem item, Color color) {
    int total = 0;
    int completed = 0;
    double progress = 0;
    
    if (item.goalType == 'numeric') {
      double t = item.goalTarget ?? 1;
      double c = item.goalCurrent ?? 0;
      progress = t == 0 ? 0 : c / t;
    } else {
      total = item.subItems.length;
      completed = item.subItems.where((s) => s.isCompleted).length;
      progress = total == 0 ? 0 : completed / total;
    }

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => context.push('/admin/planning/objective/${item.id}'),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.03),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.white.withOpacity(0.05)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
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
                const Icon(Icons.chevron_right_rounded, color: Colors.white54),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: progress,
                      backgroundColor: Colors.white.withOpacity(0.1),
                      color: color,
                      minHeight: 6,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  item.goalType == 'numeric' 
                      ? '${(progress * 100).toInt()}%' 
                      : '$completed/$total ações',
                  style: GoogleFonts.inter(
                    color: Colors.white54,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final allItems = ref.watch(planningProvider).items;
    
    // Encontrar o grupo
    final groupIndex = allItems.indexWhere((i) => i.id == widget.groupId);
    if (groupIndex == -1) {
      return const Scaffold(
        backgroundColor: Colors.transparent,
        body: Center(child: Text("Agrupamento não encontrado", style: TextStyle(color: Colors.white))),
      );
    }
    
    final group = allItems[groupIndex];
    final color = _getCycleColor(group.cycle);
    final children = allItems.where((i) => i.parentId == group.id).toList();

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: FlowHeader(
        title: 'Agrupamento',
        icon: Icons.folder_open_rounded,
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
            // Header do Grupo
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: color.withOpacity(0.3)),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: color.withOpacity(0.2),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.folder_open_rounded, color: color, size: 32),
                  ),
                  const SizedBox(width: 24),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          group.title,
                          style: GoogleFonts.inter(
                            color: Colors.white,
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        if (group.description.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            group.description,
                            style: GoogleFonts.inter(
                              color: Colors.white70,
                              fontSize: 16,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 40),
            
            Text(
              'Objetivos / OKRs',
              style: GoogleFonts.inter(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),

            if (children.isEmpty)
              Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 40),
                  child: Column(
                    children: [
                      Icon(Icons.flag_outlined, size: 48, color: Colors.white.withOpacity(0.2)),
                      const SizedBox(height: 16),
                      Text(
                        'Nenhum OKR neste grupo ainda.',
                        style: TextStyle(color: Colors.white.withOpacity(0.5)),
                      ),
                    ],
                  ),
                ),
              )
            else
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: children.length,
                separatorBuilder: (ctx, i) => const SizedBox(height: 16),
                itemBuilder: (ctx, i) => _buildObjectiveCard(children[i], color),
              ),

            const SizedBox(height: 32),
            Center(
              child: TextButton.icon(
                onPressed: () => _showAddObjectiveModal(context, group.cycle, color, group.id),
                icon: Icon(Icons.add_circle_outline, color: color),
                label: Text(
                  'ADICIONAR OKR AQUI',
                  style: GoogleFonts.inter(
                    color: color,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }
}
