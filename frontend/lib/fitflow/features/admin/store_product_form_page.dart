import 'dart:convert';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import '../../core/widgets/animated_background.dart';
import '../../core/auth/auth_provider.dart';
import 'package:go_router/go_router.dart';

class StoreProductFormPage extends ConsumerStatefulWidget {
  final Map<String, dynamic>? product; // Null if creating new

  const StoreProductFormPage({super.key, this.product});

  @override
  ConsumerState<StoreProductFormPage> createState() => _StoreProductFormPageState();
}

class _StoreProductFormPageState extends ConsumerState<StoreProductFormPage>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _nameController;
  late final TextEditingController _descController;
  late final TextEditingController _priceController;
  late final TextEditingController _stockController;

  String? _imageUrl;
  String? _imageStorageId;
  bool _isUploadingImage = false;

  bool _isActive = true;
  bool _isLoading = false;
  String? _error;

  late AnimationController _contentAnimationController;

  @override
  void initState() {
    super.initState();
    final p = widget.product;
    _nameController = TextEditingController(text: p?['name'] ?? '');
    _descController = TextEditingController(text: p?['description'] ?? '');

    // Convert cents to Reais display
    final priceCents = (p?['priceCents'] as num?) ?? 0;
    _priceController = TextEditingController(
      text: (priceCents / 100).toStringAsFixed(2),
    );
    final stockQtyNum = p?['stockQty'] as num?;
    _stockController = TextEditingController(
      text: stockQtyNum?.toInt().toString() ?? '10',
    );
    _imageUrl = p?['imageUrl'];
    _imageStorageId = p?['imageStorageId'];
    _isActive = p?['active'] ?? true;

    _contentAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..forward();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descController.dispose();
    _priceController.dispose();
    _stockController.dispose();
    _contentAnimationController.dispose();
    super.dispose();
  }

  Future<void> _saveProduct() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Token não encontrado.');

      // Convert reais to cents
      final priceReais = double.tryParse(_priceController.text) ?? 0.0;
      final priceCents = (priceReais * 100).round();

      final stock = int.tryParse(_stockController.text) ?? 0;

      final Map<String, dynamic> args = {
        'token': token,
        'name': _nameController.text.trim(),
        'description': _descController.text.trim(),
        'priceCents': priceCents,
        'stockQty': stock,
        'imageUrl': _imageUrl,
        'imageStorageId': _imageStorageId,
        'active': _isActive,
      };

      if (widget.product != null) {
        args['id'] = widget.product!['_id'];
      }

      await client.mutation('store:upsertProduct', args);

      if (mounted) {
        context.pop(true);
      }
    } catch (e) {
      setState(() {
        _error = e.toString().replaceAll('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  Widget _buildAnimatedWidget({required int delay, required Widget child}) {
    final animation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _contentAnimationController,
        curve: Interval(
          (delay / 1000).clamp(0.0, 1.0),
          ((delay + 400) / 1000).clamp(0.0, 1.0),
          curve: Curves.easeOutCubic,
        ),
      ),
    );

    return AnimatedBuilder(
      animation: animation,
      builder: (context, widget) {
        return Opacity(
          opacity: animation.value,
          child: Transform.translate(
            offset: Offset(0, 20 * (1 - animation.value)),
            child: widget,
          ),
        );
      },
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.product != null;

    return Scaffold(
      backgroundColor: const Color(0xFF000000),
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => context.pop(),
        ),
        flexibleSpace: ClipRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.transparent,
                border: Border(
                  bottom: BorderSide(
                    color: Colors.white.withValues(alpha: 0.08),
                    width: 1.0,
                  ),
                ),
              ),
            ),
          ),
        ),
        title: Text(
          isEdit ? 'Editar Produto' : 'Novo Produto',
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.2,
          ),
        ),
      ),
      body: AnimatedBackground(
        child: _isLoading
            ? const Center(
                child: CircularProgressIndicator(
                  valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFFF6D00)),
                ),
              )
            : SafeArea(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24.0,
                    vertical: 16.0,
                  ),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (_error != null)
                          _buildAnimatedWidget(
                            delay: 0,
                            child: Container(
                              padding: const EdgeInsets.all(16),
                              margin: const EdgeInsets.only(bottom: 24),
                              decoration: BoxDecoration(
                                color: Colors.redAccent.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: Colors.redAccent.withValues(
                                    alpha: 0.3,
                                  ),
                                ),
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.error_outline,
                                    color: Colors.redAccent,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      _error!,
                                      style: const TextStyle(
                                        color: Colors.redAccent,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),

                        // Form Glass Container
                        _buildAnimatedWidget(
                          delay: 50,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(24),
                            child: BackdropFilter(
                              filter: ImageFilter.blur(
                                sigmaX: 16.0,
                                sigmaY: 16.0,
                              ),
                              child: Container(
                                padding: const EdgeInsets.all(24.0),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.03),
                                  borderRadius: BorderRadius.circular(24),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.08),
                                    width: 1.0,
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    // Name
                                    TextFormField(
                                      controller: _nameController,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 15,
                                      ),
                                      decoration: _inputDecoration(
                                        'Nome do Produto',
                                        Icons.shopping_bag_outlined,
                                      ),
                                      validator: (v) =>
                                          v == null || v.trim().isEmpty
                                          ? 'Informe o nome'
                                          : null,
                                    ),
                                    const SizedBox(height: 20),

                                    // Description
                                    TextFormField(
                                      controller: _descController,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 15,
                                      ),
                                      maxLines: 3,
                                      decoration: _inputDecoration(
                                        'Descrição (Opcional)',
                                        Icons.description_outlined,
                                      ),
                                    ),
                                    const SizedBox(height: 20),

                                    // Photo Picker Card
                                    _buildImagePicker(),
                                    const SizedBox(height: 20),

                                    Row(
                                      children: [
                                        // Price
                                        Expanded(
                                          child: TextFormField(
                                            controller: _priceController,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 15,
                                            ),
                                            keyboardType:
                                                const TextInputType.numberWithOptions(
                                                  decimal: true,
                                                ),
                                            decoration: _inputDecoration(
                                              'Preço (R\$)',
                                              Icons.payments_outlined,
                                            ),
                                            validator: (v) {
                                              if (v == null || v.isEmpty) {
                                                return 'Informe o preço';
                                              }
                                              if (double.tryParse(v) == null) {
                                                return 'Valor inválido';
                                              }
                                              return null;
                                            },
                                          ),
                                        ),
                                        const SizedBox(width: 16),
                                        // Stock
                                        Expanded(
                                          child: TextFormField(
                                            controller: _stockController,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 15,
                                            ),
                                            keyboardType: TextInputType.number,
                                            decoration: _inputDecoration(
                                              'Qtd. Estoque',
                                              Icons.inventory_2_outlined,
                                            ),
                                            validator: (v) {
                                              if (v == null || v.isEmpty) {
                                                return 'Informe o estoque';
                                              }
                                              if (int.tryParse(v) == null ||
                                                  int.parse(v) < 0) {
                                                return 'Inteiro >= 0';
                                              }
                                              return null;
                                            },
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 12),

                                    // Active Switch
                                    Theme(
                                      data: ThemeData(
                                        unselectedWidgetColor: Colors.white30,
                                      ),
                                      child: SwitchListTile(
                                        contentPadding: EdgeInsets.zero,
                                        title: const Text(
                                          'Produto Ativo',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 15,
                                          ),
                                        ),
                                        subtitle: const Text(
                                          'Visível para os alunos na loja',
                                          style: TextStyle(
                                            color: Colors.white54,
                                            fontSize: 12,
                                          ),
                                        ),
                                        value: _isActive,
                                        activeThumbColor: const Color(
                                          0xFFFF6D00,
                                        ),
                                        activeTrackColor: const Color(
                                          0xFFFF6D00,
                                        ).withValues(alpha: 0.3),
                                        onChanged: (val) =>
                                            setState(() => _isActive = val),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(height: 40),

                        // Submit Button
                        _buildAnimatedWidget(
                          delay: 200,
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(16),
                              gradient: const LinearGradient(
                                colors: [Color(0xFFFF6D00), Color(0xFFFF3D00)],
                                begin: Alignment.centerLeft,
                                end: Alignment.centerRight,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(
                                    0xFFFF6D00,
                                  ).withValues(alpha: 0.3),
                                  blurRadius: 16,
                                  offset: const Offset(0, 6),
                                ),
                              ],
                            ),
                            child: ElevatedButton(
                              onPressed: _saveProduct,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.transparent,
                                shadowColor: Colors.transparent,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 18,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                              ),
                              child: Text(
                                isEdit
                                    ? 'Salvar Alterações'
                                    : 'Adicionar Produto',
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
      ),
    );
  }

  InputDecoration _inputDecoration(String label, IconData icon) {
    return InputDecoration(
      prefixIcon: Icon(icon, color: Colors.white54, size: 20),
      labelText: label,
      labelStyle: const TextStyle(color: Colors.white54, fontSize: 14),
      filled: true,
      fillColor: Colors.white.withValues(alpha: 0.02),
      contentPadding: const EdgeInsets.symmetric(vertical: 18, horizontal: 16),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: Color(0xFFFF6D00), width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: Colors.redAccent.withValues(alpha: 0.5)),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: Colors.redAccent, width: 1.5),
      ),
    );
  }

  Widget _buildImagePicker() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'FOTO DO PRODUTO',
          style: TextStyle(
            color: Colors.white38,
            fontSize: 10,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.5,
          ),
        ),
        const SizedBox(height: 10),
        GestureDetector(
          onTap: _isUploadingImage ? null : _pickProductImage,
          child: Container(
            width: double.infinity,
            height: 160,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.04),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.08),
                width: 1,
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (_imageUrl != null && _imageUrl!.isNotEmpty) ...[
                    Image.network(
                      _imageUrl!,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) =>
                          const Center(
                            child: Icon(
                              Icons.broken_image_outlined,
                              color: Colors.white38,
                              size: 40,
                            ),
                          ),
                    ),
                    Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.black.withValues(alpha: 0.1),
                            Colors.black.withValues(alpha: 0.7),
                          ],
                        ),
                      ),
                    ),
                    const Positioned(
                      bottom: 12,
                      left: 16,
                      right: 16,
                      child: Row(
                        children: [
                          Icon(
                            Icons.photo_outlined,
                            color: Colors.white70,
                            size: 18,
                          ),
                          SizedBox(width: 8),
                          Text(
                            'Alterar foto do produto',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Positioned(
                      top: 10,
                      right: 10,
                      child: GestureDetector(
                        onTap: () {
                          setState(() {
                            _imageUrl = null;
                            _imageStorageId = null;
                          });
                        },
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.6),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.delete_outline,
                            color: Colors.redAccent,
                            size: 20,
                          ),
                        ),
                      ),
                    ),
                  ] else if (_isUploadingImage) ...[
                    const Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox(
                            width: 28,
                            height: 28,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                Color(0xFFFF6D00),
                              ),
                            ),
                          ),
                          SizedBox(height: 12),
                          Text(
                            'Enviando imagem...',
                            style: TextStyle(
                              color: Colors.white54,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ] else ...[
                    Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.add_a_photo_outlined,
                            color: const Color(
                              0xFFFF6D00,
                            ).withValues(alpha: 0.8),
                            size: 32,
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Adicionar Foto do Produto',
                            style: TextStyle(
                              color: Colors.white54,
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 2),
                          const Text(
                            'Recomendado: imagem quadrada ou 4:3',
                            style: TextStyle(
                              color: Colors.white24,
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _pickProductImage() async {
    final navigator = Navigator.of(context);
    final scaffoldMessenger = ScaffoldMessenger.of(context);
    final authProvider = ref.read(authNotifierProvider.notifier);
    final ImagePicker picker = ImagePicker();

    final ImageSource? source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: const Color(0xFF161616),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                margin: const EdgeInsets.only(top: 12, bottom: 8),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Material(color: Colors.transparent, child: const ListTile(
                title: Text(
                  'Adicionar Foto do Produto',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              )),
              Material(color: Colors.transparent, child: ListTile(
                leading: const Icon(
                  Icons.photo_library_outlined,
                  color: Color(0xFFFF6D00),
                ),
                title: const Text(
                  'Escolher da Galeria',
                  style: TextStyle(color: Colors.white),
                ),
                onTap: () => context.pop(ImageSource.gallery),
              )),
              Material(color: Colors.transparent, child: ListTile(
                leading: const Icon(
                  Icons.camera_alt_outlined,
                  color: Color(0xFFFF6D00),
                ),
                title: const Text(
                  'Tirar Foto',
                  style: TextStyle(color: Colors.white),
                ),
                onTap: () => context.pop(ImageSource.camera),
              )),
              const SizedBox(height: 12),
            ],
          ),
        );
      },
    );

    if (source == null) return;

    final XFile? image = await picker.pickImage(
      source: source,
      maxWidth: 800,
      maxHeight: 800,
      imageQuality: 85,
    );
    if (image == null) return;

    setState(() {
      _isUploadingImage = true;
    });

    try {
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Sessão expirada.');

      // 1. Generate upload URL
      final postUrl = await client.mutation('auth:generateUploadUrl', {
        'token': token,
      });

      // 2. Upload photo bytes
      final bytes = await image.readAsBytes();
      final uploadResponse = await http.post(
        Uri.parse(postUrl),
        headers: {'Content-Type': 'image/jpeg'},
        body: bytes,
      );

      if (uploadResponse.statusCode != 200) {
        throw Exception('Erro ao enviar imagem ao servidor.');
      }

      final responseData = jsonDecode(uploadResponse.body);
      final storageId = responseData['storageId'];

      // 3. Resolve the public URL of the uploaded image
      final resolvedUrl = await client.query('files:getUrl', {
        'storageId': storageId,
      }, true);

      if (mounted) {
        setState(() {
          _imageStorageId = storageId;
          _imageUrl = resolvedUrl as String?;
          _isUploadingImage = false;
        });
        scaffoldMessenger.showSnackBar(
          const SnackBar(
            content: Text('Foto do produto carregada com sucesso!'),
            backgroundColor: Color(0xFF1A1A1A),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        scaffoldMessenger.showSnackBar(
          SnackBar(
            content: Text('Erro ao enviar foto: $e'),
            backgroundColor: Colors.red.shade900,
          ),
        );
        setState(() {
          _isUploadingImage = false;
        });
      }
    }
  }
}
