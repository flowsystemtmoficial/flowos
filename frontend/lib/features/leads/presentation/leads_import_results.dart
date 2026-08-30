import 'package:flutter/material.dart';
import '../data/leads_constants.dart';

class LeadsImportResults extends StatelessWidget {
  final List<Map<String, dynamic>> results;
  final Set<int> selectedIndexes;
  final bool isImporting;
  final ValueChanged<int> onToggle;
  final VoidCallback onToggleAll;
  final VoidCallback onImport;

  const LeadsImportResults({
    super.key,
    required this.results,
    required this.selectedIndexes,
    required this.isImporting,
    required this.onToggle,
    required this.onToggleAll,
    required this.onImport,
  });

  @override
  Widget build(BuildContext context) {
    if (results.isEmpty) return const SizedBox.shrink();

    final importableIndexes = <int>[];
    for (var i = 0; i < results.length; i++) {
      if (results[i]['alreadyImported'] != true) importableIndexes.add(i);
    }

    final allSelected = importableIndexes.isNotEmpty &&
        importableIndexes.every(selectedIndexes.contains);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '${results.length} empresas encontradas',
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
              ),
            ),
            TextButton(
              onPressed: importableIndexes.isEmpty ? null : onToggleAll,
              child: Text(allSelected ? 'Desmarcar todos' : 'Selecionar todos'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ...results.asMap().entries.map((entry) => _ImportResultTile(
              index: entry.key,
              lead: entry.value,
              selected: selectedIndexes.contains(entry.key),
              onToggle: onToggle,
            )),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: (isImporting || selectedIndexes.isEmpty) ? null : onImport,
          icon: isImporting
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                )
              : const Icon(Icons.download),
          label: Text(
            isImporting
                ? 'Importando...'
                : 'Importar ${selectedIndexes.length} selecionado(s)',
          ),
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFF10B981),
            padding: const EdgeInsets.symmetric(vertical: 14),
          ),
        ),
      ],
    );
  }
}

class _ImportResultTile extends StatelessWidget {
  final int index;
  final Map<String, dynamic> lead;
  final bool selected;
  final ValueChanged<int> onToggle;

  const _ImportResultTile({
    required this.index,
    required this.lead,
    required this.selected,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final imported = lead['alreadyImported'] == true;
    final borderColor = selected ? Theme.of(context).primaryColor : Colors.white12;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF0e0f14).withOpacity(0.4),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: imported ? null : () => onToggle(index),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Checkbox(
                  value: imported ? false : selected,
                  onChanged: imported ? null : (_) => onToggle(index),
                  activeColor: Theme.of(context).primaryColor,
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        lead['name']?.toString() ?? 'Sem nome',
                        style: TextStyle(
                          color: imported ? Colors.white38 : Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (lead['address'] != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          lead['address'].toString(),
                          style: const TextStyle(color: Colors.white54, fontSize: 12),
                        ),
                      ],
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          if (lead['phone'] != null)
                            _chip(Icons.phone, lead['phone'].toString()),
                          if (lead['googleRating'] != null)
                            _chip(Icons.star, lead['googleRating'].toString()),
                          _chip(
                            Icons.apps,
                            LeadsConstants.productName(lead['productId']?.toString()),
                            color: LeadsConstants.productColor(lead['productId']?.toString()),
                          ),
                          if (imported)
                            _chip(Icons.check_circle, 'Já importado', color: Colors.greenAccent),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _chip(IconData icon, String label, {Color? color}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: (color ?? Colors.white24).withOpacity(0.15),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color ?? Colors.white54),
          const SizedBox(width: 4),
          Text(label, style: TextStyle(color: color ?? Colors.white54, fontSize: 11)),
        ],
      ),
    );
  }
}
