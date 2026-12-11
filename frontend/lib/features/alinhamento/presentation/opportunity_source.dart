import 'package:flutter/material.dart';
import '../data/company_map.dart';
import 'alinhamento_theme.dart';
import 'opportunity_draft.dart';

class OpportunitySource extends StatelessWidget {
  final OpportunityDraft draft;
  final List<CompanyRow> processes;
  final bool enabled;
  final VoidCallback onChanged;
  const OpportunitySource({
    super.key,
    required this.draft,
    required this.processes,
    required this.enabled,
    required this.onChanged,
  });
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (draft.row['source_changed'] == true)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(
            'O processo de origem mudou após esta oportunidade ser registrada. Revise a proposta e as notas; a avaliação anterior foi preservada.',
            style: alnText(12, color: Colors.orangeAccent),
          ),
        ),
      if (draft.row['source_applicability'] == 'nao_aplica')
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(
            'O processo de origem foi marcado como não aplicável. Confira se esta oportunidade ainda faz sentido.',
            style: alnText(12, color: Colors.orangeAccent),
          ),
        ),
      if (draft.row['id'] == null)
        DropdownButtonFormField<String>(
          initialValue: draft.sourceId ?? '',
          isExpanded: true,
          decoration: const InputDecoration(
            labelText: 'Processo de origem (opcional)',
            border: OutlineInputBorder(),
          ),
          items: [
            const DropdownMenuItem(
              value: '',
              child: Text('Ideia independente'),
            ),
            for (final process in processes)
              DropdownMenuItem(
                value: '${process['id']}',
                child: Text(
                  '${process['name']}',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: enabled
              ? (value) {
                  draft.sourceId = value == '' ? null : value;
                  onChanged();
                }
              : null,
        )
      else if (draft.sourceId != null)
        Text(
          'Origem: ${draft.row['source_name'] ?? companyRow(draft.row['source_snapshot'])['name'] ?? 'Processo do mapa'}',
          style: alnText(12, color: kAlnTextSec),
        ),
    ],
  );
}
