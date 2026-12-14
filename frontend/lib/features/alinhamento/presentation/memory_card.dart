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

class _MetaChip extends StatelessWidget {
  final String label;
  final Color color;
  final bool filled;
  const _MetaChip(this.label, {required this.color, this.filled = false});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: filled ? color.withValues(alpha: .16) : kAlnSurfaceAlt,
      borderRadius: BorderRadius.circular(999),
      border: Border.all(
        color: filled ? color.withValues(alpha: .35) : kAlnBorder,
      ),
    ),
    child: Text(
      label,
      style: alnText(
        11,
        color: filled ? color : kAlnTextSec,
        weight: FontWeight.w600,
      ),
    ),
  );
}

class MemoryCard extends StatefulWidget {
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
  State<MemoryCard> createState() => _MemoryCardState();
}

class _MemoryCardState extends State<MemoryCard> {
  bool hover = false;

  Widget action({
    required String tooltip,
    required IconData icon,
    required VoidCallback onTap,
    Color? color,
  }) => IconButton(
    tooltip: tooltip,
    onPressed: widget.busy ? null : onTap,
    visualDensity: VisualDensity.compact,
    iconSize: 18,
    color: color ?? kAlnTextSec,
    icon: Icon(icon),
  );

  @override
  Widget build(BuildContext context) {
    final row = widget.row;
    final pinned = row['pinned'] == true;
    final inMentor = row['use_in_mentor'] == true;
    final color = row['priority'] == 'critical'
        ? Colors.redAccent
        : row['priority'] == 'high'
        ? kAlnGold
        : kAlnPrimary;
    final tags = row['tags'] as List? ?? [];
    final source = '${row['source'] ?? ''}';
    return MouseRegion(
      onEnter: (_) => setState(() => hover = true),
      onExit: (_) => setState(() => hover = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        margin: const EdgeInsets.only(bottom: 10),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: hover ? kAlnSurfaceAlt : kAlnSurface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: hover ? color.withValues(alpha: .45) : kAlnBorder,
          ),
        ),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(width: 3, color: color),
              Expanded(
                child: Material(
                  type: MaterialType.transparency,
                  child: Theme(
                    data: Theme.of(
                      context,
                    ).copyWith(dividerColor: Colors.transparent),
                    child: ExpansionTile(
                      tilePadding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
                      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      expandedCrossAxisAlignment: CrossAxisAlignment.start,
                      title: Row(
                        children: [
                          if (pinned)
                            const Padding(
                              padding: EdgeInsets.only(right: 6),
                              child: Icon(
                                Icons.push_pin,
                                size: 14,
                                color: kAlnGold,
                              ),
                            ),
                          Expanded(
                            child: Text(
                              '${row['title']}',
                              style: alnText(15, weight: FontWeight.w700),
                            ),
                          ),
                        ],
                      ),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            _MetaChip(
                              '${memoryCategories[row['category']] ?? row['category']}',
                              color: kAlnPrimary,
                            ),
                            _MetaChip(
                              '${memoryScopes[row['scope']] ?? row['scope']}',
                              color: kAlnPrimary,
                            ),
                            _MetaChip(
                              '${memoryPriorities[row['priority']] ?? row['priority']}',
                              color: color,
                              filled: true,
                            ),
                            _MetaChip(
                              inMentor ? 'No Mentor' : 'Fora do Mentor',
                              color: inMentor
                                  ? Colors.greenAccent.shade400
                                  : kAlnTextSec,
                              filled: inMentor,
                            ),
                          ],
                        ),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          action(
                            tooltip: 'Editar memória',
                            icon: Icons.edit_outlined,
                            onTap: widget.onEdit,
                          ),
                          action(
                            tooltip: pinned ? 'Desafixar' : 'Fixar',
                            icon: pinned
                                ? Icons.push_pin
                                : Icons.push_pin_outlined,
                            color: pinned ? kAlnGold : null,
                            onTap: widget.onPin,
                          ),
                          action(
                            tooltip: inMentor
                                ? 'Retirar do Mentor'
                                : 'Usar no Mentor',
                            icon: inMentor
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                            color: inMentor ? kAlnPrimary : null,
                            onTap: widget.onToggle,
                          ),
                          action(
                            tooltip: 'Excluir memória',
                            icon: Icons.delete_outline,
                            color: Colors.redAccent.withValues(alpha: .8),
                            onTap: widget.onDelete,
                          ),
                          const Icon(
                            Icons.expand_more,
                            color: kAlnTextSec,
                            size: 20,
                          ),
                        ],
                      ),
                      children: [
                        const Divider(color: kAlnBorder, height: 20),
                        SelectableText(
                          '${row['body']}',
                          style: alnText(
                            13,
                            color: const Color(0xFFD1D5DB),
                          ).copyWith(height: 1.55),
                        ),
                        if (source.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 12),
                            child: Text(
                              'Origem: $source',
                              style: alnText(11, color: kAlnTextSec),
                            ),
                          ),
                        if (tags.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 10),
                            child: Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                for (final tag in tags)
                                  _MetaChip('#$tag', color: kAlnPrimary),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
