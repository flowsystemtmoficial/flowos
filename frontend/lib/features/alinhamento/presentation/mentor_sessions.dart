import 'package:flutter/material.dart';
import '../data/mentor_repository.dart';
import 'alinhamento_theme.dart';

class MentorSessions extends StatelessWidget {
  final List<MentorRow> sessions;
  final String? selected;
  final bool busy;
  final ValueChanged<MentorRow> onSelect, onDelete;
  final VoidCallback onNew;
  const MentorSessions({
    super.key,
    required this.sessions,
    this.selected,
    required this.busy,
    required this.onSelect,
    required this.onDelete,
    required this.onNew,
  });
  @override
  Widget build(BuildContext context) => Column(
    children: [
      Padding(
        padding: const EdgeInsets.all(14),
        child: SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: busy ? null : onNew,
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Nova conversa'),
          ),
        ),
      ),
      Expanded(
        child: sessions.isEmpty
            ? Center(
                child: Text(
                  'Suas conversas ficam aqui.',
                  style: alnText(12, color: kAlnTextSec),
                ),
              )
            : ListView.builder(
                itemCount: sessions.length,
                itemBuilder: (context, index) {
                  final row = sessions[index];
                  return ListTile(
                    selected: selected == row['id'],
                    selectedTileColor: kAlnPrimary.withValues(alpha: .12),
                    title: Text(
                      '${row['title']}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: alnText(12),
                    ),
                    subtitle: Text(
                      mentorFocusLabels[row['focus']] ?? 'Visão geral',
                      style: alnText(10, color: kAlnTextSec),
                    ),
                    onTap: busy ? null : () => onSelect(row),
                    trailing: IconButton(
                      tooltip: 'Excluir conversa',
                      icon: const Icon(Icons.delete_outline, size: 17),
                      onPressed: busy ? null : () => onDelete(row),
                    ),
                  );
                },
              ),
      ),
    ],
  );
}
