import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import "../../../core/widgets/flow_app_bar_title.dart";
import '../../../core/theme/flow_background.dart';

import '../../../core/theme/flow_theme.dart';
import '../../../core/network/convex_client.dart';
import '../data/member_service.dart';

class EditMemberScreen extends ConsumerStatefulWidget {
  final Member member;
  const EditMemberScreen({super.key, required this.member});

  @override
  ConsumerState<EditMemberScreen> createState() => _EditMemberScreenState();
}

class _EditMemberScreenState extends ConsumerState<EditMemberScreen> {
  late final TextEditingController _nameController;
  late final TextEditingController _emailController;
  late final TextEditingController _phoneController;
  late final TextEditingController _photoController;
  
  late String _selectedRole;
  bool _isLoading = false;
  XFile? _selectedImage;
  String? _currentPhotoUrl;
  final ImagePicker _picker = ImagePicker();

  bool get _canConfirm => _nameController.text.trim().isNotEmpty && !_isLoading;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.member.name);
    _emailController = TextEditingController(text: widget.member.email ?? '');
    _phoneController = TextEditingController(text: widget.member.phone ?? '');
    _photoController = TextEditingController(text: widget.member.photoUrl ?? '');
    _currentPhotoUrl = widget.member.photoUrl;
    _selectedRole = widget.member.role;

    _nameController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _photoController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    try {
      final XFile? image = await _picker.pickImage(source: ImageSource.gallery, imageQuality: 50, maxWidth: 512, maxHeight: 512);
      if (image != null) {
        setState(() {
          _selectedImage = image;
          _currentPhotoUrl = null; // Clear old network image if picking new file
        });
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro ao selecionar imagem: $e')),
      );
    }
  }

  Future<void> _updateMember() async {
    if (!_canConfirm) return;
    
    setState(() => _isLoading = true);

    try {
      final convex = ref.read(convexClientProvider);
      
      String? photoUrl = _photoController.text.trim().isEmpty ? null : _photoController.text.trim();
      
      if (photoUrl == null && _selectedImage != null) {
        final bytes = await _selectedImage!.readAsBytes();
        photoUrl = 'data:image/jpeg;base64,${base64Encode(bytes)}';
      } else if (photoUrl == null && _currentPhotoUrl != null && _currentPhotoUrl!.isNotEmpty) {
        photoUrl = _currentPhotoUrl;
      }

      await convex.mutation('api:updateMember', {
        'id': widget.member.id,
        'name': _nameController.text.trim(),
        'email': _emailController.text.trim().isEmpty ? null : _emailController.text.trim(),
        'phone': _phoneController.text.trim().isEmpty ? null : _phoneController.text.trim(),
        'role': _selectedRole,
        'photoUrl': photoUrl,
      });
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Registro atualizado com sucesso!'),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
          ),
        );
        context.pop(true); // Return true to indicate update success
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao atualizar: $e'),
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
          title: const FlowAppBarTitle(
            title: 'Editar Registro',
            icon: Icons.edit_note,
            gradientColors: [Colors.blueAccent, Colors.cyan],
          ),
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
                                : (_currentPhotoUrl != null && _currentPhotoUrl!.isNotEmpty)
                                  ? ClipOval(
                                      child: _currentPhotoUrl!.startsWith('data:image')
                                          ? Image.memory(
                                              base64Decode(_currentPhotoUrl!.split(',').last),
                                              fit: BoxFit.cover,
                                            )
                                          : Image.network(
                                              _currentPhotoUrl!,
                                              fit: BoxFit.cover,
                                              errorBuilder: (context, error, stackTrace) => const Icon(
                                                Icons.person,
                                                color: Colors.white,
                                                size: 40,
                                              ),
                                            ),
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
                      _buildSectionTitle('Dados Pessoais'),
                      const SizedBox(height: 12),
                      _buildTextField(
                        controller: _nameController,
                        hint: 'Nome completo...',
                        icon: Icons.person_outline,
                        autofocus: true,
                      ),
                      const SizedBox(height: 16),
                      _buildTextField(
                        controller: _emailController,
                        hint: 'E-mail (opcional)...',
                        icon: Icons.email_outlined,
                        keyboardType: TextInputType.emailAddress,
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

                      _buildSectionTitle('Tipo de Perfil'),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _buildRoleCard(
                              title: 'Cliente',
                              role: 'cliente',
                              icon: Icons.person,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _buildRoleCard(
                              title: 'Barbeiro',
                              role: 'barbeiro',
                              icon: Icons.content_cut,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _buildRoleCard(
                              title: 'Admin',
                              role: 'admin',
                              icon: Icons.admin_panel_settings,
                            ),
                          ),
                        ],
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
                    onPressed: _canConfirm ? _updateMember : null,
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
                            'Salvar Alterações',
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
      ),
    );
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

  Widget _buildRoleCard({required String title, required String role, required IconData icon}) {
    final isSelected = _selectedRole == role;
    return GestureDetector(
      onTap: () => setState(() => _selectedRole = role),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 20),
        decoration: BoxDecoration(
          color: isSelected ? FlowTheme.accentCyan.withValues(alpha: 0.15) : FlowTheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? FlowTheme.accentCyan : Colors.transparent,
            width: 2,
          ),
        ),
        child: Column(
          children: [
            Icon(
              icon,
              size: 32,
              color: isSelected ? FlowTheme.accentCyan : FlowTheme.textSecondary,
            ),
            const SizedBox(height: 8),
            Text(
              title,
              style: TextStyle(
                color: isSelected ? FlowTheme.accentCyan : FlowTheme.textSecondary,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
