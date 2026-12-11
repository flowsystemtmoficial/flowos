import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/company_map.dart';
import '../data/opportunity.dart';
import 'alinhamento_theme.dart';
import 'opportunity_board.dart';
import 'opportunity_editor.dart';

class OpportunityMatrix extends ConsumerStatefulWidget {
  final String infrastructureId;
  final List<CompanyRow> processes;
  const OpportunityMatrix({
    super.key,
    required this.infrastructureId,
    required this.processes,
  });
  @override
  ConsumerState<OpportunityMatrix> createState() => _OpportunityMatrixState();
}

class _OpportunityMatrixState extends ConsumerState<OpportunityMatrix> {
  bool importing = false;
  String? feedback;
  Future<void> importProcesses() async {
    setState(() {
      importing = true;
      feedback = null;
    });
    try {
      final result = await ref
          .read(opportunityRepositoryProvider)
          .importProcesses(widget.infrastructureId);
      ref.invalidate(opportunityMatrixProvider(widget.infrastructureId));
      if (mounted) {
        setState(
          () => feedback =
              '${result['created']} oportunidades adicionadas · ${result['existing']} já estavam na matriz. Avaliações existentes foram preservadas.',
        );
      }
    } catch (e) {
      if (mounted) setState(() => feedback = '$e');
    } finally {
      if (mounted) setState(() => importing = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        'Matriz de oportunidade em IA',
        style: alnText(22, weight: FontWeight.w700),
      ),
      const SizedBox(height: 10),
      Text(
        'Priorize o que gera receita. Comece por Q1, experimente Q4, otimize Q2 e deixe Q3 para depois.',
        style: alnText(13, color: kAlnTextSec),
      ),
      const SizedBox(height: 10),
      Text(
        'Notas 4–5 = alto · 1–3 = baixo. Os outros três critérios ordenam as oportunidades dentro do quadrante, sem alterar os eixos. A soma das cinco notas não é uma estimativa de ROI.',
        style: alnText(12, color: kAlnTextSec),
      ),
      const SizedBox(height: 16),
      Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          FilledButton.icon(
            onPressed: importing ? null : importProcesses,
            icon: const Icon(Icons.playlist_add),
            label: Text(
              importing ? 'Adicionando…' : 'Trazer oportunidades do mapa',
            ),
          ),
          OutlinedButton.icon(
            onPressed: () => editOpportunity(
              context,
              widget.infrastructureId,
              {},
              widget.processes,
            ),
            icon: const Icon(Icons.add),
            label: const Text('Nova oportunidade'),
          ),
        ],
      ),
      const SizedBox(height: 8),
      Text(
        'Traz uma oportunidade por processo com o campo de IA preenchido. Para ideias diferentes no mesmo processo, use “Nova oportunidade”. Nenhuma nota é preenchida automaticamente.',
        style: alnText(11, color: kAlnTextSec),
      ),
      if (feedback != null)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Text(feedback!, style: alnText(12, color: kAlnGold)),
        ),
      const SizedBox(height: 18),
      ref
          .watch(opportunityMatrixProvider(widget.infrastructureId))
          .when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, _) => Column(
              children: [
                Text('Não foi possível carregar a matriz.', style: alnText(13)),
                TextButton(
                  onPressed: () => ref.invalidate(
                    opportunityMatrixProvider(widget.infrastructureId),
                  ),
                  child: const Text('Tentar novamente'),
                ),
              ],
            ),
            data: (data) => OpportunityBoard(
              opportunities: companyRows(data['opportunities']),
              onOpen: (row) => editOpportunity(
                context,
                widget.infrastructureId,
                row,
                widget.processes,
              ),
            ),
          ),
    ],
  );
}
