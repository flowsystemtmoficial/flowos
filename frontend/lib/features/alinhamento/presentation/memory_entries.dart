import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../data/triforce_memory.dart';
import 'alinhamento_theme.dart';
import 'memory_card.dart';

class MemoryEntries extends StatelessWidget {
  final MemoryRow data;
  final bool exporting, busy;
  final int offset;
  final ValueChanged<int> onPage;
  final ValueChanged<MemoryRow> onEdit, onPin, onToggle, onDelete;
  const MemoryEntries({
    super.key,
    required this.data,
    required this.exporting,
    required this.busy,
    required this.offset,
    required this.onPage,
    required this.onEdit,
    required this.onPin,
    required this.onToggle,
    required this.onDelete,
  });
  @override
  Widget build(BuildContext context) {
    final entries = (data['entries'] as List? ?? [])
        .map((row) => Map<String, dynamic>.from(row))
        .toList();
    return Column(
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: Text(
            '${data['total']} memórias · ${entries.length} nesta página',
            style: alnText(12, color: kAlnTextSec),
          ),
        ),
        const SizedBox(height: 10),
        Expanded(
          child: exporting
              ? _MemoryExport(entries: entries)
              : entries.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.bookmarks_outlined,
                        size: 48,
                        color: kAlnBorder,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Nenhuma memória encontrada.\nAdicione sua primeira memória ou ajuste os filtros.',
                        textAlign: TextAlign.center,
                        style: alnText(13, color: kAlnTextSec),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  itemCount: entries.length,
                  itemBuilder: (context, index) {
                    final row = entries[index];
                    return MemoryCard(
                      row: row,
                      busy: busy,
                      onEdit: () => onEdit(row),
                      onPin: () => onPin(row),
                      onToggle: () => onToggle(row),
                      onDelete: () => onDelete(row),
                    );
                  },
                ),
        ),
        if (offset > 0 || data['next'] != null)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 12,
            children: [
              OutlinedButton(
                onPressed: offset == 0
                    ? null
                    : () => onPage((offset - 50).clamp(0, 100000)),
                child: const Text('Anterior'),
              ),
              OutlinedButton(
                onPressed: data['next'] == null
                    ? null
                    : () => onPage(data['next'] as int),
                child: const Text('Próxima'),
              ),
            ],
          ),
      ],
    );
  }
}

class _MemoryExport extends StatelessWidget {
  final List<MemoryRow> entries;
  const _MemoryExport({required this.entries});
  Future<void> copy(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: exportMemoryEntries(entries)));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${entries.length} memórias copiadas.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => ListView(
    children: [
      Text(
        'Copiar memórias exibidas',
        style: alnText(20, weight: FontWeight.w700),
      ),
      const SizedBox(height: 12),
      Text(
        'A cópia inclui somente as ${entries.length} memórias desta página, respeitando os filtros. O conteúdo vai para a área de transferência; nada é enviado automaticamente para outra IA.',
        style: alnText(13, color: kAlnTextSec),
      ),
      const SizedBox(height: 16),
      FilledButton.icon(
        onPressed: entries.isEmpty ? null : () => copy(context),
        icon: const Icon(Icons.copy),
        label: Text('Copiar ${entries.length} memórias'),
      ),
      for (final row in entries)
        ListTile(
          title: Text('${row['title']}', style: alnText(13)),
          subtitle: Text(
            memoryCategories[row['category']] ?? '',
            style: alnText(11, color: kAlnTextSec),
          ),
        ),
    ],
  );
}
