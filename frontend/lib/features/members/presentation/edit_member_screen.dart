import 'dart:convert';
import 'dart:io';
import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/widgets/flow_app_bar_title.dart';
import '../../../core/theme/flow_background.dart';
import '../../../core/theme/flow_theme.dart';
import '../../../core/network/convex_client.dart';
import '../../../core/utils/email_validator.dart';
import '../data/member_service.dart';

class EditMemberScreen extends ConsumerStatefulWidget {
  final Member member;
  const EditMemberScreen({super.key, required this.member});

  @override
  ConsumerState<EditMemberScreen> createState() => _EditMemberScreenState();
}

class _EditMemberScreenState extends ConsumerState<EditMemberScreen>
    with SingleTickerProviderStateMixin {
  late final TextEditingController _nameController;
  late final TextEditingController _emailController;
  late final TextEditingController _phoneController;

  bool _isLoading = false;
  XFile? _selectedImage;
  String? _currentPhotoUrl;
  final ImagePicker _picker = ImagePicker();

  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  bool get _canConfirm => _nameController.text.trim().isNotEmpty && !_isLoading;

  Color get _roleColor {
    switch (widget.member.role.toLowerCase()) {
      case 'admin': return const Color(0xFFFF6B6B);
      case 'manager': return const Color(0xFFFFB347);
      case 'barbeiro': return const Color(0xFF00F0FF);
      default: return const Color(0xFF7B2FFF);
    }
  }

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.member.name);
    _emailController = TextEditingController(text: widget.member.email ?? '');
    _phoneController = TextEditingController(text: widget.member.phone ?? '');
    _currentPhotoUrl = widget.member.photoUrl;

    _nameController.addListener(() => setState(() {}));

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
    _pulseAnimation = Tween<double>(begin: 0.5, end: 1.0).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    try {
      final XFile? image = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 50,
        maxWidth: 512,
        maxHeight: 512,
      );
      if (image != null) {
        setState(() {
          _selectedImage = image;
          _currentPhotoUrl = null;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao selecionar imagem: $e')),
        );
      }
    }
  }

  Future<void> _updateMember() async {
    if (!_canConfirm) return;

    final emailError = validateEmail(_emailController.text, required: false);
    if (emailError != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(emailError), backgroundColor: Colors.orange),
      );
      return;
    }

    setState(() => _isLoading = true);
    try {
      final convex = ref.read(convexClientProvider);
      String? photoUrl;
      if (_selectedImage != null) {
        final bytes = await _selectedImage!.readAsBytes();
        photoUrl = 'data:image/jpeg;base64,${base64Encode(bytes)}';
      } else if (_currentPhotoUrl != null && _currentPhotoUrl!.isNotEmpty) {
        photoUrl = _currentPhotoUrl;
      }
      await convex.mutation('api:updateMember', {
        'id': widget.member.id,
        'name': _nameController.text.trim(),
        'email': _emailController.text.trim().isEmpty
            ? null
            : _emailController.text.trim(),
        'phone': _phoneController.text.trim().isEmpty
            ? null
            : _phoneController.text.trim(),
        'role': widget.member.role,
        'photoUrl': photoUrl,
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Registro atualizado com sucesso!'),
            backgroundColor: Color(0xFF00C896),
            behavior: SnackBarBehavior.floating,
          ),
        );
        context.pop(true);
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
            icon: const Icon(Icons.arrow_back_ios_new_rounded,
                color: Colors.white70),
            onPressed: () => context.pop(),
          ),
          title: const FlowAppBarTitle(
            title: 'Editar Registro',
            icon: Icons.edit_note_rounded,
            gradientColors: [Colors.purpleAccent, Colors.deepPurple],
          ),
        ),
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 24, vertical: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // ── Avatar ──────────────────────────────────────
                      Center(
                        child: GestureDetector(
                          onTap: _pickImage,
                          child: AnimatedBuilder(
                            animation: _pulseAnimation,
                            builder: (context, _) => Container(
                              width: 110,
                              height: 110,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: LinearGradient(
                                  colors: [_roleColor, _roleColor.withValues(alpha: 0.4)],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: _roleColor.withValues(
                                        alpha: _pulseAnimation.value * 0.4),
                                    blurRadius: 28,
                                    spreadRadius: 4,
                                  ),
                                ],
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(3),
                                child: ClipOval(
                                  child: Container(
                                    color: const Color(0xFF0D0D14),
                                    child: _buildAvatarContent(),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      // Nome debaixo do avatar
                      Center(
                        child: Text(
                          widget.member.name,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 13,
                            letterSpacing: 0.3,
                          ),
                        ),
                      ),
                      const SizedBox(height: 28),

                      // ── Seção: Dados Pessoais ───────────────────────
                      _buildSectionHeader('Dados Pessoais', Icons.person_outline),
                      const SizedBox(height: 14),
                      _buildGlassField(
                        controller: _nameController,
                        hint: 'Nome completo',
                        icon: Icons.person_outline,
                        autofocus: true,
                      ),
                      const SizedBox(height: 12),
                      _buildGlassField(
                        controller: _emailController,
                        hint: 'E-mail (opcional)',
                        icon: Icons.email_outlined,
                        keyboardType: TextInputType.emailAddress,
                      ),
                      const SizedBox(height: 12),
                      _buildGlassField(
                        controller: _phoneController,
                        hint: 'Telefone (opcional)',
                        icon: Icons.phone_outlined,
                        keyboardType: TextInputType.phone,
                      ),
                      const SizedBox(height: 16),
                    ],
                  ),
                ),
              ),

              // ── Botão Salvar ─────────────────────────────────────────
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                child: AnimatedOpacity(
                  opacity: _canConfirm ? 1.0 : 0.45,
                  duration: const Duration(milliseconds: 200),
                  child: GestureDetector(
                    onTap: _canConfirm ? _updateMember : null,
                    child: Container(
                      height: 56,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        gradient: _canConfirm
                            ? LinearGradient(
                                colors: [_roleColor, _roleColor.withValues(alpha: 0.6)],
                              )
                            : null,
                        color: _canConfirm ? null : Colors.white12,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: _canConfirm
                            ? [
                                BoxShadow(
                                  color: _roleColor.withValues(alpha: 0.35),
                                  blurRadius: 20,
                                  offset: const Offset(0, 6),
                                ),
                              ]
                            : null,
                      ),
                      child: Center(
                        child: _isLoading
                            ? const SizedBox(
                                width: 24,
                                height: 24,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2.5,
                                ),
                              )
                            : const Text(
                                'Salvar Alterações',
                                style: TextStyle(
                                  color: Colors.black,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                  letterSpacing: 0.5,
                                ),
                              ),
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

  Widget _buildAvatarContent() {
    if (_selectedImage != null) {
      return kIsWeb
          ? Image.network(_selectedImage!.path, fit: BoxFit.cover)
          : Image.file(File(_selectedImage!.path), fit: BoxFit.cover);
    }
    if (_currentPhotoUrl != null && _currentPhotoUrl!.isNotEmpty) {
      if (_currentPhotoUrl!.startsWith('data:image')) {
        try {
          final bytes = base64Decode(_currentPhotoUrl!.split(',').last);
          return Image.memory(bytes, fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => _buildAvatarPlaceholder());
        } catch (_) {
          return _buildAvatarPlaceholder();
        }
      }
      return Image.network(
        _currentPhotoUrl!,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _buildAvatarPlaceholder(),
      );
    }
    return _buildAvatarPlaceholder();
  }

  Widget _buildAvatarPlaceholder() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          Icons.add_a_photo_outlined,
          color: _roleColor.withValues(alpha: 0.8),
          size: 26,
        ),
        const SizedBox(height: 4),
        const Text(
          'Foto',
          style: TextStyle(
            color: Colors.white38,
            fontSize: 11,
            letterSpacing: 0.5,
          ),
        ),
      ],
    );
  }

  Widget _buildSectionHeader(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, color: _roleColor, size: 16),
        const SizedBox(width: 8),
        Text(
          title.toUpperCase(),
          style: TextStyle(
            color: _roleColor,
            fontSize: 11,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.5,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Container(
            height: 1,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  _roleColor.withValues(alpha: 0.3),
                  Colors.transparent,
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildGlassField({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    bool autofocus = false,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: TextField(
          controller: controller,
          autofocus: autofocus,
          keyboardType: keyboardType,
          style: const TextStyle(color: Colors.white, fontSize: 15),
          cursorColor: FlowTheme.accentCyan,
          textCapitalization: keyboardType == TextInputType.text
              ? TextCapitalization.words
              : TextCapitalization.none,
          decoration: InputDecoration(
            prefixIcon: Icon(icon,
                color: Colors.white.withValues(alpha: 0.4), size: 20),
            hintText: hint,
            hintStyle: TextStyle(
                color: Colors.white.withValues(alpha: 0.25), fontSize: 14),
            filled: true,
            fillColor: Colors.white.withValues(alpha: 0.05),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(
                  color: Colors.white.withValues(alpha: 0.08), width: 1),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(
                  color: Colors.white.withValues(alpha: 0.08), width: 1),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide:
                  BorderSide(color: _roleColor.withValues(alpha: 0.6), width: 1.5),
            ),
          ),
        ),
      ),
    );
  }

}
