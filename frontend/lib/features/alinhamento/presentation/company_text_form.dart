import 'package:flutter/material.dart';
import '../data/company_map.dart';
import 'alinhamento_theme.dart';

class CompanyTextFields extends StatelessWidget {
  final Map<String, TextEditingController> controllers;
  final Map<String, String> labels;
  final bool enabled;
  const CompanyTextFields({
    super.key,
    required this.controllers,
    required this.labels,
    this.enabled = true,
  });
  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final entry in labels.entries)
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: TextFormField(
            controller: controllers[entry.key],
            enabled: enabled,
            minLines: entry.key == 'flow' ? 4 : 1,
            maxLines: entry.key == 'flow' ? 10 : 4,
            style: alnText(13),
            decoration: InputDecoration(
              labelText: entry.value,
              alignLabelWithHint: true,
              border: const OutlineInputBorder(),
            ),
          ),
        ),
    ],
  );
}

Map<String, TextEditingController> companyControllers(
  Map<String, String> labels,
  dynamic values,
) => {
  for (final key in labels.keys)
    key: TextEditingController(text: '${companyRow(values)[key] ?? ''}'),
};
CompanyRow companyControllerValues(
  Map<String, TextEditingController> controllers,
) => {
  for (final entry in controllers.entries) entry.key: entry.value.text.trim(),
};

Future<bool> confirmCompanyDiscard(BuildContext context) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Descartar alterações?'),
        content: const Text('O preenchimento ainda não foi salvo.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Continuar editando'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Descartar'),
          ),
        ],
      ),
    ) ??
    false;
