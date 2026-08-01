import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/flow_background.dart';
import 'providers/grill_menu_provider.dart';

const _kBackground = Color(0xFF0B0C10);
const _kSurface = Color(0xFF1F2833);
const _kBrasa = Color(0xFFFF4500);
const _kTextSec = Color(0xFFC5C6C7);

class GrillAddItemScreen extends ConsumerStatefulWidget {
  const GrillAddItemScreen({super.key});

  @override
  ConsumerState<GrillAddItemScreen> createState() => _GrillAddItemScreenState();
}

class _GrillAddItemScreenState extends ConsumerState<GrillAddItemScreen> {
  final _formKey = GlobalKey<FormState>();
  String _selectedCategory = 'Carnes';

  final _nomeController = TextEditingController();
  final _precoController = TextEditingController();
  final _descricaoController = TextEditingController();

  @override
  void dispose() {
    _nomeController.dispose();
    _precoController.dispose();
    _descricaoController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FlowBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.close, color: Colors.white),
            onPressed: () => context.pop(),
          ),
          title: const Text('Novo Item', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          centerTitle: true,
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildPhotoUpload(),
                const SizedBox(height: 32),
                _buildTextField('Nome do Produto', 'Ex: Picanha na Brasa', Icons.fastfood_outlined, controller: _nomeController),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: _buildTextField('Preço (R\$)', 'Ex: 120.00', Icons.attach_money, isNumber: true, controller: _precoController),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: _buildDropdown(),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                _buildTextField('Descrição (Opcional)', 'Detalhes do prato...', Icons.description_outlined, maxLines: 3, controller: _descricaoController),
                const SizedBox(height: 40),
                _buildSaveButton(),
                const SizedBox(height: 60), // Extra padding at bottom
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPhotoUpload() {
    return Center(
      child: Stack(
        alignment: Alignment.bottomRight,
        children: [
          Container(
            width: 140,
            height: 140,
            decoration: BoxDecoration(
              color: const Color(0xFF161B22).withOpacity(0.8),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white.withOpacity(0.1), width: 2),
            ),
            child: const Icon(Icons.add_a_photo_outlined, size: 40, color: Colors.white38),
          ),
          Container(
            padding: const EdgeInsets.all(8),
            decoration: const BoxDecoration(
              color: _kBrasa,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.edit, size: 20, color: Colors.white),
          ),
        ],
      ),
    );
  }

  Widget _buildTextField(String label, String hint, IconData icon, {bool isNumber = false, int maxLines = 1, TextEditingController? controller}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(color: Colors.white70, fontSize: 14, fontWeight: FontWeight.w500),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          style: const TextStyle(color: Colors.white),
          keyboardType: isNumber ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text,
          maxLines: maxLines,
          validator: (value) {
            if (value == null || value.isEmpty) {
              return 'Campo obrigatório';
            }
            return null;
          },
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(color: Colors.white24),
            prefixIcon: maxLines == 1 ? Icon(icon, color: Colors.white38) : null,
            filled: true,
            fillColor: const Color(0xFF161B22).withOpacity(0.8),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(color: Colors.white.withOpacity(0.05)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(color: Colors.white.withOpacity(0.05)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: _kBrasa, width: 1.5),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDropdown() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Categoria',
          style: TextStyle(color: Colors.white70, fontSize: 14, fontWeight: FontWeight.w500),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          decoration: BoxDecoration(
            color: const Color(0xFF161B22).withOpacity(0.8),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withOpacity(0.05)),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: _selectedCategory,
              dropdownColor: const Color(0xFF1F2833),
              icon: const Icon(Icons.arrow_drop_down, color: Colors.white38),
              isExpanded: true,
              style: const TextStyle(color: Colors.white, fontSize: 16),
              onChanged: (String? newValue) {
                if (newValue != null) {
                  setState(() => _selectedCategory = newValue);
                }
              },
              items: <String>['Carnes', 'Bebidas', 'Acompanhamentos', 'Sobremesas']
                  .map<DropdownMenuItem<String>>((String value) {
                return DropdownMenuItem<String>(
                  value: value,
                  child: Text(value),
                );
              }).toList(),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSaveButton() {
    return ElevatedButton(
      onPressed: () {
        if (_formKey.currentState!.validate()) {
          final preco = double.tryParse(_precoController.text.replaceAll(',', '.')) ?? 0.0;
          
          final novoProduto = Produto(
            id: DateTime.now().millisecondsSinceEpoch.toString(),
            nome: _nomeController.text,
            descricao: _descricaoController.text,
            preco: preco,
            categoria: _selectedCategory,
          );

          ref.read(grillMenuProvider.notifier).adicionarProduto(novoProduto);

          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Item cadastrado com sucesso!'), backgroundColor: Colors.green),
          );
          context.pop();
        }
      },
      style: ElevatedButton.styleFrom(
        backgroundColor: _kBrasa,
        padding: const EdgeInsets.symmetric(vertical: 18),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        elevation: 8,
        shadowColor: _kBrasa.withOpacity(0.5),
      ),
      child: const Text(
        'Salvar Novo Item',
        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
      ),
    );
  }
}
