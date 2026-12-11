import 'package:flutter/material.dart';

Future<Map<String, dynamic>?> editInfrastructureMemory(
  BuildContext context,
) async {
  final form = GlobalKey<FormState>();
  final title = TextEditingController(),
      content = TextEditingController(),
      evidence = TextEditingController();
  try {
    return await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Registrar memória do negócio'),
        content: SizedBox(
          width: 520,
          child: SingleChildScrollView(
            child: Form(
              key: form,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Registre uma regra, procedimento ou observação conferida. Conversas de alunos não viram instruções automaticamente.',
                  ),
                  TextFormField(
                    controller: title,
                    maxLength: 160,
                    decoration: const InputDecoration(labelText: 'Título'),
                    validator: (v) => v == null || v.trim().isEmpty
                        ? 'Informe o título'
                        : null,
                  ),
                  TextFormField(
                    controller: content,
                    maxLength: 4000,
                    maxLines: 5,
                    decoration: const InputDecoration(
                      labelText: 'Regra ou conhecimento confirmado',
                    ),
                    validator: (v) => v == null || v.trim().isEmpty
                        ? 'Informe o conteúdo'
                        : null,
                  ),
                  TextFormField(
                    controller: evidence,
                    maxLength: 1000,
                    decoration: const InputDecoration(
                      labelText: 'Origem e evidência',
                    ),
                    validator: (v) => v == null || v.trim().isEmpty
                        ? 'Informe a origem'
                        : null,
                  ),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Voltar'),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) {
                Navigator.pop(context, {
                  'title': title.text,
                  'content': content.text,
                  'evidence': evidence.text,
                });
              }
            },
            child: const Text('Confirmar informação'),
          ),
        ],
      ),
    );
  } finally {
    title.dispose();
    content.dispose();
    evidence.dispose();
  }
}
