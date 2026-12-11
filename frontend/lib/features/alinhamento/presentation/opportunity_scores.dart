import 'package:flutter/material.dart';
import '../data/opportunity.dart';
import 'alinhamento_theme.dart';
import 'opportunity_draft.dart';

class OpportunityScores extends StatelessWidget {
  final OpportunityDraft draft;
  final bool enabled;
  final VoidCallback onChanged;
  const OpportunityScores({
    super.key,
    required this.draft,
    required this.enabled,
    required this.onChanged,
  });
  @override
  Widget build(BuildContext context) {
    final quadrant = opportunityQuadrant(draft.scores),
        count = draft.scores.values.where((value) => value != null).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Avaliação de 1 a 5', style: alnText(17, weight: FontWeight.w700)),
        Text(
          '1 = baixo · 5 = alto. Nos eixos da matriz, 4–5 é alto e 1–3 é baixo.',
          style: alnText(12, color: kAlnTextSec),
        ),
        const SizedBox(height: 12),
        for (final entry in opportunityCriteriaLabels.entries)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: DropdownButtonFormField<int>(
              key: ValueKey(entry.key),
              initialValue: draft.scores[entry.key] ?? 0,
              decoration: InputDecoration(
                labelText: entry.value,
                border: const OutlineInputBorder(),
              ),
              items: [
                const DropdownMenuItem(
                  value: 0,
                  child: Text('Ainda não avaliado'),
                ),
                for (var i = 1; i <= 5; i++)
                  DropdownMenuItem(value: i, child: Text('$i')),
              ],
              onChanged: enabled
                  ? (value) {
                      draft.scores[entry.key] = value == 0 ? null : value;
                      onChanged();
                    }
                  : null,
            ),
          ),
        Text(
          quadrant == null
              ? 'Defina impacto e proximidade para posicionar na matriz.'
              : '${opportunityQuadrantLabels[quadrant]} · $count/5 critérios avaliados',
          style: alnText(13, color: kAlnPrimary),
        ),
        const SizedBox(height: 8),
        Text(
          'As notas representam sua avaliação. Não comprovam retorno financeiro nem ativam automações.',
          style: alnText(11, color: kAlnTextSec),
        ),
        const SizedBox(height: 20),
      ],
    );
  }
}
