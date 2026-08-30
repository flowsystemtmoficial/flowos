import 'dart:ui';
import 'package:flutter/material.dart';
import 'grill_theme.dart';
import '../../../core/widgets/flow_app_bar_title.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/theme/flow_background.dart';
import '../../../core/auth/auth_service.dart';
import '../../../core/utils/url_helper.dart';
import 'providers/grill_menu_provider.dart';

const _kBackground = Color(0xFF0B0C10);
const _kSurface = Color(0xFF1F2833);
const _kTextSec = Color(0xFFC5C6C7);

class GrillAddItemScreen extends ConsumerStatefulWidget {
  const GrillAddItemScreen({super.key});

  @override
  ConsumerState<GrillAddItemScreen> createState() => _GrillAddItemScreenState();
}

class _GrillAddItemScreenState extends ConsumerState<GrillAddItemScreen> {
  final _formKey = GlobalKey<FormState>();
  String _selectedCategory = 'Carnes';
  String? _imageUrl;
  bool _isUploading = false;

  final _nomeController = TextEditingController();
  final _precoController = TextEditingController();
  final _descricaoController = TextEditingController();
  final _custoController = TextEditingController();
  final _estoqueController = TextEditingController(text: '0');
  final _estoqueMinController = TextEditingController(text: '0');

  @override
  void dispose() {
    _nomeController.dispose();
    _precoController.dispose();
    _descricaoController.dispose();
    _custoController.dispose();
    _estoqueController.dispose();
    _estoqueMinController.dispose();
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
          title: FlowAppBarTitle(title: 'Novo Item', icon: Icons.restaurant_menu, gradientColors: [Colors.orangeAccent, Colors.deepOrange]),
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
                Row(
                  children: [
                    Expanded(child: _buildTextField('Custo (R\$)', 'Ex: 40.00', Icons.money_off, isNumber: true, controller: _custoController)),
                    const SizedBox(width: 16),
                    Expanded(child: _buildTextField('Estoque inicial', '0', Icons.inventory, isNumber: true, controller: _estoqueController)),
                  ],
                ),
                const SizedBox(height: 20),
                _buildTextField('Estoque mínimo', '0', Icons.warning_amber_outlined, isNumber: true, controller: _estoqueMinController),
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
    return GestureDetector(
      onTap: _isUploading ? null : () async {
        final picker = ImagePicker();
        final XFile? image = await picker.pickImage(source: ImageSource.gallery);
        
        if (image != null) {
          setState(() {
            _isUploading = true;
          });
          
          try {
            final bytes = await image.readAsBytes();
            final prefs = await SharedPreferences.getInstance();
            final token = prefs.getString('auth_jwt_token') ?? '';

            final authService = ref.read(authServiceProvider);
            final uploadedUrl = await authService.uploadFile(
              token: token,
              fileBytes: bytes,
              filename: image.name,
            );

            setState(() {
              _imageUrl = uploadedUrl;
            });
          } catch (e) {
            debugPrint("Error uploading image: $e");
          } finally {
            if (mounted) {
              setState(() {
                _isUploading = false;
              });
            }
          }
        }
      },
      child: Center(
        child: Stack(
          alignment: Alignment.bottomRight,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(70),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 12.0, sigmaY: 12.0),
              child: Container(
                width: 140,
                height: 140,
                decoration: BoxDecoration(
                  color: const Color(0xFF09090B).withValues(alpha: 0.8),
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFF1F2937), width: 1.0),
                ),
                child: _isUploading 
                    ? Center(child: CircularProgressIndicator(color: grillPrimary(context)))
                    : _imageUrl != null && _imageUrl!.isNotEmpty
                        ? Image.network(normalizeUrl(_imageUrl), fit: BoxFit.cover)
                        : const Icon(Icons.add_a_photo_outlined, size: 40, color: Colors.white38),
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: grillPrimary(context),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.edit, size: 20, color: Colors.white),
          ),
        ],
        ),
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
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 12.0, sigmaY: 12.0),
            child: TextFormField(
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
                fillColor: const Color(0xFF09090B).withValues(alpha: 0.8),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: const BorderSide(color: Color(0xFF1F2937)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: const BorderSide(color: Color(0xFF1F2937)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(color: grillPrimary(context), width: 1.5),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDropdown() {
    final categoriesAsync = ref.watch(grillMenuCategoriesProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Categoria',
          style: TextStyle(color: Colors.white70, fontSize: 14, fontWeight: FontWeight.w500),
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 12.0, sigmaY: 12.0),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFF09090B).withValues(alpha: 0.8),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFF1F2937)),
              ),
              child: categoriesAsync.when(
                data: (categories) {
                  return DropdownButtonHideUnderline(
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
                      items: [
                        const DropdownMenuItem(value: 'Carnes', child: Text('Carnes')), // Default fallback
                        ...categories.map((c) => DropdownMenuItem(value: c.nome, child: Text(c.nome)))
                      ],
                    ),
                  );
                },
                loading: () => Center(child: CircularProgressIndicator(color: grillPrimary(context))),
                error: (e, st) => const Text('Erro ao carregar categorias', style: TextStyle(color: Colors.red)),
              ),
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
            imageUrl: _imageUrl,
          );

          ref.read(grillMenuProvider.notifier).adicionarProduto(
            novoProduto,
            estoqueAtual: double.tryParse(_estoqueController.text.replaceAll(',', '.')) ?? 0,
            estoqueMinimo: double.tryParse(_estoqueMinController.text.replaceAll(',', '.')) ?? 0,
            custo: double.tryParse(_custoController.text.replaceAll(',', '.')) ?? 0,
          );

          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Item cadastrado com sucesso!'), backgroundColor: Colors.green),
          );
          context.pop();
        }
      },
      style: ElevatedButton.styleFrom(
        backgroundColor: grillPrimary(context),
        padding: const EdgeInsets.symmetric(vertical: 18),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        elevation: 8,
        shadowColor: grillPrimary(context).withValues(alpha: 0.5),
      ),
      child: const Text(
        'Salvar Novo Item',
        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
      ),
    );
  }
}
