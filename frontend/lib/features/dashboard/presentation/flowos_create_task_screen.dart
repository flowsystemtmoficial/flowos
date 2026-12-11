import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/network/convex_client.dart';
import '../../../core/widgets/flow_header.dart';
import '../../../core/theme/flow_background.dart';

const Color scaffoldBgColor = Color(0xFF0B0C10);
const Color surfaceColor = Color(0xFF1F2833);
const Color textSecondary = Color(0xFFC5C6C7);

class FlowOSCreateTaskScreen extends ConsumerStatefulWidget {
  final String productId;
  final Map<String, dynamic>? productData;
  final String? versionId;

  const FlowOSCreateTaskScreen({
    super.key,
    required this.productId,
    this.productData,
    this.versionId,
  });

  @override
  ConsumerState<FlowOSCreateTaskScreen> createState() => _FlowOSCreateTaskScreenState();
}

class _FlowOSCreateTaskScreenState extends ConsumerState<FlowOSCreateTaskScreen> {
  final _titleController = TextEditingController();
  final _descController = TextEditingController();
  String _priority = 'medium';
  bool _isSaving = false;

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    super.dispose();
  }

  Future<void> _submitTask(Color themeColor) async {
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Por favor, informe o título da tarefa.'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      final convex = ref.read(convexClientProvider);
      await convex.mutation('gt_tasks:create', {
        'title': title,
        'description': _descController.text.trim(),
        'status': 'todo',
        'priority': _priority,
        'productId': widget.productId,
        'versionId': widget.versionId,
      });

      if (mounted) {
        Navigator.pop(context, true); // Retorna true para indicar que a tarefa foi criada
      }
    } catch (e) {
      setState(() => _isSaving = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao criar tarefa: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final Color prodColor = widget.productData?['color'] as Color? ?? Theme.of(context).primaryColor;
    final productName = widget.productData?['name'] as String? ?? 'Produto';

    final String titlePrefix = widget.versionId != null ? 'NOVO BUG/TAREFA' : 'NOVA TAREFA';
    return FlowBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: FlowHeader(
          title: '$titlePrefix - $productName',
          icon: widget.versionId != null ? Icons.bug_report_outlined : Icons.assignment_outlined,
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 8),
                Text(
                  'Adicione uma nova tarefa no quadro Kanban deste produto para organizar as demandas de desenvolvimento e entregas.',
                  style: GoogleFonts.inter(
                    color: Colors.white54,
                    fontSize: 14,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 32),

                // Campo: Título
                Text(
                  'Título da Tarefa',
                  style: GoogleFonts.inter(
                    color: Colors.white70,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _titleController,
                  style: GoogleFonts.inter(color: Colors.white),
                  decoration: InputDecoration(
                    hintText: 'Ex: Homologar chips de testes',
                    hintStyle: GoogleFonts.inter(color: Colors.white30),
                    filled: true,
                    fillColor: const Color(0xFF16161C).withValues(alpha: 0.6),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Colors.white10),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: prodColor),
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                // Campo: Descrição
                Text(
                  'Descrição / Detalhes',
                  style: GoogleFonts.inter(
                    color: Colors.white70,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _descController,
                  maxLines: 5,
                  style: GoogleFonts.inter(color: Colors.white),
                  decoration: InputDecoration(
                    hintText: 'Descreva os detalhes da tarefa e passos de execução...',
                    hintStyle: GoogleFonts.inter(color: Colors.white30),
                    filled: true,
                    fillColor: const Color(0xFF16161C).withValues(alpha: 0.6),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Colors.white10),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: prodColor),
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                // Campo: Prioridade
                Text(
                  'Prioridade',
                  style: GoogleFonts.inter(
                    color: Colors.white70,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _buildPriorityCard(
                        value: 'low',
                        label: 'Baixa',
                        color: Colors.greenAccent,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _buildPriorityCard(
                        value: 'medium',
                        label: 'Média',
                        color: Colors.blueAccent,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _buildPriorityCard(
                        value: 'high',
                        label: 'Alta',
                        color: Colors.redAccent,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 48),

                // Botão de Envio
                SizedBox(
                  height: 56,
                  child: ElevatedButton(
                    onPressed: _isSaving ? null : () => _submitTask(prodColor),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: prodColor,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: prodColor.withValues(alpha: 0.5),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      elevation: 8,
                      shadowColor: prodColor.withValues(alpha: 0.4),
                    ),
                    child: _isSaving
                        ? const SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2.5,
                            ),
                          )
                        : Text(
                            'CRIAR TAREFA',
                            style: GoogleFonts.inter(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                              letterSpacing: 0.5,
                            ),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPriorityCard({
    required String value,
    required String label,
    required Color color,
  }) {
    final isSelected = _priority == value;

    return InkWell(
      onTap: () => setState(() => _priority = value),
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: isSelected ? color.withValues(alpha: 0.15) : const Color(0xFF16161C).withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? color : Colors.white.withValues(alpha: 0.05),
            width: 2,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: color.withValues(alpha: 0.1),
                    blurRadius: 8,
                    spreadRadius: 1,
                  )
                ]
              : null,
        ),
        child: Column(
          children: [
            Icon(
              isSelected ? Icons.check_circle : Icons.circle_outlined,
              color: isSelected ? color : Colors.white30,
              size: 20,
            ),
            const SizedBox(height: 8),
            Text(
              label,
              style: GoogleFonts.inter(
                color: isSelected ? color : Colors.white54,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
