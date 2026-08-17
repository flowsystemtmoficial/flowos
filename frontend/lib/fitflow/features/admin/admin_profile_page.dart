import 'dart:async';
import 'dart:convert';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/providers/providers.dart';
import '../../core/widgets/animated_background.dart';
import 'subscription_page.dart';
import 'widgets/module_toggle_widget.dart';
import 'package:go_router/go_router.dart';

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
  Map<String, dynamic>? _ctStats;
  String? _error;
  int _unreadNotificationsCount = 0;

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
    _fetchUnreadCount();
  }

  Future<void> _fetchUnreadCount() async {
    if (!mounted) return;
    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      if (token != null) {
        final count = await authProvider.authService.client.query('notifications:getUnreadCount', {'token': token});
        if (mounted) {
          setState(() {
            _unreadNotificationsCount = (count as num).toInt();
          });
        }
      }
    } catch (e) {
      debugPrint('Erro ao buscar notificações: $e');
    }
  }

  @override
  void dispose() {
    _contentAnimationController.dispose();
    _avatarPulseController.dispose();
    super.dispose();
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

      // Fetch CT statistics
      Map<String, dynamic>? stats;
      try {
        stats = await client.query('members:getOverviewCounts', {
          'token': token,
        });
      } catch (e) {
        debugPrint('Error fetching overview stats: $e');
      }

      if (mounted) {
        setState(() {
          _profileData = profile;
          _ctStats = stats;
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
                leading: const Icon(
                  Icons.photo_library_outlined,
                  color: Color(0xFF00F0FF),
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
                  color: Color(0xFF00F0FF),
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
      await client.mutation('members:updateMyProfile', {
        'token': token,
        'imageStorageId': storageId,
      });

      // 4. Sincronizar o estado local do usuário
      await authProvider.checkAuth();

      if (mounted) {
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



  Future<void> _openCtWebPanel() async {
    final member = _profileData?['member'] ?? {};
    final ct = member['ct'] ?? {};
    final customDomain = ct['customDomain'] as String?;
    final subdomain = ct['subdomain'] as String?;

    final ctUrl = (customDomain != null && customDomain.isNotEmpty)
        ? 'https://$customDomain'
        : 'https://${subdomain ?? 'academia'}.fightflow.com.br';

    try {
      final Uri uri = Uri.parse(ctUrl);
      final success = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!success && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Não foi possível abrir o link: $ctUrl'),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao abrir o link: $e'),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        );
      }
    }
  }

  void _showEditProfileDialog() {
    final authProvider = ref.read(authNotifierProvider.notifier);
    final member = _profileData?['member'] ?? {};
    final nameController = TextEditingController(text: member['name'] ?? '');
    final phoneController = TextEditingController(text: member['phone'] ?? '');
    final instagramController = TextEditingController(
      text: member['instagram'] ?? '',
    );
    final bioController = TextEditingController(text: member['bio'] ?? '');
    final specialtyController = TextEditingController(
      text: member['specialty'] ?? '',
    );
    final emailController = TextEditingController(text: member['email'] ?? '—');
    final ctNameController = TextEditingController(
      text: member['ct']?['name'] ?? '—',
    );
    final subdomainController = TextEditingController(
      text:
          member['ct']?['subdomain'] != null &&
              member['ct']?['subdomain']?.toString().isNotEmpty == true
          ? '${member['ct']?['subdomain']}.fightflow.com.br'
          : '—',
    );
    final addressController = TextEditingController(
      text: member['ct']?['address'] ?? '—',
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
                              const SizedBox(height: 16),

                              // Instagram
                              TextFormField(
                                controller: instagramController,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                ),
                                decoration: _inputDecoration(
                                  'Instagram (Ex: @seu_perfil)',
                                  Icons.camera_alt_outlined,
                                ),
                              ),
                              const SizedBox(height: 16),

                              // Specialty
                              TextFormField(
                                controller: specialtyController,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                ),
                                decoration: _inputDecoration(
                                  'Especialidades (Ex: Jiu-Jitsu, Muay Thai)',
                                  Icons.workspace_premium_outlined,
                                ),
                              ),
                              const SizedBox(height: 16),

                              // Bio
                              TextFormField(
                                controller: bioController,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                ),
                                maxLines: 3,
                                decoration: _inputDecoration(
                                  'Bio / Apresentação',
                                  Icons.description_outlined,
                                ),
                              ),
                              const SizedBox(height: 24),

                              // Section 2: Dados do CT
                              const Text(
                                'DADOS DO CT (APENAS LEITURA)',
                                style: TextStyle(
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
                                  'Nome do Centro de Treinamento',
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
                              const SizedBox(height: 16),

                              // Address (Read-only)
                              TextFormField(
                                controller: addressController,
                                enabled: false,
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 14,
                                ),
                                maxLines: 2,
                                decoration: _inputDecoration(
                                  'Endereço',
                                  Icons.location_on_outlined,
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
                                        gradient: const LinearGradient(
                                          colors: [
                                            Color(0xFF00F0FF),
                                            Color(0xFFFF3D00),
                                          ],
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: const Color(
                                              0xFF00F0FF,
                                            ).withValues(alpha: 0.25),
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
                                                      'name': nameController
                                                          .text
                                                          .trim(),
                                                      'phone': phoneController
                                                          .text
                                                          .trim(),
                                                      'instagram':
                                                          instagramController
                                                              .text
                                                              .trim(),
                                                      'bio': bioController.text
                                                          .trim(),
                                                      'specialty':
                                                          specialtyController
                                                              .text
                                                              .trim(),
                                                    },
                                                  );

                                                  // Sincronizar o estado local do usuário
                                                  await authProvider
                                                      .checkAuth();

                                                  if (mounted) {
                                                    context.pop();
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

  void _showChangePasswordDialog() {
    final currentPasswordController = TextEditingController();
    final newPasswordController = TextEditingController();
    final confirmPasswordController = TextEditingController();
    final formKey = GlobalKey<FormState>();
    bool isUpdating = false;

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            // final dialogNavigator = Navigator.of(context); // unused
            final scaffoldMessenger = ScaffoldMessenger.of(context);

            return AlertDialog(
              backgroundColor: const Color(0xFF09090B),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
                side: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
              ),
              title: const Text(
                'Alterar Senha',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
              content: Form(
                key: formKey,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextFormField(
                        controller: currentPasswordController,
                        obscureText: true,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                        ),
                        decoration: _inputDecoration(
                          'Senha Atual',
                          Icons.lock_outline,
                        ),
                        validator: (v) => v == null || v.isEmpty
                            ? 'Informe a senha atual'
                            : null,
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: newPasswordController,
                        obscureText: true,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                        ),
                        decoration: _inputDecoration(
                          'Nova Senha (mín. 8 char)',
                          Icons.vpn_key_outlined,
                        ),
                        validator: (v) {
                          if (v == null || v.length < 8) {
                            return 'Mínimo de 8 caracteres';
                          }
                          if (!RegExp(r'[A-Z]').hasMatch(v)) {
                            return 'Deve conter uma letra maiúscula';
                          }
                          if (!RegExp(r'[a-z]').hasMatch(v)) {
                            return 'Deve conter uma letra minúscula';
                          }
                          if (!RegExp(r'\d').hasMatch(v)) {
                            return 'Deve conter um número';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: confirmPasswordController,
                        obscureText: true,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                        ),
                        decoration: _inputDecoration(
                          'Confirmar Nova Senha',
                          Icons.vpn_key_outlined,
                        ),
                        validator: (v) => v != newPasswordController.text
                            ? 'As senhas não coincidem'
                            : null,
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isUpdating ? null : () => context.pop(),
                  child: const Text(
                    'Cancelar',
                    style: TextStyle(color: Colors.white54),
                  ),
                ),
                ElevatedButton(
                  onPressed: isUpdating
                      ? null
                      : () async {
                          if (!formKey.currentState!.validate()) return;

                          setDialogState(() => isUpdating = true);

                          try {
                            final authProvider = ref.read(authNotifierProvider.notifier);
                            final token = await authProvider.authService
                                .getToken();
                            final client = authProvider.authService.client;

                            if (token == null) {
                              throw Exception('Sessão expirada.');
                            }

                            await client.mutation('auth:updatePassword', {
                              'token': token,
                              'currentPassword': currentPasswordController.text,
                              'newPassword': newPasswordController.text,
                            });

                            if (mounted) {
                              context.pop();
                              scaffoldMessenger.showSnackBar(
                                SnackBar(
                                  content: const Text(
                                    'Senha alterada com sucesso!',
                                  ),
                                  backgroundColor: Colors.greenAccent.shade700,
                                  behavior: SnackBarBehavior.floating,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                              );
                            }
                          } catch (e) {
                            if (mounted) {
                              scaffoldMessenger.showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Erro ao alterar senha: ${e.toString().replaceAll('Exception: ', '')}',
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
                            setDialogState(() => isUpdating = false);
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF00F0FF),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: isUpdating
                      ? const SizedBox(
                          height: 16,
                          width: 16,
                          child: CircularProgressIndicator(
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
              ],
            );
          },
        );
      },
    );
  }

  void _showLogoutDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF09090B),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
        ),
        title: const Text(
          'Sair da Conta',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        content: const Text(
          'Deseja realmente sair da sua conta?',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => context.pop(),
            child: const Text(
              'Cancelar',
              style: TextStyle(color: Colors.white54),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              // final navigator = Navigator.of(context); // unused
              context.pop();
              final authProvider = ref.read(authNotifierProvider.notifier);
              await authProvider.logout();
              if (mounted) {
                context.go('/');
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFFF3D00),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text(
              'Sair',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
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
        title: const Text(
          'Excluir Conta',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        content: const Text(
          'Atenção: Esta ação é irreversível e excluirá permanentemente todos os seus dados. Se você for o único administrador deste CT, o Centro de Treinamento também será excluído.\n\nDeseja realmente prosseguir?',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => context.pop(),
            child: const Text(
              'Cancelar',
              style: TextStyle(color: Colors.white54),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              // final navigator = Navigator.of(context); // unused
              final scaffoldMessenger = ScaffoldMessenger.of(context);
              context.pop();

              // Mostrar indicador de carregamento
              unawaited(
                showDialog(
                  context: context,
                  barrierDismissible: false,
                  builder: (context) => const Center(
                    child: CircularProgressIndicator(color: Color(0xFFFF3D00)),
                  ),
                ),
              );

              try {
                final authProvider = ref.read(authNotifierProvider.notifier);
                await authProvider.deleteAccount();
                if (mounted) {
                  // Fechar indicador de carregamento
                  context.pop();
                  // Voltar para a tela inicial / login
                  context.go('/');
                  scaffoldMessenger.showSnackBar(
                    const SnackBar(
                      content: Text('Sua conta foi excluída com sucesso.'),
                      backgroundColor: Colors.green,
                    ),
                  );
                }
              } catch (e) {
                if (mounted) {
                  // Fechar indicador de carregamento
                  context.pop();
                  scaffoldMessenger.showSnackBar(
                    SnackBar(
                      content: Text('Erro ao excluir conta: $e'),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFFF3D00),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text(
              'Excluir',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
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
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: Color(0xFF00F0FF), width: 1.5),
      ),
    );
  }

  Widget _buildPlanCard() {
    const planAccent = Color(0xFF00F0FF);
    return GestureDetector(
      onTap: () => Navigator.of(
        context,
      ).push(MaterialPageRoute(builder: (_) => const SubscriptionPage())),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  planAccent.withValues(alpha: 0.1),
                  Colors.white.withValues(alpha: 0.02),
                ],
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: planAccent.withValues(alpha: 0.25)),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF00F0FF), Color(0xFF00B0FF)],
                    ),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.workspace_premium,
                    color: Colors.white,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 14),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'MEU PLANO',
                        style: TextStyle(
                          color: Colors.white38,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.2,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Ver assinatura e fazer upgrade',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, color: Colors.white38),
              ],
            ),
          ),
        ),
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
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        automaticallyImplyLeading: false,
        centerTitle: false,
        title: const Text(
          'Perfil do Administrador',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.2,
          ),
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
        actions: [
          // Notificações
          IconButton(
            icon: _unreadNotificationsCount > 0
                ? Badge(
                    label: Text(
                      _unreadNotificationsCount.toString(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    backgroundColor: const Color(0xFFFF6D00),
                    child: const Icon(Icons.notifications_outlined, color: Colors.white70),
                  )
                : const Icon(Icons.notifications_outlined, color: Colors.white70),
            onPressed: () {
              context.push('/admin/painel/notificacoes').then((_) {
                _fetchUnreadCount();
              });
            },
          ),
          const SizedBox(width: 8),
          Consumer(
            builder: (context, ref, child) {
              final authProviderState = ref.watch(authNotifierProvider);
              final user = authProviderState.currentUser;
              return PopupMenuButton<String>(
                offset: const Offset(16, 50),
                color: const Color(0xFF09090B),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
                ),
                onSelected: (value) {
                  if (value == 'config') {
                    context.push('/admin/perfil/configuracoes/geral');
                  } else if (value == 'logout') {
                    ref.read(authNotifierProvider.notifier).logout();
                  }
                },
                itemBuilder: (BuildContext context) => [
                  const PopupMenuItem(
                    value: 'config',
                    child: Row(
                      children: [
                        Icon(Icons.settings_outlined, color: Colors.white70, size: 20),
                        SizedBox(width: 12),
                        Text('Configurações', style: TextStyle(color: Colors.white)),
                      ],
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'logout',
                    child: Row(
                      children: [
                        Icon(Icons.logout, color: Colors.redAccent, size: 20),
                        SizedBox(width: 12),
                        Text('Sair', style: TextStyle(color: Colors.redAccent)),
                      ],
                    ),
                  ),
                ],
                child: Padding(
                  padding: const EdgeInsets.only(right: 16.0),
                  child: Center(
                    child: Hero(
                      tag: 'admin-avatar-profile-header',
                      child: Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF00F0FF).withValues(alpha: 0.3),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: CircleAvatar(
                          radius: 18,
                          backgroundColor: const Color(0xFF00F0FF).withValues(alpha: 0.15),
                          child: user?['ctLogoUrl'] != null && user!['ctLogoUrl'].toString().isNotEmpty
                              ? ClipOval(
                                  child: Image.network(
                                    user['ctLogoUrl'].toString(),
                                    width: double.infinity,
                                    height: double.infinity,
                                    fit: BoxFit.cover,
                                    errorBuilder: (context, error, stackTrace) {
                                      final displayUnitName = user['ctName'] ?? 'U';
                                      return Text(
                                        displayUnitName.toString().isNotEmpty ? displayUnitName.toString().substring(0, 1).toUpperCase() : 'U',
                                        style: const TextStyle(color: Color(0xFF00F0FF), fontWeight: FontWeight.bold, fontSize: 16),
                                      );
                                    },
                                  ),
                                )
                              : Builder(
                                  builder: (context) {
                                    final displayUnitName = user?['ctName'] ?? 'U';
                                    return Text(
                                      displayUnitName.toString().isNotEmpty ? displayUnitName.toString().substring(0, 1).toUpperCase() : 'U',
                                      style: const TextStyle(color: Color(0xFF00F0FF), fontWeight: FontWeight.bold, fontSize: 16),
                                    );
                                  }
                                ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }
          ),
        ],
      ),
      body: AnimatedBackground(
        child: _isLoading
            ? const Center(
                child: CircularProgressIndicator(
                  valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF00F0FF)),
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
                          backgroundColor: const Color(0xFF00F0FF),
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
    final name = member['name'] ?? 'Administrador';
    final ctCode = member['ct']?['ctCode'] ?? '—';

    // Stats
    final totalStudents = ((_ctStats?['students']?['total'] ?? 0) as num)
        .toInt();
    final activeStudents = ((_ctStats?['students']?['active'] ?? 0) as num)
        .toInt();
    final totalInstructors = ((_ctStats?['instructors']?['total'] ?? 0) as num)
        .toInt();
    final classCount = ((member['classCount'] ?? 0) as num).toInt();

    return SafeArea(
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20.0, 16.0, 20.0, 40.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Hero Photo / Name Card
            _buildAnimatedWidget(
              delay: 0,
              child: _buildGlassContainer(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    GestureDetector(
                      onTap: _isUploadingPhoto ? null : _changeProfilePhoto,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          // Glowing Pulsing Outer Ring
                          AnimatedBuilder(
                            animation: _avatarPulseController,
                            builder: (context, child) {
                              final ringWidth =
                                  4.0 + (_avatarPulseController.value * 2.0);
                              return Container(
                                width: 92,
                                height: 92,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: const Color(
                                      0xFF00F0FF,
                                    ).withValues(alpha: 0.6),
                                    width: ringWidth,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: const Color(
                                        0xFF00F0FF,
                                      ).withValues(alpha: 0.3),
                                      blurRadius: 16,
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
                              radius: 40,
                              backgroundColor: const Color(0xFF09090B),
                              child: _isUploadingPhoto
                                  ? const SizedBox(
                                      width: 24,
                                      height: 24,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.5,
                                        valueColor:
                                            AlwaysStoppedAnimation<Color>(
                                              Color(0xFF00F0FF),
                                            ),
                                      ),
                                    )
                                  : member['avatarUrl'] != null &&
                                        member['avatarUrl']
                                            .toString()
                                            .isNotEmpty
                                  ? ClipOval(
                                      child: Image.network(
                                        member['avatarUrl'].toString(),
                                        width: double.infinity,
                                        height: double.infinity,
                                        fit: BoxFit.cover,
                                        errorBuilder:
                                            (context, error, stackTrace) =>
                                                const Icon(
                                                  Icons.person_outline,
                                                  size: 44,
                                                  color: Color(0xFF00F0FF),
                                                ),
                                      ),
                                    )
                                  : const Icon(
                                      Icons.person_outline,
                                      size: 44,
                                      color: Color(0xFF00F0FF),
                                    ),
                            ),
                          ),
                          if (!_isUploadingPhoto)
                            Positioned(
                              bottom: 0,
                              right: 0,
                              child: Container(
                                padding: const EdgeInsets.all(6),
                                decoration: const BoxDecoration(
                                  color: Color(0xFF00F0FF),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.camera_alt_outlined,
                                  size: 14,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      name,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.2,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 6),
                    // Administrator Badge
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF00F0FF).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: const Color(
                            0xFF00F0FF,
                          ).withValues(alpha: 0.25),
                          width: 1,
                        ),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.shield_outlined,
                            color: Color(0xFF00F0FF),
                            size: 13,
                          ),
                          SizedBox(width: 6),
                          Text(
                            'ADMINISTRADOR',
                            style: TextStyle(
                              color: Color(0xFF00F0FF),
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1.0,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    // CT Code Badge
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.02),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.06),
                          width: 1.0,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.vpn_key_outlined,
                            color: Color(0xFFFFC107),
                            size: 14,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'CÓDIGO: $ctCode',
                            style: const TextStyle(
                              color: Color(0xFFFFC107),
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          IconButton(
                            icon: const Icon(
                              Icons.copy,
                              color: Colors.white38,
                              size: 14,
                            ),
                            constraints: const BoxConstraints(),
                            padding: const EdgeInsets.only(left: 4),
                            onPressed: () {
                              Clipboard.setData(ClipboardData(text: ctCode));
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: const Text('Código do CT copiado!'),
                                  backgroundColor: const Color(0xFF00F0FF),
                                  behavior: SnackBarBehavior.floating,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    // Modality Toggle
                    Center(
                      child: Consumer(
                        builder: (context, ref, child) {
                          final selectedModality = ref.watch(modalityIndexProvider);
                          return ModuleToggleWidget(
                            selectedIndex: selectedModality,
                            onChanged: (index) {
                              ref.read(modalityIndexProvider.notifier).setIndex(index);
                            },
                          );
                        }
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 32),

            // Plano e Assinatura
            _buildAnimatedWidget(
              delay: 200,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'PLANO E ASSINATURA',
                    style: TextStyle(
                      color: Colors.white54,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const SizedBox(height: 8),
                  _buildPlanCard(),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // CT Settings and account actions
            _buildAnimatedWidget(
              delay: 220,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'SISTEMA E SEGURANÇA',
                    style: TextStyle(
                      color: Colors.white54,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const SizedBox(height: 8),
                  GridView.count(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisCount: MediaQuery.of(context).size.width >= 1100 ? 5 : (MediaQuery.of(context).size.width >= 800 ? 4 : (MediaQuery.of(context).size.width >= 550 ? 3 : 2)),
                    mainAxisSpacing: 16,
                    crossAxisSpacing: 16,
                    childAspectRatio: MediaQuery.of(context).size.width < 450 ? 0.9 : 1.05,
                    children: [
                      _buildLinkCard(
                        title: 'Configurações',
                        subtitle: 'Dados cadastrais, CT, senha e conta',
                        icon: Icons.settings_outlined,
                        color: Colors.white70,
                        imagePath: 'assets/capas/configuração.png',
                        onTap: () {
                          context.push(
                            '/admin/perfil/configuracoes',
                            extra: {
                              'onShowEditProfile': _showEditProfileDialog,
                              'onShowChangePassword': _showChangePasswordDialog,
                              'onShowDeleteAccount': _showDeleteAccountDialog,
                            },
                          );
                        },
                      ),
                      _buildLinkCard(
                        title: 'Integrações e Pagamentos',
                        subtitle: 'Configurar Mercado Pago e Pix',
                        icon: Icons.payment_outlined,
                        color: Colors.greenAccent,
                        imagePath: 'assets/capas/integrações.png',
                        onTap: () {
                          context.push('/admin/perfil/integracoes');
                        },
                      ),
                      _buildLinkCard(
                        title: 'Preferências',
                        subtitle: 'Visualização, temas e comportamento',
                        icon: Icons.tune_outlined,
                        color: const Color(0xFF00F0FF),
                        onTap: () {
                          context.push('/admin/perfil/preferencias');
                        },
                      ),
                      _buildLinkCard(
                        title: 'Visualizar como Aluno',
                        subtitle: 'Acesse o portal do aluno',
                        icon: Icons.person_outline,
                        color: Colors.blueAccent,
                        onTap: () {
                          ref.read(authNotifierProvider.notifier).setViewingAsStudent(true);
                          context.go('/aluno/painel');
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // Help & Tutorials
            _buildAnimatedWidget(
              delay: 250,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'AJUDA E TUTORIAIS',
                    style: TextStyle(
                      color: Colors.white54,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const SizedBox(height: 8),
                  GridView.count(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisCount: MediaQuery.of(context).size.width >= 1100 ? 5 : (MediaQuery.of(context).size.width >= 800 ? 4 : (MediaQuery.of(context).size.width >= 550 ? 3 : 2)),
                    mainAxisSpacing: 16,
                    crossAxisSpacing: 16,
                    childAspectRatio: MediaQuery.of(context).size.width < 450 ? 0.9 : 1.05,
                    children: [
                      _buildLinkCard(
                        title: 'Como gerenciar o CT (Tutorial)',
                        subtitle: 'Rever o tutorial guiado de administração',
                        icon: Icons.help_outline,
                        color: Colors.amberAccent,
                        imagePath: 'assets/capas/tutorial-app.png',
                        onTap: () {
                          context.push('/admin/perfil/onboarding', extra: {'isReplay': true});
                        },
                      ),
                      _buildLinkCard(
                        title: 'Sobre o APP',
                        subtitle: 'Informações institucionais e versão',
                        icon: Icons.info_outline_rounded,
                        color: Colors.blueAccent,
                        imagePath: 'assets/capas/sobre-app.png',
                        onTap: () {
                          context.push('/admin/perfil/sobre');
                        },
                      ),
                    ],
                  ),
                ],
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

  Widget _buildStatItem({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return _buildGlassContainer(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(height: 10),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white54, fontSize: 10),
          ),
        ],
      ),
    );
  }

  Widget _buildLinkCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    String? badgeText,
    Color? badgeColor,
    String? imagePath,
    required VoidCallback onTap,
  }) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12.0, sigmaY: 12.0),
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFF09090B),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: const Color(0xFF1F2937),
              width: 1.0,
            ),
            image: imagePath != null
                ? DecorationImage(
                    image: AssetImage(imagePath),
                    fit: BoxFit.cover,
                    opacity: 0.15,
                  )
                : null,
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(24),
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: 0.1),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(icon, color: color, size: 28),
                        ),
                        if (badgeText != null)
                          Flexible(
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: (badgeColor ?? color).withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: (badgeColor ?? color).withValues(alpha: 0.2),
                                  width: 1,
                                ),
                              ),
                              child: Text(
                                badgeText,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: badgeColor ?? color,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          )
                        else
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.white.withValues(alpha: 0.03),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.05),
                                width: 1,
                              ),
                            ),
                            child: const Icon(
                              Icons.chevron_right_rounded,
                              color: Colors.white54,
                              size: 20,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      title,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        height: 1.1,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Flexible(
                      child: Text(
                        subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white54,
                          fontSize: 11,
                          height: 1.2,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
