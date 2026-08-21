import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/widgets/flow_header.dart';
import 'planning_provider.dart';

class PlanningObjectiveDetailsScreen extends ConsumerStatefulWidget {
  final String objectiveId;

  const PlanningObjectiveDetailsScreen({
    super.key,
    required this.objectiveId,
  });

  @override
  ConsumerState<PlanningObjectiveDetailsScreen> createState() => _PlanningObjectiveDetailsScreenState();
}

class _PlanningObjectiveDetailsScreenState extends ConsumerState<PlanningObjectiveDetailsScreen> {
  // Cores fixas baseadas no planejamento (poderiamos pegar do ciclo, mas vamos usar um roxo padrão como fallback)
  final Color cycleColor = const Color(0xFFA855F7);

  void _showAddSubItemModal(BuildContext context) {
    final tc = TextEditingController();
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
                  'Adicionar Meta/Iniciativa',
                  style: GoogleFonts.inter(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: tc,
                  autofocus: true,
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    hintText: 'Ex: Aumentar vendas em 20%',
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
                  ),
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
                      if (tc.text.trim().isNotEmpty) {
                        ref.read(planningProvider.notifier).addSubItem(widget.objectiveId, tc.text.trim());
                        Navigator.pop(ctx);
                      }
                    },
                    child: Text('ADICIONAR ITEM', style: GoogleFonts.inter(fontWeight: FontWeight.bold, color: Colors.white)),
                  ),
                ),
              ],
            ),
          ),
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
    final itemIndex = allItems.indexWhere((i) => i.id == widget.objectiveId);
    
    // Se o objetivo foi deletado e não existe mais, voltar
    if (itemIndex == -1) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        appBar: FlowHeader(
          title: 'Objetivo',
          icon: Icons.flag_rounded,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white),
            onPressed: () => context.pop(),
          ),
        ),
        body: const Center(child: Text("Objetivo não encontrado", style: TextStyle(color: Colors.white))),
      );
    }

    final item = allItems[itemIndex];

    double progress = 0.0;
    if (item.goalType == 'numeric') {
      double target = item.goalTarget ?? 1;
      double current = item.goalCurrent ?? 0;
      progress = target == 0 ? 0 : current / target;
    } else {
      int totalSubs = item.subItems.length;
      int completedSubs = item.subItems.where((s) => s.isCompleted).length;
      progress = totalSubs == 0 ? 0 : completedSubs / totalSubs;
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: FlowHeader(
        title: 'Detalhes do Objetivo',
        icon: Icons.flag_rounded,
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
            // Título Principal
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.flag_rounded, color: cycleColor, size: 32),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    item.title,
                    style: GoogleFonts.inter(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 32),

            // Card de Contexto (Descrição e Execução)
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.03),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.white.withOpacity(0.1)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'DESCRIÇÃO',
                        style: GoogleFonts.inter(
                          color: Colors.white54,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.2,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        item.description.isNotEmpty ? item.description : 'Nenhuma descrição fornecida.',
                        style: GoogleFonts.inter(
                          color: Colors.white,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 24),
                      Text(
                        'EXECUÇÃO E METODOLOGIA',
                        style: GoogleFonts.inter(
                          color: Colors.white54,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.2,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        item.execution.isNotEmpty ? item.execution : 'Nenhum detalhe de execução fornecido.',
                        style: GoogleFonts.inter(
                          color: Colors.white,
                          fontSize: 16,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 32),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  item.goalType == 'numeric' ? 'PROGRESSO DA META' : 'RESULTADOS-CHAVE / AÇÕES',
                  style: GoogleFonts.inter(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  '${(progress * 100).toInt()}% Concluído',
                  style: GoogleFonts.inter(
                    color: cycleColor,
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: progress,
                backgroundColor: Colors.white.withOpacity(0.1),
                color: cycleColor,
                minHeight: 8,
              ),
            ),
            const SizedBox(height: 24),

            if (item.goalType == 'numeric')
              _buildNumericGoalManager(context, item, cycleColor, ref)
            else
              // Lista de Subitens
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.03),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.white.withOpacity(0.1)),
                    ),
                    child: Column(
                      children: [
                        for (var sub in item.subItems)
                          Material(
                            color: Colors.transparent,
                            child: ListTile(
                              dense: true,
                              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                              leading: Checkbox(
                                value: sub.isCompleted,
                                activeColor: cycleColor,
                                onChanged: (val) {
                                  ref.read(planningProvider.notifier).toggleSubItem(item.id, sub.id);
                                },
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                              ),
                              title: Text(
                                sub.title,
                                style: TextStyle(
                                  color: sub.isCompleted ? Colors.white54 : Colors.white,
                                  decoration: sub.isCompleted ? TextDecoration.lineThrough : null,
                                ),
                              ),
                              trailing: IconButton(
                                icon: const Icon(Icons.close, size: 16, color: Colors.white24),
                                onPressed: () {
                                  ref.read(planningProvider.notifier).removeSubItem(item.id, sub.id);
                                },
                              ),
                            ),
                          ),
                      if (item.subItems.isEmpty)
                        const Padding(
                          padding: EdgeInsets.all(24.0),
                          child: Center(
                            child: Text(
                              'Nenhuma ação cadastrada',
                              style: TextStyle(color: Colors.white54),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),

            const SizedBox(height: 24),
            Center(
              child: TextButton.icon(
                onPressed: () => _showAddSubItemModal(context),
                icon: Icon(Icons.add_circle_outline, color: cycleColor),
                label: Text(
                  'ADICIONAR RESULTADO-CHAVE / AÇÃO',
                  style: GoogleFonts.inter(
                    color: cycleColor,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.0,
                  ),
                ),
              ),
            ),
            
            const SizedBox(height: 48),
            // Botão Excluir Objetivo
            Center(
              child: TextButton.icon(
                onPressed: () {
                  ref.read(planningProvider.notifier).removeObjective(item.id);
                  context.pop(); // Volta para a tela anterior
                },
                icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                label: Text(
                  'EXCLUIR OBJETIVO',
                  style: GoogleFonts.inter(
                    color: Colors.redAccent,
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

  Widget _buildNumericGoalManager(BuildContext context, PlanningItem item, Color cycleColor, WidgetRef ref) {
    double target = item.goalTarget ?? 1;
    double current = item.goalCurrent ?? 0;

    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.03),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withOpacity(0.1)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'ATUALIZAR PROGRESSO',
                style: GoogleFonts.inter(
                  color: Colors.white54,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Atual: ${current.toStringAsFixed(0)}',
                    style: GoogleFonts.inter(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  Text(
                    'Alvo: ${target.toStringAsFixed(0)}',
                    style: GoogleFonts.inter(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              SliderTheme(
                data: SliderThemeData(
                  activeTrackColor: cycleColor,
                  inactiveTrackColor: Colors.white.withOpacity(0.1),
                  thumbColor: cycleColor,
                  overlayColor: cycleColor.withOpacity(0.2),
                ),
                child: Slider(
                  value: current.clamp(0, target),
                  min: 0,
                  max: target,
                  divisions: 100,
                  label: current.toStringAsFixed(0),
                  onChanged: (val) {
                    ref.read(planningProvider.notifier).updateGoalProgress(item.id, val);
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
