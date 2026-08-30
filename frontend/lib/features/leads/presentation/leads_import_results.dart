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
        ...results.asMap().entries.map((entry) {
          final index = entry.key;
          final lead = entry.value;
          final imported = lead['alreadyImported'] == true;
          final selected = selectedIndexes.contains(index);

          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
              color: const Color(0xFF0e0f14).withOpacity(0.4),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: selected ? Theme.of(context).primaryColor : Colors.white12,
              ),
            ),
            child: CheckboxListTile(
              value: imported ? false : selected,
              onChanged: imported ? null : (_) => onToggle(index),
              title: Text(
                lead['name']?.toString() ?? 'Sem nome',
                style: TextStyle(
                  color: imported ? Colors.white38 : Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (lead['address'] != null)
                    Text(lead['address'].toString(), style: const TextStyle(color: Colors.white54, fontSize: 12)),
                  const SizedBox(height: 4),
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
                      if (imported) _chip(Icons.check_circle, 'Já importado', color: Colors.greenAccent),
                    ],
                  ),
                ],
              ),
              controlAffinity: ListTileControlAffinity.leading,
              activeColor: Theme.of(context).primaryColor,
            ),
          );
        }),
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
