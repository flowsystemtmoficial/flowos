import 'package:flutter/material.dart';
import '../data/triforce_memory.dart';
import 'alinhamento_theme.dart';

Future<bool> confirmMemoryRemoval(BuildContext context) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Excluir memória?'),
        content: const Text(
          'O registro será excluído. Conversas e respostas antigas do Mentor serão preservadas.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Voltar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    ) ??
    false;

class MemoryCard extends StatelessWidget {
  final MemoryRow row;
  final bool busy;
  final VoidCallback onEdit, onPin, onToggle, onDelete;
  const MemoryCard({
    super.key,
    required this.row,
    required this.busy,
    required this.onEdit,
    required this.onPin,
    required this.onToggle,
    required this.onDelete,
  });
  @override
  Widget build(BuildContext context) {
    final color = row['priority'] == 'critical'
        ? Colors.redAccent
        : row['priority'] == 'high'
        ? kAlnGold
        : kAlnPrimary;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: kAlnSurface.withValues(alpha: .8),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: .25)),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: Text(
              '${row['pinned'] == true ? '📌 ' : ''}${row['title']}',
              style: alnText(15, weight: FontWeight.w700),
            ),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                '${memoryCategories[row['category']] ?? row['category']} · ${memoryScopes[row['scope']] ?? row['scope']} · ${memoryPriorities[row['priority']] ?? row['priority']}\n${row['use_in_mentor'] == true ? 'Disponível para o Mentor' : 'Fora do contexto do Mentor'}',
                style: alnText(11, color: kAlnTextSec),
              ),
            ),
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: SelectableText(
                  '${row['body']}',
                  style: alnText(13).copyWith(height: 1.5),
                ),
              ),
              if ('${row['source'] ?? ''}'.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Origem: ${row['source']}',
                      style: alnText(11, color: kAlnTextSec),
                    ),
                  ),
                ),
              if ((row['tags'] as List? ?? []).isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final tag in row['tags'] as List)
                        Chip(
                          label: Text(
                            '$tag',
                            style: const TextStyle(fontSize: 11),
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
          Wrap(
            spacing: 4,
            children: [
              IconButton(
                tooltip: 'Editar memória',
                onPressed: busy ? null : onEdit,
                icon: const Icon(Icons.edit_outlined, size: 18),
              ),
              IconButton(
                tooltip: row['pinned'] == true ? 'Desafixar' : 'Fixar',
                onPressed: busy ? null : onPin,
                icon: Icon(
                  row['pinned'] == true
                      ? Icons.push_pin
                      : Icons.push_pin_outlined,
                  size: 18,
                  color: row['pinned'] == true ? kAlnGold : null,
                ),
              ),
              TextButton.icon(
                onPressed: busy ? null : onToggle,
                icon: Icon(
                  row['use_in_mentor'] == true
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  size: 16,
                ),
                label: Text(
                  row['use_in_mentor'] == true
                      ? 'Retirar do Mentor'
                      : 'Usar no Mentor',
                  style: const TextStyle(fontSize: 11),
                ),
              ),
              IconButton(
                tooltip: 'Excluir memória',
                onPressed: busy ? null : onDelete,
                icon: const Icon(Icons.delete_outline, size: 18),
              ),
            ],
          ),
        ],
      ),
      ),
    );
  }
}
