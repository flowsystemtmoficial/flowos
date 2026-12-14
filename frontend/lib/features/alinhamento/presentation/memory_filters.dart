import 'package:flutter/material.dart';
import '../data/triforce_memory.dart';
import 'alinhamento_theme.dart';

InputDecoration _memoryField({String? hint, String? label, Widget? prefix}) =>
    InputDecoration(
      hintText: hint,
      labelText: label,
      hintStyle: alnText(13, color: kAlnTextSec),
      prefixIcon: prefix,
      filled: true,
      fillColor: kAlnSurface,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: kAlnBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: kAlnBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: kAlnPrimary),
      ),
    );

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
    width: 180,
    child: DropdownButtonFormField<String>(
      initialValue: value,
      isExpanded: true,
      dropdownColor: kAlnSurfaceAlt,
      decoration: _memoryField(label: label),
      items: [
        const DropdownMenuItem(value: '', child: Text('Todas')),
        for (final entry in options.entries)
          DropdownMenuItem(value: entry.key, child: Text(entry.value)),
      ],
      onChanged: (value) => apply(value!),
    ),
  );
  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 10,
    runSpacing: 10,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 260, maxWidth: 420),
        child: SizedBox(
          width: 420,
          child: TextField(
            onChanged: onSearch,
            decoration: _memoryField(
              hint: 'Buscar por título, conteúdo ou etiqueta',
              prefix: const Icon(Icons.search, size: 20),
            ),
          ),
        ),
      ),
      select('Categoria', category, memoryCategories, onCategory),
      select('Área', scope, memoryScopes, onScope),
    ],
  );
}
