import 'dart:async';
import 'dart:convert';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/auth/admin_access.dart';
import '../../core/auth/fitflow_localization.dart';
import '../../core/widgets/animated_background.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/widgets/admin_avatar_button.dart' show profileUpdateProvider;
import '../../../core/auth/auth_provider.dart' show userContextProvider;
import '../../../core/auth/auth_service.dart' show currentUserProvider;
import '../../../core/config/app_config.dart' show appConfigProvider;
import '../../core/config/client_config.dart';
import '../../../core/widgets/touch_scale_effect.dart';
import 'widgets/admin_whatsapp_numbers_card.dart';

class AdminProfilePage extends ConsumerStatefulWidget {
  final String heroTag;
  const AdminProfilePage({super.key, this.heroTag = 'admin-avatar-profile'});

  @override
  ConsumerState<AdminProfilePage> createState() => _AdminProfilePageState();
}

class _AdminProfilePageState extends ConsumerState<AdminProfilePage>
    with TickerProviderStateMixin {
  bool _isLoading = true;
  bool _isUploadingPhoto = false;
  Map<String, dynamic>? _profileData;
  String? _error;
  // Usado para bustar o cache do Image.network após troca de foto
  int _photoKey = 0;

  late final AnimationController _contentAnimationController;
  late final AnimationController _avatarPulseController;

  @override
  void initState() {
    super.initState();

    _contentAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );

    _avatarPulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);

    _loadData();
  }

  @override
  void dispose() {
    _contentAnimationController.dispose();
    _avatarPulseController.dispose();
    super.dispose();
  }

  String _profileRoleLabel(Map<String, dynamic>? user) {
    if (isInstructorUser(user)) return 'INSTRUTOR';

    final roles = _profileData?['member']?['roles'];
    if (roles is List) {
      final normalized = roles.map((r) => r.toString().toLowerCase()).toList();
      if (normalized.any((r) =>
          r == 'instructor' || r == 'instrutor' || r == 'professor')) {
        return 'INSTRUTOR';
      }
      if (normalized.contains('admin')) return 'ADMINISTRADOR';
    }

    final role = user?['role']?.toString().toLowerCase();
    if (role == 'admin' || role == 'owner') return 'ADMINISTRADOR';
    return 'MEMBRO';
  }

  IconData _profileRoleIcon(Map<String, dynamic>? user) {
    if (_profileRoleLabel(user) == 'INSTRUTOR') {
      return Icons.sports_martial_arts_outlined;
    }
    return Icons.shield_outlined;
  }

  Future<void> _loadData() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Sessão expirada.');

      // Fetch admin profile
      final profile = await client.query('members:getMe', {'token': token});

      // DEBUG: Imprime o que o backend retornou para diagnóstico
      final memberDebug = profile?['member'] as Map<String, dynamic>? ?? {};
      debugPrint('[AdminProfile] members:getMe retornou avatarUrl: ${memberDebug['avatarUrl']}');
      debugPrint('[AdminProfile] _photoKey atual: $_photoKey');

      if (mounted) {
        setState(() {
          _profileData = profile;
          _isLoading = false;
        });
        unawaited(_contentAnimationController.forward(from: 0.0));
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString().replaceAll('Exception: ', '');
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _changeProfilePhoto() async {
    // final navigator = Navigator.of(context); // removed unused
    final scaffoldMessenger = ScaffoldMessenger.of(context);
    final authProvider = ref.read(authNotifierProvider.notifier);
    final ImagePicker picker = ImagePicker();

    final ImageSource? source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: const Color(0xFF09090B),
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
                  'Alterar Foto de Perfil',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              )),
              Material(color: Colors.transparent, child: ListTile(
                leading: Icon(
                  Icons.photo_library_outlined,
                  color: ClientConfig.primaryColor,
                ),
                title: const Text(
                  'Escolher da Galeria',
                  style: TextStyle(color: Colors.white),
                ),
                onTap: () => context.pop(ImageSource.gallery),
              )),
              Material(color: Colors.transparent, child: ListTile(
                leading: Icon(
                  Icons.camera_alt_outlined,
                  color: ClientConfig.primaryColor,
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
      _isUploadingPhoto = true;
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

      // 3. Update member profile with imageStorageId
      final mutationResult = await client.mutation('members:updateMyProfile', {
        'token': token,
        'imageStorageId': storageId,
      });
      debugPrint('[AdminProfile] updateMyProfile result: $mutationResult');

      // 4. Limpar o cache do Flutter para forçar re-fetch da imagem
      imageCache.clear();
      imageCache.clearLiveImages();

      // 5. Limpar o SharedPreferences para que o header busque a foto atualizada do backend
      final appConfig = ref.read(appConfigProvider);
      final currentUser = ref.read(currentUserProvider);
      final userEmail = currentUser?.email ?? '';
      if (userEmail.isNotEmpty) {
        final prefs = await SharedPreferences.getInstance();
        final prefix = '${appConfig.flavor.name}_${userEmail}_';
        await prefs.remove('${prefix}profile_image_path');
        debugPrint('[AdminProfile] SharedPreferences cache de foto removido para $userEmail');
      }

      // 6. Invalidar providers para atualizar o header
      ref.invalidate(userContextProvider);
      ref.read(profileUpdateProvider.notifier).update((state) => state + 1);

      if (mounted) {
        // Bump _photoKey para forçar recriação do widget Image.network
        setState(() {
          _photoKey = DateTime.now().millisecondsSinceEpoch;
        });
        scaffoldMessenger.showSnackBar(
          SnackBar(
            content: const Text('Foto de perfil atualizada!'),
            backgroundColor: Colors.greenAccent.shade700,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        );
      }

      await _loadData();
    } catch (e) {
      if (mounted) {
        scaffoldMessenger.showSnackBar(
          SnackBar(
            content: Text(
              'Erro ao atualizar foto: ${e.toString().replaceAll('Exception: ', '')}',
            ),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isUploadingPhoto = false;
        });
      }
    }
  }


  void _showEditProfileDialog() {
    final loc = ref.watch(fitflowLocalizationProvider);
    final authProvider = ref.read(authNotifierProvider.notifier);
    final member = _profileData?['member'] ?? {};
    final nameController = TextEditingController(text: member['name'] ?? '');
    final usernameController = TextEditingController(text: member['username'] ?? '');
    final phoneController = TextEditingController(text: member['phone'] ?? '');
    final emailController = TextEditingController(text: member['email'] ?? '—');
    final ctNameController = TextEditingController(
      text: member['ct']?['name'] ?? '—',
    );
    final subdomainController = TextEditingController(
      text:
          member['ct']?['subdomain'] != null &&
              member['ct']?['subdomain']?.toString().isNotEmpty == true
          ? '${member['ct']?['subdomain']}.fightflowtm.com.br'
          : '—',
    );


    final formKey = GlobalKey<FormState>();
    bool isSaving = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.7),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            // final dialogNavigator = Navigator.of(context); // unused
            final scaffoldMessenger = ScaffoldMessenger.of(context);

            return DraggableScrollableSheet(
              initialChildSize: 0.85,
              minChildSize: 0.5,
              maxChildSize: 0.95,
              expand: false,
              builder: (context, scrollController) {
                return ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(32),
                  ),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                    child: Container(
                      decoration: BoxDecoration(
                        color: const Color(0xFF09090B).withValues(alpha: 0.95),
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(32),
                        ),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.08),
                          width: 1.0,
                        ),
                      ),
                      child: Form(
                        key: formKey,
                        child: SingleChildScrollView(
                          controller: scrollController,
                          padding: EdgeInsets.fromLTRB(
                            24,
                            16,
                            24,
                            MediaQuery.of(context).viewInsets.bottom + 32,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Center(
                                child: Container(
                                  width: 40,
                                  height: 4,
                                  margin: const EdgeInsets.only(bottom: 24),
                                  decoration: BoxDecoration(
                                    color: Colors.white24,
                                    borderRadius: BorderRadius.circular(2),
                                  ),
                                ),
                              ),
                              const Text(
                                'Dados Cadastrais',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 0.2,
                                ),
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                'Mantenha suas informações de administrador atualizadas.',
                                style: TextStyle(
                                  color: Colors.white54,
                                  fontSize: 13,
                                ),
                              ),
                              const SizedBox(height: 28),

                              // Section 1: Dados de Contato e Perfil
                              const Text(
                                'INFORMAÇÕES DE CONTATO E PERFIL',
                                style: TextStyle(
                                  color: Colors.white54,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 1.0,
                                ),
                              ),
                              const SizedBox(height: 12),

                              // Name
                              TextFormField(
                                controller: nameController,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                ),
                                decoration: _inputDecoration(
                                  'Nome Completo',
                                  Icons.person_outline,
                                ),
                                validator: (v) => v == null || v.trim().isEmpty
                                    ? 'Informe seu nome'
                                    : null,
                              ),
                              const SizedBox(height: 16),

                              // Username
                              TextFormField(
                                controller: usernameController,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                ),
                                decoration: _inputDecoration(
                                  'Nome de Usuário (Username)',
                                  Icons.alternate_email,
                                ),
                                validator: (v) {
                                  if (v == null || v.trim().isEmpty) {
                                    return 'Informe um nome de usuário';
                                  }
                                  final uTrim = v.trim().toLowerCase();
                                  if (!RegExp(r'^[a-zA-Z0-9_\-]+$').hasMatch(uTrim)) {
                                    return 'Apenas letras, números, underlines e hífens';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 16),

                              // Email (Read-only)
                              TextFormField(
                                controller: emailController,
                                enabled: false,
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 14,
                                ),
                                decoration: _inputDecoration(
                                  'E-mail de Login',
                                  Icons.email_outlined,
                                  enabled: false,
                                ),
                              ),
                              const SizedBox(height: 16),

                              // Phone
                              TextFormField(
                                controller: phoneController,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                ),
                                keyboardType: TextInputType.phone,
                                decoration: _inputDecoration(
                                  'WhatsApp / Celular',
                                  Icons.phone_outlined,
                                ),
                              ),
                              const SizedBox(height: 24),

                              // Section 2: Dados da Unidade
                              Text(
                                'DADOS DO ${loc.academyOrCtAbbr.toUpperCase()} (APENAS LEITURA)',
                                style: const TextStyle(
                                  color: Colors.white38,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 1.0,
                                ),
                              ),
                              const SizedBox(height: 12),

                              // CT Name (Read-only)
                              TextFormField(
                                controller: ctNameController,
                                enabled: false,
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 14,
                                ),
                                decoration: _inputDecoration(
                                  'Nome do ${loc.academyOrCt}',
                                  Icons.storefront_outlined,
                                  enabled: false,
                                ),
                              ),
                              const SizedBox(height: 16),

                              // Subdomain (Read-only)
                              TextFormField(
                                controller: subdomainController,
                                enabled: false,
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 14,
                                ),
                                decoration: _inputDecoration(
                                  'Subdomínio',
                                  Icons.language_outlined,
                                  enabled: false,
                                ),
                              ),
                              const SizedBox(height: 32),

                              // Actions
                              Row(
                                children: [
                                  Expanded(
                                    child: TextButton(
                                      onPressed: isSaving
                                          ? null
                                          : () => context.pop(),
                                      style: TextButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 16,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            16,
                                          ),
                                          side: BorderSide(
                                            color: Colors.white.withValues(
                                              alpha: 0.1,
                                            ),
                                          ),
                                        ),
                                      ),
                                      child: const Text(
                                        'Cancelar',
                                        style: TextStyle(color: Colors.white70),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: Container(
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(16),
                                        gradient: LinearGradient(
                                          colors: [
                                            ClientConfig.primaryColor,
                                            ClientConfig.primaryColor.withValues(alpha: 0.8),
                                          ],
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: ClientConfig.primaryColor.withValues(alpha: 0.25),
                                            blurRadius: 12,
                                            offset: const Offset(0, 4),
                                          ),
                                        ],
                                      ),
                                      child: ElevatedButton(
                                        onPressed: isSaving
                                            ? null
                                            : () async {
                                                if (!formKey.currentState!
                                                    .validate()) {
                                                  return;
                                                }

                                                setDialogState(
                                                  () => isSaving = true,
                                                );

                                                final navigator = Navigator.of(context);

                                                try {
                                                  final token =
                                                      await authProvider
                                                          .authService
                                                          .getToken();
                                                  final client = authProvider
                                                      .authService
                                                      .client;

                                                  if (token == null) {
                                                    throw Exception(
                                                      'Sessão expirada.',
                                                    );
                                                  }

                                                  await client.mutation(
                                                    'members:updateMyProfile',
                                                    {
                                                      'token': token,
                                                      'name': nameController.text.trim(),
                                                      'phone': phoneController.text.trim(),
                                                      'username': usernameController.text.trim().toLowerCase(),
                                                    },
                                                  );

                                                  // Sincronizar o estado local do usuário
                                                  await authProvider
                                                      .checkAuth();

                                                  // Invalida o cache do profileDataProvider e do userContextProvider para atualizar o header
                                                  ref.invalidate(userContextProvider);
                                                  ref
                                                      .read(profileUpdateProvider.notifier)
                                                      .update((state) => state + 1);

                                                  if (mounted) {
                                                    navigator.pop();
                                                    scaffoldMessenger.showSnackBar(
                                                      SnackBar(
                                                        content: const Text(
                                                          'Perfil atualizado com sucesso!',
                                                        ),
                                                        backgroundColor: Colors
                                                            .greenAccent
                                                            .shade700,
                                                        behavior:
                                                            SnackBarBehavior
                                                                .floating,
                                                        shape: RoundedRectangleBorder(
                                                          borderRadius:
                                                              BorderRadius.circular(
                                                                12,
                                                              ),
                                                        ),
                                                      ),
                                                    );
                                                  }

                                                  await _loadData();
                                                } catch (e) {
                                                  if (mounted) {
                                                    scaffoldMessenger.showSnackBar(
                                                      SnackBar(
                                                        content: Text(
                                                          'Erro ao atualizar perfil: ${e.toString().replaceAll('Exception: ', '')}',
                                                        ),
                                                        backgroundColor:
                                                            Colors.redAccent,
                                                      ),
                                                    );
                                                  }
                                                } finally {
                                                  setDialogState(
                                                    () => isSaving = false,
                                                  );
                                                }
                                              },
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: Colors.transparent,
                                          shadowColor: Colors.transparent,
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 16,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              16,
                                            ),
                                          ),
                                        ),
                                        child: isSaving
                                            ? const SizedBox(
                                                height: 18,
                                                width: 18,
                                                child:
                                                    CircularProgressIndicator(
                                                      strokeWidth: 2,
                                                      color: Colors.white,
                                                    ),
                                              )
                                            : const Text(
                                                'Salvar',
                                                style: TextStyle(
                                                  color: Colors.white,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }
  

  InputDecoration _inputDecoration(
    String label,
    IconData icon, {
    bool enabled = true,
  }) {
    return InputDecoration(
      prefixIcon: Icon(
        icon,
        color: enabled ? Colors.white54 : Colors.white30,
        size: 20,
      ),
      labelText: label,
      labelStyle: TextStyle(
        color: enabled ? Colors.white54 : Colors.white30,
        fontSize: 13,
      ),
      filled: true,
      fillColor: enabled
          ? Colors.white.withValues(alpha: 0.02)
          : Colors.white.withValues(alpha: 0.01),
      contentPadding: const EdgeInsets.symmetric(vertical: 18, horizontal: 16),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
      ),
      disabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.04)),
      ),
      focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: BorderSide(color: ClientConfig.primaryColor, width: 1.5),
                              ),
    );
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

    return Scaffold(
      backgroundColor: const Color(0xFF000000),
      body: AnimatedBackground(
        child: _isLoading
            ? Center(
                child: CircularProgressIndicator(
                  valueColor: AlwaysStoppedAnimation<Color>(ClientConfig.primaryColor),
                ),
              )
            : _error != null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24.0),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.error_outline,
                        color: Colors.redAccent,
                        size: 48,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        _error!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 24),
                      ElevatedButton(
                        onPressed: _loadData,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: ClientConfig.primaryColor,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text(
                          'Tentar Novamente',
                          style: TextStyle(color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                ),
              )
            : _buildProfileContent(),
      ),
    );
  }

  Widget _buildProfileContent() {
    final member = _profileData?['member'] ?? {};
    final user = ref.watch(authNotifierProvider).currentUser;
    final roleLabel = _profileRoleLabel(user);
    final name = member['name'] ?? roleLabel;
    final topPadding = MediaQuery.of(context).padding.top;

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header com Imagem de Capa, Botão Voltar e Avatar (Overlap)
          Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              // Elemento base invisível para determinar o tamanho físico do Stack (225 pixels de altura)
              const SizedBox(
                height: 225,
                width: double.infinity,
              ),
              // Imagem de Capa com Gradiente posicionada no topo
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: 180,
                child: Container(
                  decoration: const BoxDecoration(
                    image: DecorationImage(
                      image: AssetImage('assets/capas/fitflow_perfil.jpeg'),
                      fit: BoxFit.cover,
                    ),
                  ),
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.black.withValues(alpha: 0.4),
                          Colors.black.withValues(alpha: 0.8),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              // Botão de Voltar Flutuante com Glassmorphism
              Positioned(
                top: topPadding > 0 ? topPadding + 10 : 20,
                left: 20,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 10.0, sigmaY: 10.0),
                    child: Container(
                      height: 40,
                      width: 40,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.15),
                          width: 1.0,
                        ),
                      ),
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () => context.pop(),
                          child: const Icon(
                            Icons.arrow_back_ios_new_rounded,
                            color: Colors.white,
                            size: 18,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              // Avatar com Efeito de Overlap (Posicionado na parte inferior do Stack)
              Positioned(
                bottom: 0,
                child: GestureDetector(
                  onTap: _isUploadingPhoto ? null : _changeProfilePhoto,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      // Anel luminoso pulsante
                      AnimatedBuilder(
                        animation: _avatarPulseController,
                        builder: (context, child) {
                          final ringWidth = 3.0 + (_avatarPulseController.value * 2.0);
                          return Container(
                            width: 96,
                            height: 96,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: ClientConfig.primaryColor.withValues(alpha: 0.8),
                                width: ringWidth,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: ClientConfig.primaryColor.withValues(alpha: 0.35),
                                  blurRadius: 18,
                                  spreadRadius: 2,
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                      Hero(
                        tag: widget.heroTag,
                        child: CircleAvatar(
                          radius: 43,
                          backgroundColor: const Color(0xFF09090B),
                          child: _isUploadingPhoto
                              ? SizedBox(
                                  width: 24,
                                  height: 24,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.5,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      ClientConfig.primaryColor,
                                    ),
                                  ),
                                )
                              : member['avatarUrl'] != null &&
                                      member['avatarUrl'].toString().isNotEmpty
                                  ? ClipOval(
                                      child: Builder(
                                        builder: (context) {
                                          final rawUrl = member['avatarUrl'].toString();
                                          final separator = rawUrl.contains('?') ? '&' : '?';
                                          final cachedUrl = '$rawUrl${separator}t=$_photoKey';
                                          return Image.network(
                                            cachedUrl,
                                            key: ValueKey('avatar_$_photoKey'),
                                            width: double.infinity,
                                            height: double.infinity,
                                            fit: BoxFit.cover,
                                            errorBuilder: (context, error, stackTrace) {
                                              return Icon(
                                                Icons.person_outline,
                                                size: 46,
                                                color: ClientConfig.primaryColor,
                                                );
                                            },
                                          );
                                        },
                                      ),
                                    )
                                  : Icon(
                                      Icons.person_outline,
                                      size: 46,
                                      color: ClientConfig.primaryColor,
                                    ),
                        ),
                      ),
                      if (!_isUploadingPhoto)
                        Positioned(
                          bottom: 0,
                          right: 0,
                          child: Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: ClientConfig.primaryColor,
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.4),
                                  blurRadius: 4,
                                  offset: const Offset(0, 2),
                                )
                              ],
                            ),
                            child: const Icon(
                              Icons.camera_alt_outlined,
                              size: 13,
                              color: Colors.white,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          
          // Espaço para compensar o overlap do avatar
          const SizedBox(height: 11),

          // Nome e papel no CT
          _buildAnimatedWidget(
            delay: 50,
            child: Column(
              children: [
                Text(
                  name,
                  style: GoogleFonts.outfit(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    letterSpacing: -0.2,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 4.5,
                  ),
                  decoration: BoxDecoration(
                    color: ClientConfig.primaryColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: ClientConfig.primaryColor.withValues(alpha: 0.25),
                      width: 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _profileRoleIcon(user),
                        color: ClientConfig.primaryColor,
                        size: 13,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        roleLabel,
                        style: GoogleFonts.inter(
                          color: ClientConfig.primaryColor,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.0,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 30),

          // INFORMAÇÕES PESSOAIS
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildAnimatedWidget(
                  delay: 150,
                  child: _buildGlassContainer(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'INFORMAÇÕES PESSOAIS',
                              style: GoogleFonts.inter(
                                color: Colors.white54,
                                fontSize: 10.5,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 1.2,
                              ),
                            ),
                            IconButton(
                              icon: Icon(
                                Icons.edit_outlined,
                                color: ClientConfig.primaryColor,
                                size: 18,
                              ),
                              onPressed: _showEditProfileDialog,
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        _buildInfoRow(
                          Icons.email_outlined,
                          'E-mail',
                          member['email'] ?? 'Não informado',
                        ),
                        const Divider(color: Colors.white10, height: 24),
                        _buildInfoRow(
                          Icons.alternate_email,
                          'Nome de Usuário',
                          member['username'] != null && member['username'].toString().isNotEmpty
                              ? '@${member['username']}'
                              : 'Não informado',
                        ),
                        const Divider(color: Colors.white10, height: 24),
                        _buildInfoRow(
                          Icons.phone_outlined,
                          'WhatsApp / Celular',
                          member['phone'] ?? 'Não informado',
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 20),

                // DADOS DA UNIDADE
                _buildAnimatedWidget(
                  delay: 200,
                  child: _buildGlassContainer(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'DADOS DA UNIDADE',
                          style: GoogleFonts.inter(
                            color: Colors.white54,
                            fontSize: 10.5,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1.2,
                          ),
                        ),
                        const SizedBox(height: 16),
                        _buildInfoRow(
                          Icons.storefront_outlined,
                          'Nome do CT',
                          member['ct']?['name'] ?? 'Não informado',
                        ),
                        const Divider(color: Colors.white10, height: 24),
                        _buildInfoRow(
                          Icons.language_outlined,
                          'Subdomínio',
                          member['ct']?['subdomain'] != null &&
                                  member['ct']?['subdomain']
                                      .toString()
                                      .isNotEmpty ==
                                      true
                              ? '${member['ct']?['subdomain']}.fightflowtm.com.br'
                              : 'Não informado',
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                if (const {'admin', 'owner', 'fitflow_admin', 'dono'}.contains(user?['role']?.toString().toLowerCase())) ...[
                  _buildGlassContainer(child: const AdminWhatsappNumbersCard()),
                  const SizedBox(height: 20),
                ],
                // CONFIGURAÇÕES E SEGURANÇA
                _buildAnimatedWidget(
                  delay: 250,
                  child: _buildGlassContainer(
                    padding: EdgeInsets.zero,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 20, 20, 4),
                          child: Text(
                            'CONFIGURAÇÕES E SEGURANÇA',
                            style: GoogleFonts.inter(
                              color: Colors.white54,
                              fontSize: 10.5,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1.2,
                            ),
                          ),
                        ),
                        _buildActionTile(
                          title: 'Alterar Senha de Acesso',
                          subtitle: 'Renovar credenciais de login',
                          icon: Icons.vpn_key_outlined,
                          iconColor: Colors.blueAccent,
                          onTap: () {
                            context.push('/admin/perfil/configuracoes/alterar-senha');
                          },
                        ),
                        Divider(
                          color: Colors.white.withValues(alpha: 0.05),
                          height: 1,
                        ),
                        _buildActionTile(
                          title: 'Encerrar e Excluir Conta',
                          subtitle: 'Excluir permanentemente todos os dados',
                          icon: Icons.delete_forever_outlined,
                          iconColor: Colors.redAccent,
                          onTap: _showDeleteAccountDialog,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 40),
        ],
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: ClientConfig.primaryColor, size: 18),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  color: Colors.white38,
                  fontSize: 11,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _showDeleteAccountDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF09090B),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
        ),
        title: Row(
          children: [
            const Icon(Icons.warning_amber_rounded, color: Colors.redAccent),
            const SizedBox(width: 8),
            Text(
              'Atenção!',
              style: GoogleFonts.outfit(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        content: Text(
          'Esta ação é permanente e irreversível. Todos os seus dados, cadastros, históricos de pagamentos e treinos vinculados a esta conta serão excluídos definitivamente. Deseja mesmo continuar?',
          style: GoogleFonts.inter(color: Colors.white70, fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => context.pop(),
            child: Text(
              'Cancelar',
              style: GoogleFonts.inter(color: Colors.white54),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              final navigator = Navigator.of(context);
              final scaffoldMessenger = ScaffoldMessenger.of(context);
              context.pop();
              setState(() {
                _isLoading = true;
              });
              try {
                await ref.read(authNotifierProvider.notifier).deleteAccount();
                navigator.popUntil((route) => route.isFirst);
              } catch (e) {
                if (mounted) {
                  setState(() {
                    _isLoading = false;
                  });
                  scaffoldMessenger.showSnackBar(
                    SnackBar(
                      content: Text('Erro ao excluir conta: $e'),
                      backgroundColor: Colors.redAccent,
                    ),
                  );
                }
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text(
              'Excluir Permanentemente',
              style: GoogleFonts.inter(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionTile({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color iconColor,
    required VoidCallback onTap,
  }) {
    return TouchScaleEffect(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: iconColor, size: 20),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.outfit(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: GoogleFonts.inter(
                      color: Colors.white.withValues(alpha: 0.6),
                      fontSize: 11,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: iconColor.withValues(alpha: 0.1),
                border: Border.all(
                  color: iconColor.withValues(alpha: 0.15),
                  width: 1,
                ),
              ),
              child: Icon(
                Icons.chevron_right_rounded,
                color: iconColor,
                size: 16,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGlassContainer({
    required Widget child,
    EdgeInsetsGeometry? padding,
  }) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16.0, sigmaY: 16.0),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.03),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.08),
              width: 1.0,
            ),
          ),
          child: child,
        ),
      ),
    );
  }

}
