import 'package:flutter/material.dart';
import 'company_draft.dart';

class CompanyProcessOptions extends StatelessWidget {
  final CompanyDraft draft;
  final bool enabled;
  final VoidCallback onChanged;
  const CompanyProcessOptions({
    super.key,
    required this.draft,
    required this.enabled,
    required this.onChanged,
  });
  Widget select(
    String label,
    String value,
    Map<String, String> options,
    ValueChanged<String> apply,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: DropdownButtonFormField<String>(
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
      items: [
        for (final entry in options.entries)
          DropdownMenuItem(value: entry.key, child: Text(entry.value)),
      ],
      onChanged: enabled
          ? (value) {
              apply(value!);
              onChanged();
            }
          : null,
    ),
  );
  @override
  Widget build(BuildContext context) => Column(
    children: [
      select('Esta atividade se aplica?', draft.applicability, {
        'avaliar': 'Ainda preciso avaliar',
        'aplica': 'Sim, faz parte da operação',
        'nao_aplica': 'Não se aplica',
      }, (value) => draft.applicability = value),
      select('Como funciona hoje?', draft.maturity, {
        'desconhecida': 'Ainda não sei',
        'manual': 'Manual / informal',
        'padronizada': 'Processo padronizado',
        'automatizada': 'Automação em uso, com evidência',
      }, (value) => draft.maturity = value),
      select('Prioridade de melhoria', draft.priority, {
        'baixa': 'Baixa',
        'media': 'Média',
        'alta': 'Alta',
      }, (value) => draft.priority = value),
    ],
  );
}
