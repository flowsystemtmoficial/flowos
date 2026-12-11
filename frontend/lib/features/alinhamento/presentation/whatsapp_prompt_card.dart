import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../data/whatsapp_playbook_prompt.dart';

class WhatsappPromptCard extends StatelessWidget {
  const WhatsappPromptCard({super.key});

  Future<void> _copy(BuildContext context) async {
    try {
      await Clipboard.setData(
        const ClipboardData(text: whatsappPlaybookPrompt),
      );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Prompt copiado! Cole na IA e anexe o playbook.'),
        ),
      );
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Não foi possível copiar. Abra o prompt para selecionar o texto.',
          ),
        ),
      );
    }
  }

  void _preview(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Prompt para organizar o WhatsApp'),
        content: const SizedBox(
          width: 640,
          child: SingleChildScrollView(
            child: SelectableText(whatsappPlaybookPrompt),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Fechar'),
          ),
          FilledButton.icon(
            onPressed: () => _copy(dialogContext),
            icon: const Icon(Icons.copy_outlined),
            label: const Text('Copiar prompt'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Organize seu WhatsApp com IA',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          const SizedBox(height: 8),
          const Text(
            'Copie o prompt, cole na IA e anexe seu playbook para definir mercado, persona, oferta e infraestrutura.',
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: () => _copy(context),
                icon: const Icon(Icons.copy_outlined),
                label: const Text('Copiar prompt'),
              ),
              TextButton(
                onPressed: () => _preview(context),
                child: const Text('Ver prompt'),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
