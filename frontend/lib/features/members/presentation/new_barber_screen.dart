import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../../core/widgets/flow_app_bar_title.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/theme/flow_theme.dart';
import '../../../core/theme/flow_background.dart';
import '../../../core/network/convex_client.dart';

class NewBarberScreen extends ConsumerStatefulWidget {
  const NewBarberScreen({super.key});

  @override
  ConsumerState<NewBarberScreen> createState() => _NewBarberScreenState();
}

class _NewBarberScreenState extends ConsumerState<NewBarberScreen> {
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _instagramController = TextEditingController();
  final _photoController = TextEditingController();
  
  bool _isLoading = false;
  XFile? _selectedImage;
  final ImagePicker _picker = ImagePicker();

  bool get _canConfirm => _nameController.text.trim().isNotEmpty && 
                          _emailController.text.trim().isNotEmpty && 
                          !_isLoading;

  @override
  void initState() {
    super.initState();
    _nameController.addListener(() => setState(() {}));
    _emailController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _instagramController.dispose();
    _photoController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    try {
      final XFile? image = await _picker.pickImage(source: ImageSource.gallery, imageQuality: 70);
      if (image != null) {
        setState(() {
          _selectedImage = image;
        });
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro ao selecionar imagem: $e')),
      );
    }
  }

  Future<void> _createBarber() async {
    if (!_canConfirm) return;
    
    setState(() => _isLoading = true);

    try {
      final convex = ref.read(convexClientProvider);
      
      String? photoUrl = _photoController.text.trim().isEmpty ? null : _photoController.text.trim();
      if (photoUrl == null && _selectedImage != null) {
        final bytes = await _selectedImage!.readAsBytes();
        photoUrl = 'data:image/jpeg;base64,${base64Encode(bytes)}';
      }
      
      await convex.mutation('api:createMember', {
        'name': _nameController.text.trim(),
        'email': _emailController.text.trim(),
        'phone': _phoneController.text.trim().isEmpty ? null : _phoneController.text.trim(),
        'instagram': _instagramController.text.trim().isEmpty ? null : _instagramController.text.trim(),
        'photoUrl': photoUrl,
        'role': 'barbeiro',
        'hasAppAccess': true, // Flag importante para auth futura
      });
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Barbeiro cadastrado com sucesso!'),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
          ),
        );
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao salvar: $e'),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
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
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: FlowTheme.textPrimary),
          onPressed: () => context.pop(),
        ),
        title: const FlowAppBarTitle(title: 'Novo Barbeiro', icon: Icons.people_outline, gradientColors: [Colors.purpleAccent, Colors.deepPurple]),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: GestureDetector(
                        onTap: _pickImage,
                        child: Container(
                          width: 100,
                          height: 100,
                          decoration: BoxDecoration(
                            color: FlowTheme.surface,
                            shape: BoxShape.circle,
                            border: Border.all(color: FlowTheme.accentCyan, width: 2),
                          ),
                          child: _selectedImage != null
                              ? ClipOval(
                                  child: kIsWeb
                                      ? Image.network(_selectedImage!.path, fit: BoxFit.cover)
                                      : Image.file(File(_selectedImage!.path), fit: BoxFit.cover),
                                )
                              : const Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.add_a_photo, color: FlowTheme.accentCyan, size: 32),
                                    SizedBox(height: 4),
                                    Text('Foto', style: TextStyle(color: FlowTheme.textSecondary, fontSize: 12)),
                                  ],
                                ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 32),

                    _buildSectionTitle('Dados Profissionais'),
                    const SizedBox(height: 12),
                    _buildTextField(
                      controller: _nameController,
                      hint: 'Nome do Barbeiro...',
                      icon: Icons.person_outline,
                      autofocus: true,
                    ),
                    const SizedBox(height: 16),
                    _buildTextField(
                      controller: _instagramController,
                      hint: '@instagram...',
                      icon: Icons.camera_alt_outlined,
                    ),
                    const SizedBox(height: 16),
                    _buildTextField(
                      controller: _phoneController,
                      hint: 'Telefone (opcional)...',
                      icon: Icons.phone_outlined,
                      keyboardType: TextInputType.phone,
                    ),
                    const SizedBox(height: 16),
                    _buildTextField(
                      controller: _photoController,
                      hint: 'URL da Foto (opcional)...',
                      icon: Icons.image_outlined,
                      keyboardType: TextInputType.url,
                    ),
                    const SizedBox(height: 36),

                    _buildSectionTitle('Acesso ao Sistema'),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: FlowTheme.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: FlowTheme.accentCyan.withValues(alpha: 0.3)),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.info_outline, color: FlowTheme.accentCyan),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Primeiro Acesso',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'O barbeiro usará o e-mail abaixo para acessar o sistema. Na primeira vez que entrar, ele será guiado para criar sua senha de acesso.',
                                  style: TextStyle(
                                    color: FlowTheme.textSecondary.withValues(alpha: 0.8),
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    _buildTextField(
                      controller: _emailController,
                      hint: 'E-mail (obrigatório para acesso)...',
                      icon: Icons.email_outlined,
                      keyboardType: TextInputType.emailAddress,
                    ),
                  ],
                ),
              ),
            ),
            
            Padding(
              padding: const EdgeInsets.all(24.0),
              child: SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton(
                  onPressed: _canConfirm ? _createBarber : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: FlowTheme.accentCyan,
                    disabledBackgroundColor: FlowTheme.surface,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    elevation: _canConfirm ? 4 : 0,
                  ),
                  child: _isLoading
                      ? const SizedBox(
                          height: 24,
                          width: 24,
                          child: CircularProgressIndicator(color: Colors.black, strokeWidth: 2),
                        )
                      : Text(
                          'Cadastrar Barbeiro',
                          style: TextStyle(
                            color: _canConfirm ? Colors.black : Colors.white38,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    ));
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title.toUpperCase(),
      style: const TextStyle(
        color: FlowTheme.textSecondary,
        fontSize: 13,
        fontWeight: FontWeight.bold,
        letterSpacing: 1.2,
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    bool autofocus = false,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return TextField(
      controller: controller,
      autofocus: autofocus,
      keyboardType: keyboardType,
      style: const TextStyle(color: FlowTheme.textPrimary, fontSize: 16),
      cursorColor: FlowTheme.accentCyan,
      textCapitalization: keyboardType == TextInputType.text 
          ? TextCapitalization.words 
          : TextCapitalization.none,
      decoration: InputDecoration(
        prefixIcon: Icon(icon, color: FlowTheme.textSecondary),
        hintText: hint,
        hintStyle: TextStyle(color: FlowTheme.textSecondary.withValues(alpha: 0.4)),
        filled: true,
        fillColor: FlowTheme.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: FlowTheme.accentCyan, width: 2),
        ),
      ),
    );
  }
}
