import 'dart:ui';
import 'package:flutter/material.dart';
import '../../../core/widgets/flow_app_bar_title.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import '../../../core/network/convex_client.dart';
import '../../../core/theme/flow_background.dart';
import 'providers/grill_menu_provider.dart';

const _kBackground = Color(0xFF0B0C10);
const _kSurface = Color(0xFF1F2833);
const _kBrasa = Color(0xFFFF4500);
const _kTextSec = Color(0xFFC5C6C7);

class GrillEditItemScreen extends ConsumerStatefulWidget {
  final String productId;

  const GrillEditItemScreen({super.key, required this.productId});

  @override
  ConsumerState<GrillEditItemScreen> createState() => _GrillEditItemScreenState();
}

class _GrillEditItemScreenState extends ConsumerState<GrillEditItemScreen> {
  final _formKey = GlobalKey<FormState>();
  String _selectedCategory = 'Carnes';

  final _nomeController = TextEditingController();
  final _precoController = TextEditingController();
  final _descricaoController = TextEditingController();
  String? _imageUrl;
  bool _isUploading = false;
  
  Produto? _produtoOriginal;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final produtos = ref.read(grillMenuProvider);
      final produto = produtos.where((p) => p.id == widget.productId).firstOrNull;
      if (produto != null) {
        setState(() {
          _produtoOriginal = produto;
          _nomeController.text = produto.nome;
          _precoController.text = produto.preco.toStringAsFixed(2);
          _descricaoController.text = produto.descricao;
          _selectedCategory = produto.categoria;
          _imageUrl = produto.imageUrl;
        });
      } else {
        context.pop();
      }
    });
  }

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
          title: FlowAppBarTitle(title: 'Editar Item', icon: Icons.restaurant_menu, gradientColors: [Colors.orangeAccent, Colors.deepOrange]),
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
    return GestureDetector(
      onTap: _isUploading ? null : () async {
        final picker = ImagePicker();
        final XFile? image = await picker.pickImage(source: ImageSource.gallery);
        
        if (image != null) {
          setState(() {
            _isUploading = true;
          });
          
          try {
            final convex = ref.read(convexClientProvider);
            
            // 1. Generate upload URL
            final uploadUrl = await convex.mutation('api:generateUploadUrl', <String, dynamic>{});
            
            if (uploadUrl != null && uploadUrl is String) {
              // 2. Post file to URL
              final bytes = await image.readAsBytes();
              final uri = Uri.parse(uploadUrl);
              
              final request = http.Request('POST', uri);
              request.headers['Content-Type'] = 'image/jpeg';
              request.bodyBytes = bytes;
              
              final response = await request.send();
              final responseBody = await response.stream.bytesToString();
              
              if (response.statusCode == 200) {
                final json = jsonDecode(responseBody);
                final storageId = json['storageId'];
                
                // 3. Get image URL
                final imageUrl = await convex.query('api:getImageUrl', <String, dynamic>{'storageId': storageId});
                
                if (imageUrl != null && imageUrl is String) {
                  setState(() {
                    _imageUrl = imageUrl;
                  });
                }
              }
            }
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
                  color: const Color(0xFF09090B).withOpacity(0.8),
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFF1F2937), width: 1.0),
                ),
                child: _isUploading 
                    ? const Center(child: CircularProgressIndicator(color: _kBrasa))
                    : _imageUrl != null && _imageUrl!.isNotEmpty
                        ? Image.network(_imageUrl!, fit: BoxFit.cover)
                        : const Icon(Icons.add_a_photo_outlined, size: 40, color: Colors.white38),
              ),
            ),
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
                fillColor: const Color(0xFF09090B).withOpacity(0.8),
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
                  borderSide: const BorderSide(color: _kBrasa, width: 1.5),
                ),
              ),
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
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 12.0, sigmaY: 12.0),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFF09090B).withOpacity(0.8),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFF1F2937)),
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
              items: <String>['Carnes', 'Adicionais', 'Saladas', 'Sobremesas', 'Outros']
                  .map<DropdownMenuItem<String>>((String value) {
                return DropdownMenuItem<String>(
                  value: value,
                  child: Text(value),
                );
              }).toList(),
            ),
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
        if (_formKey.currentState!.validate() && _produtoOriginal != null) {
          final preco = double.tryParse(_precoController.text.replaceAll(',', '.')) ?? 0.0;
          
          final produtoEditado = Produto(
            id: _produtoOriginal!.id,
            nome: _nomeController.text,
            descricao: _descricaoController.text,
            preco: preco,
            categoria: _selectedCategory,
            imageUrl: _imageUrl,
          );

          ref.read(grillMenuProvider.notifier).editarProduto(produtoEditado);

          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Item editado com sucesso!'), backgroundColor: Colors.green),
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
        'Salvar Alterações',
        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
      ),
    );
  }
}
