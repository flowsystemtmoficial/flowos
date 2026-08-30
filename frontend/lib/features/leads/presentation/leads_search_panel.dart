import 'package:flutter/material.dart';

class LeadsSearchPanel extends StatelessWidget {
  final TextEditingController nicheController;
  final TextEditingController cityController;
  final String selectedProductId;
  final List<Map<String, dynamic>> products;
  final bool isSearching;
  final ValueChanged<String> onProductChanged;
  final VoidCallback onSearch;

  const LeadsSearchPanel({
    super.key,
    required this.nicheController,
    required this.cityController,
    required this.selectedProductId,
    required this.products,
    required this.isSearching,
    required this.onProductChanged,
    required this.onSearch,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF0e0f14).withOpacity(0.5),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Buscar empresas no Google Maps',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Informe o nicho, a cidade e o produto alvo para importar leads.',
            style: TextStyle(color: Colors.white54, fontSize: 13),
          ),
          const SizedBox(height: 20),
          TextField(
            controller: nicheController,
            style: const TextStyle(color: Colors.white),
            decoration: _inputDecoration('Nicho', hint: 'Ex: barbearias, academias, restaurantes'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: cityController,
            style: const TextStyle(color: Colors.white),
            decoration: _inputDecoration('Cidade', hint: 'Ex: Itapipoca, Fortaleza'),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            value: selectedProductId,
            dropdownColor: const Color(0xFF1F2833),
            style: const TextStyle(color: Colors.white),
            decoration: _inputDecoration('Produto alvo'),
            items: products
                .map(
                  (p) => DropdownMenuItem<String>(
                    value: p['id'] as String,
                    child: Row(
                      children: [
                        Icon(p['icon'] as IconData, size: 18, color: p['color'] as Color),
                        const SizedBox(width: 8),
                        Text(p['name'] as String),
                      ],
                    ),
                  ),
                )
                .toList(),
            onChanged: (v) {
              if (v != null) onProductChanged(v);
            },
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: isSearching ? null : onSearch,
            icon: isSearching
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : const Icon(Icons.search),
            label: Text(isSearching ? 'Buscando...' : 'Buscar no Google Maps'),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).primaryColor,
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
          ),
        ],
      ),
    );
  }

  InputDecoration _inputDecoration(String label, {String? hint}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      labelStyle: const TextStyle(color: Colors.white54),
      hintStyle: const TextStyle(color: Colors.white24),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Colors.white24),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.white.withOpacity(0.5)),
      ),
    );
  }
}
