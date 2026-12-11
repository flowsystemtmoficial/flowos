import 'dart:convert';
import 'dart:io';
import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../../core/widgets/flow_app_bar_title.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/theme/flow_theme.dart';
import '../../../core/theme/flow_background.dart';
import '../../../core/network/convex_client.dart';
import '../../../core/auth/business_localization.dart';
import '../../../core/utils/email_validator.dart';
import '../data/member_service.dart';
import '../../dashboard/presentation/agenda_os_plans_provider.dart';

class NewBarberScreen extends ConsumerStatefulWidget {
  const NewBarberScreen({super.key});

  @override
  ConsumerState<NewBarberScreen> createState() => _NewBarberScreenState();
}

class _NewBarberScreenState extends ConsumerState<NewBarberScreen>
    with SingleTickerProviderStateMixin {
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _instagramController = TextEditingController();

  bool _isLoading = false;
  XFile? _selectedImage;
  final ImagePicker _picker = ImagePicker();
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  bool get _canConfirm =>
      _nameController.text.trim().isNotEmpty &&
      _emailController.text.trim().isNotEmpty &&
      !_isLoading;

  @override
  void initState() {
    super.initState();
    _nameController.addListener(() => setState(() {}));
    _emailController.addListener(() => setState(() {}));
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
    _pulseAnimation = Tween<double>(begin: 0.6, end: 1.0).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _instagramController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    try {
      final XFile? image =
          await _picker.pickImage(source: ImageSource.gallery, imageQuality: 70);
      if (image != null) setState(() => _selectedImage = image);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao selecionar imagem: $e')),
        );
      }
    }
  }

  Future<void> _createBarber() async {
    if (!_canConfirm) return;

    final emailError = validateEmail(_emailController.text);
    if (emailError != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(emailError), backgroundColor: Colors.orange),
      );
      return;
    }

    setState(() => _isLoading = true);
    try {
      final loc = ref.read(businessLocalizationProvider);
      final convex = ref.read(convexClientProvider);
      String? photoUrl;
      if (_selectedImage != null) {
        final bytes = await _selectedImage!.readAsBytes();
        photoUrl = 'data:image/jpeg;base64,${base64Encode(bytes)}';
      }
      await convex.mutation('api:createMember', {
        'name': _nameController.text.trim(),
        'email': _emailController.text.trim(),
        'phone': _phoneController.text.trim().isEmpty
            ? null
            : _phoneController.text.trim(),
        'instagram': _instagramController.text.trim().isEmpty
            ? null
            : _instagramController.text.trim(),
        'photoUrl': photoUrl,
        'role': 'barbeiro',
        'hasAppAccess': true,
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${loc.barberText} cadastrado com sucesso!'),
            backgroundColor: const Color(0xFF00C896),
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
    final loc = ref.watch(businessLocalizationProvider);
    final activePlan = ref.watch(agendaOsPlanProvider);
    final membersAsync = ref.watch(membersProvider);

    return membersAsync.when(
      loading: () => FlowBackground(
        child: const Scaffold(
          backgroundColor: Colors.transparent,
          body: Center(
            child: CircularProgressIndicator(color: Colors.white),
          ),
        ),
      ),
      error: (error, _) => FlowBackground(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: Center(
            child: Text(
              "Erro ao validar limite do plano:\n$error",
              style: const TextStyle(color: Colors.red),
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
      data: (members) {
        final barbersCount = members
            .where((m) => m.role.toLowerCase() == 'barbeiro')
            .length;

        if (activePlan == AgendaOsPlan.appointmentsOnly && barbersCount >= 2) {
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
              ),
              body: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24.0),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: const Color(0xFF7B2FFF).withValues(alpha: 0.1),
                          border: Border.all(
                            color: const Color(0xFF7B2FFF).withValues(alpha: 0.3),
                            width: 2,
                          ),
                        ),
                        child: const Icon(
                          Icons.lock,
                          size: 64,
                          color: Color(0xFF7B2FFF),
                        ),
                      ),
                      const SizedBox(height: 24),
                      const Text(
                        'Limite de Barbeiros Atingido',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'O plano Básico permite cadastrar no máximo 2 barbeiros.\nFaça upgrade para o plano Completo para cadastrar membros ilimitados.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 14,
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 32),
                      GestureDetector(
                        onTap: () => context.push('/plans'),
                        child: Container(
                          height: 50,
                          width: 200,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFF00F0FF), Color(0xFF7B2FFF)],
                            ),
                            borderRadius: BorderRadius.circular(25),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF00F0FF).withValues(alpha: 0.3),
                                blurRadius: 10,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: const Center(
                            child: Text(
                              "Ver Planos",
                              style: TextStyle(
                                color: Colors.black,
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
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
          );
        }

        return _buildForm(context, loc);
      },
    );
  }

  Widget _buildForm(BuildContext context, BusinessLocalization loc) {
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
          title: FlowAppBarTitle(
            title: loc.newBarberText,
            icon: Icons.people_outline,
            gradientColors: const [Colors.purpleAccent, Colors.deepPurple],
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
                      // ── Avatar ─────────────────────────────────────────
                      Center(
                        child: GestureDetector(
                          onTap: _pickImage,
                          child: AnimatedBuilder(
                            animation: _pulseAnimation,
                            builder: (context, child) {
                              return Container(
                                width: 110,
                                height: 110,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: const LinearGradient(
                                    colors: [
                                      Color(0xFF00F0FF),
                                      Color(0xFF7B2FFF)
                                    ],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: const Color(0xFF00F0FF)
                                          .withValues(
                                              alpha: _pulseAnimation.value *
                                                  0.45),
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
                                      child: _selectedImage != null
                                          ? (kIsWeb
                                              ? Image.network(
                                                  _selectedImage!.path,
                                                  fit: BoxFit.cover)
                                              : Image.file(
                                                  File(_selectedImage!.path),
                                                  fit: BoxFit.cover))
                                          : Column(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              children: [
                                                Icon(
                                                  Icons.add_a_photo_outlined,
                                                  color: const Color(
                                                          0xFF00F0FF)
                                                      .withValues(alpha: 0.8),
                                                  size: 28,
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
                                            ),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                      const SizedBox(height: 32),

                      // ── Seção: Dados Profissionais ─────────────────────
                      _buildSectionHeader(
                          'Dados Profissionais', Icons.badge_outlined),
                      const SizedBox(height: 14),
                      _buildGlassField(
                        controller: _nameController,
                        hint: 'Nome completo',
                        icon: Icons.person_outline,
                        autofocus: true,
                      ),
                      const SizedBox(height: 12),
                      _buildGlassField(
                        controller: _phoneController,
                        hint: 'Telefone (opcional)',
                        icon: Icons.phone_outlined,
                        keyboardType: TextInputType.phone,
                      ),
                      const SizedBox(height: 12),
                      _buildGlassField(
                        controller: _instagramController,
                        hint: '@instagram (opcional)',
                        icon: Icons.camera_alt_outlined,
                      ),
                      const SizedBox(height: 28),

                      // ── Seção: Acesso ao Sistema ───────────────────────
                      _buildSectionHeader(
                          'Acesso ao Sistema', Icons.lock_outline_rounded),
                      const SizedBox(height: 14),

                      // Info card glassmorphism
                      ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                          child: Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: const Color(0xFF00F0FF)
                                  .withValues(alpha: 0.05),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: const Color(0xFF00F0FF)
                                    .withValues(alpha: 0.2),
                                width: 1,
                              ),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(Icons.info_outline,
                                    color: Color(0xFF00F0FF), size: 20),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Primeiro Acesso',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w600,
                                          fontSize: 14,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'O ${loc.barberText.toLowerCase()} usará o e-mail abaixo para entrar no sistema. Na primeira vez que acessar, será guiado para criar sua senha.',
                                        style: TextStyle(
                                          color: Colors.white
                                              .withValues(alpha: 0.5),
                                          fontSize: 12,
                                          height: 1.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      _buildGlassField(
                        controller: _emailController,
                        hint: 'E-mail de acesso (obrigatório)',
                        icon: Icons.email_outlined,
                        keyboardType: TextInputType.emailAddress,
                        accentColor: const Color(0xFF00F0FF),
                      ),
                      const SizedBox(height: 16),
                    ],
                  ),
                ),
              ),

              // ── Botão de salvar ────────────────────────────────────────
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                child: AnimatedOpacity(
                  opacity: _canConfirm ? 1.0 : 0.45,
                  duration: const Duration(milliseconds: 200),
                  child: GestureDetector(
                    onTap: _canConfirm ? _createBarber : null,
                    child: Container(
                      height: 56,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        gradient: _canConfirm
                            ? const LinearGradient(
                                colors: [Color(0xFF00F0FF), Color(0xFF7B2FFF)],
                              )
                            : null,
                        color: _canConfirm ? null : Colors.white12,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: _canConfirm
                            ? [
                                BoxShadow(
                                  color: const Color(0xFF00F0FF)
                                      .withValues(alpha: 0.35),
                                  blurRadius: 20,
                                  offset: const Offset(0, 6),
                                )
                              ]
                            : null,
                      ),
                      child: Center(
                        child: _isLoading
                            ? const SizedBox(
                                width: 24,
                                height: 24,
                                child: CircularProgressIndicator(
                                  color: Colors.black,
                                  strokeWidth: 2.5,
                                ),
                              )
                            : Text(
                                loc.registerBarberText,
                                style: const TextStyle(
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

  Widget _buildSectionHeader(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, color: const Color(0xFF00F0FF), size: 16),
        const SizedBox(width: 8),
        Text(
          title.toUpperCase(),
          style: const TextStyle(
            color: Color(0xFF00F0FF),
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
                  const Color(0xFF00F0FF).withValues(alpha: 0.3),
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
    Color? accentColor,
  }) {
    final accent = accentColor ?? Colors.white;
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
            prefixIcon: Icon(icon, color: accent.withValues(alpha: 0.5), size: 20),
            hintText: hint,
            hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.25), fontSize: 14),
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
              borderSide: BorderSide(color: accent.withValues(alpha: 0.6), width: 1.5),
            ),
          ),
        ),
      ),
    );
  }
}
