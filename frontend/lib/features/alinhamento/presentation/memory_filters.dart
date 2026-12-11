import 'package:flutter/material.dart';
import '../data/triforce_memory.dart';

class MemoryFilters extends StatelessWidget {
  final String category, scope;
  final ValueChanged<String> onSearch, onCategory, onScope;
  const MemoryFilters({
    super.key,
    required this.category,
    required this.scope,
    required this.onSearch,
    required this.onCategory,
    required this.onScope,
  });
  Widget select(
    String label,
    String value,
    Map<String, String> options,
    ValueChanged<String> apply,
  ) => SizedBox(
    width: 220,
    child: DropdownButtonFormField<String>(
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
      items: [
        const DropdownMenuItem(value: '', child: Text('Todas')),
        for (final entry in options.entries)
          DropdownMenuItem(value: entry.key, child: Text(entry.value)),
      ],
      onChanged: (value) => apply(value!),
    ),
  );
  @override
  Widget build(BuildContext context) => Column(
    children: [
      TextField(
        onChanged: onSearch,
        decoration: const InputDecoration(
          hintText: 'Buscar por título, conteúdo ou etiqueta',
          prefixIcon: Icon(Icons.search),
          border: OutlineInputBorder(),
        ),
      ),
      const SizedBox(height: 12),
      Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          select('Categoria', category, memoryCategories, onCategory),
          select('Área', scope, memoryScopes, onScope),
        ],
      ),
    ],
  );
}
