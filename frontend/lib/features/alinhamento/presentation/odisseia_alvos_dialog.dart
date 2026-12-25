import 'package:flutter/material.dart';

import 'alinhamento_theme.dart';

/// Edita os objetivos, metas ou projetos de um trimestre (um por linha).
/// Devolve a lista nova (vazia apaga), ou nulo se cancelar.
Future<List<String>?> editarAlvosOdisseia(
  BuildContext context, {
  required String titulo,
  required List<String> atuais,
}) async {
  final ctrl = TextEditingController(text: atuais.join('\n'));
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: kAlnSurface,
      title: Text(titulo, style: alnText(17, weight: FontWeight.w800)),
      content: SizedBox(
        width: 520,
        child: TextField(
          controller: ctrl,
          autofocus: true,
          minLines: 4,
          maxLines: 10,
          style: alnText(14),
          decoration: const InputDecoration(labelText: 'Um por linha (até 6)', alignLabelWithHint: true),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Salvar')),
      ],
    ),
  );
  final linhas = [for (final l in ctrl.text.split('\n')) if (l.trim().isNotEmpty) l.trim()].take(6).toList();
  // O campo ainda é usado durante a animação de fechamento do diálogo.
  await Future<void>.delayed(const Duration(milliseconds: 300));
  ctrl.dispose();
  return ok == true ? linhas : null;
}
