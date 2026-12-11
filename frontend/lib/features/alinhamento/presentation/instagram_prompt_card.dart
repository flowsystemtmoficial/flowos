import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../data/instagram_playbook_prompt.dart';

class InstagramPromptCard extends StatelessWidget {
  const InstagramPromptCard({super.key});

  Future<void> _copy(BuildContext context) async {
    try {
      await Clipboard.setData(
        const ClipboardData(text: instagramPlaybookPrompt),
      );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Prompt do Instagram copiado! Cole na IA e anexe o playbook.'),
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
        title: const Row(
          children: [
            Icon(Icons.camera_alt_outlined, color: Color(0xFFE1306C), size: 22),
            SizedBox(width: 8),
            Text('Prompt para posicionar o Instagram'),
          ],
        ),
        content: const SizedBox(
          width: 640,
          child: SingleChildScrollView(
            child: SelectableText(instagramPlaybookPrompt),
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
          const Row(
            children: [
              Icon(Icons.camera_alt_rounded, color: Color(0xFFE1306C), size: 20),
              SizedBox(width: 8),
              Text(
                'Posicione seu Instagram com IA',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'Copie o prompt, cole na IA e anexe seu playbook para definir bio de alta conversão, destaques, esteira de conteúdo e scripts de Direct.',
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
