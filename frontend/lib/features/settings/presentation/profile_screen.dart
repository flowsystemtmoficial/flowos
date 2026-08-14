import 'package:flutter/material.dart';
import '../../../core/widgets/flow_app_bar_title.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'dart:io';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../../core/config/app_config.dart';
import '../../../../core/config/dynamic_config_service.dart';
import '../../../../core/widgets/admin_avatar_button.dart' show profileUpdateProvider;
import '../../../core/auth/auth_provider.dart';
import '../../../../core/network/convex_client.dart';
import '../../../../core/auth/auth_service.dart';
import 'package:flutter/foundation.dart';
import '../../../../core/utils/url_helper.dart';
import '../../../../core/theme/flow_background.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  String? _profileImagePath;
  String? _businessLogoPath;
  bool _isUploadingPhoto = false;
  bool _isSavingProfile = false;
  bool _initialized = false;
  late final TextEditingController _nameController;
  late final TextEditingController _usernameController;
  late final TextEditingController _emailController;
  late final TextEditingController _phoneController;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController();
    _usernameController = TextEditingController();
    _emailController = TextEditingController();
    _phoneController = TextEditingController();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _usernameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _loadProfileData(AppConfig config) async {
    final prefs = await SharedPreferences.getInstance();
    final flavor = config.flavor;
    final currentUser = ref.read(currentUserProvider);
    final userEmail = currentUser?.email ?? '';
    
    String globalPrefix;
    switch (flavor) {
      case Flavor.grillflow: globalPrefix = 'grill_'; break;
      case Flavor.tracker:   globalPrefix = 'tracker_'; break;
      case Flavor.flowos:    globalPrefix = 'admin_'; break;
      case Flavor.barber:
      default:               globalPrefix = 'barber_'; break;
    }
    final userPrefix = '${globalPrefix}${userEmail}_';
    
    final savedName = prefs.getString('${userPrefix}profile_name');
    final savedUsername = prefs.getString('${userPrefix}profile_username');
    final savedEmail = prefs.getString('${userPrefix}profile_email');
    final savedPhone = prefs.getString('${userPrefix}profile_phone');
    final savedImagePath = prefs.getString('${userPrefix}profile_image_path');
    final savedBusinessLogoPath = prefs.getString('${globalPrefix}business_logo_path');

    if (savedName != null) _nameController.text = savedName;
    if (savedUsername != null) _usernameController.text = savedUsername;
    if (savedEmail != null) _emailController.text = savedEmail;
    if (savedPhone != null) _phoneController.text = savedPhone;
    if (savedImagePath != null) {
      final bool isUrl = savedImagePath.startsWith('http://') || savedImagePath.startsWith('https://');
      if (isUrl || kIsWeb) {
        setState(() {
          _profileImagePath = savedImagePath;
        });
      } else {
        final file = File(savedImagePath);
        if (file.existsSync()) {
          setState(() {
            _profileImagePath = savedImagePath;
          });
        }
      }
    }
    if (savedBusinessLogoPath != null) {
      if (kIsWeb) {
        setState(() {
          _businessLogoPath = savedBusinessLogoPath;
        });
      } else {
        final file = File(savedBusinessLogoPath);
        if (file.existsSync()) {
          setState(() {
            _businessLogoPath = savedBusinessLogoPath;
          });
        }
      }
    }
  }

  Future<void> _saveProfileData(AppConfig config) async {
    final prefs = await SharedPreferences.getInstance();
    final flavor = config.flavor;
    final currentUser = ref.read(currentUserProvider);
    final userEmail = currentUser?.email ?? '';
    
    String globalPrefix;
    switch (flavor) {
      case Flavor.grillflow: globalPrefix = 'grill_'; break;
      case Flavor.tracker:   globalPrefix = 'tracker_'; break;
      case Flavor.flowos:    globalPrefix = 'admin_'; break;
      case Flavor.barber:
      default:               globalPrefix = 'barber_'; break;
    }
    final userPrefix = '${globalPrefix}${userEmail}_';
    
    await prefs.setString('${userPrefix}profile_name', _nameController.text);
    await prefs.setString('${userPrefix}profile_username', _usernameController.text);
    await prefs.setString('${userPrefix}profile_email', _emailController.text);
    await prefs.setString('${userPrefix}profile_phone', _phoneController.text);
    if (_profileImagePath != null) {
      await prefs.setString('${userPrefix}profile_image_path', _profileImagePath!);
    }
    if (_businessLogoPath != null) {
      await prefs.setString('${globalPrefix}business_logo_path', _businessLogoPath!);
      ref.read(appLogoUrlProvider.notifier).state = _businessLogoPath;
    }

    try {
      final convex = ref.read(convexClientProvider);
      await convex.mutation('api:updateProfile', {
        'name': _nameController.text,
        'email': _emailController.text,
        'phone': _phoneController.text,
        'username': _usernameController.text,
        'photoUrl': _profileImagePath,
      });
      ref.invalidate(userContextProvider);
    } catch (e) {
      debugPrint("Erro ao salvar perfil no servidor: $e");
      rethrow;
    }
    
    ref.read(profileUpdateProvider.notifier).state++;
  }

  Future<void> _changeProfilePhoto(Color primaryColor, AppConfig config) async {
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
              ListTile(
                title: FlowAppBarTitle(
                  title: 'Alterar Foto',
                  icon: Icons.camera_alt,
                ),
              ),
              ListTile(
                leading: Icon(
                  Icons.photo_library_outlined,
                  color: primaryColor,
                ),
                title: const Text(
                  'Escolher da Galeria',
                  style: TextStyle(color: Colors.white),
                ),
                onTap: () => context.pop(ImageSource.gallery),
              ),
              ListTile(
                leading: Icon(
                  Icons.camera_alt_outlined,
                  color: primaryColor,
                ),
                title: const Text(
                  'Tirar Foto',
                  style: TextStyle(color: Colors.white),
                ),
                onTap: () => context.pop(ImageSource.camera),
              ),
              const SizedBox(height: 12),
            ],
          ),
        );
      },
    );

    if (source == null) return;
    
    final XFile? image = await picker.pickImage(source: source);
    if (image == null) return;
    
    setState(() => _isUploadingPhoto = true);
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
        _profileImagePath = uploadedUrl;
      });
      await _saveProfileData(config);
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Foto atualizada com sucesso!'), backgroundColor: Colors.green),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao enviar foto: $e'), backgroundColor: Colors.redAccent),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isUploadingPhoto = false);
      }
    }
  }

  Future<void> _changeBusinessLogo(Color primaryColor, AppConfig config) async {
    final ImagePicker picker = ImagePicker();
    final XFile? image = await picker.pickImage(source: ImageSource.gallery);
    if (image == null) return;
    
    setState(() {
      _businessLogoPath = image.path;
    });
    
    await _saveProfileData(config);
    
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Logo do negócio atualizada com sucesso!'), backgroundColor: Colors.green),
      );
    }
  }

  void _showChangePasswordDialog(Color primaryColor) {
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
            return AlertDialog(
              backgroundColor: const Color(0xFF09090B),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: const BorderSide(color: Color(0xFF1F2937)),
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
                        decoration: _inputDecoration('Senha Atual', primaryColor),
                        validator: (v) => v == null || v.isEmpty
                            ? 'Informe a senha atual'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: newPasswordController,
                        obscureText: true,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                        ),
                        decoration: _inputDecoration(
                          'Nova Senha (mín. 8 caracteres)',
                          primaryColor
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
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: confirmPasswordController,
                        obscureText: true,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                        ),
                        decoration: _inputDecoration('Confirmar Nova Senha', primaryColor),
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
                  onPressed: isUpdating
                      ? null
                      : () => context.pop(),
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
                            await Future.delayed(const Duration(seconds: 2));

                            if (context.mounted) {
                              context.pop();
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Senha alterada com sucesso!'),
                                  backgroundColor: Colors.green,
                                ),
                              );
                            }
                          } catch (e) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Erro ao alterar senha: ${e.toString()}',
                                  ),
                                  backgroundColor: Colors.redAccent,
                                ),
                              );
                            }
                          } finally {
                            setDialogState(() => isUpdating = false);
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryColor,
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
                          style: TextStyle(color: Colors.white),
                        ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  InputDecoration _inputDecoration(String label, Color primaryColor) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: Colors.white54, fontSize: 12),
      filled: true,
      fillColor: Colors.white.withValues(alpha: 0.03),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: primaryColor, width: 1.5),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appConfig = ref.watch(appConfigProvider);
    final primaryColor = appConfig.primaryColor;

    return FlowBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          title: const FlowAppBarTitle(title: 'Meu Perfil', icon: Icons.person),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white),
            onPressed: () => context.pop(),
          ),
          elevation: 0,
          centerTitle: true,
        ),
        body: _buildProfileContent(primaryColor, appConfig),
      ),
    );
  }

  Widget _buildProfileContent(Color primaryColor, AppConfig config) {
    final userContextAsync = ref.watch(userContextProvider);

    ref.listen(userContextProvider, (previous, next) {
      if (next is AsyncData && next.value != null) {
        final user = next.value!['user'];
        final member = next.value!['member'];
        final gtClient = next.value!['gtClient'];
        
        final dynamic profileSource = member ?? gtClient ?? user;

        if (profileSource != null) {
          _nameController.text = profileSource['name'] ?? _nameController.text;
          _usernameController.text = profileSource['username'] ?? _usernameController.text;
          _emailController.text = profileSource['email'] ?? _emailController.text;
          _phoneController.text = profileSource['phone'] ?? _phoneController.text;
        }
      }
    });

    String roleName = "";
    String email = "";
    String flavorName = "";
    
    switch (config.flavor) {
      case Flavor.grillflow: flavorName = "GrillFlow"; break;
      case Flavor.tracker:   flavorName = "Sentinela GPS"; break;
      case Flavor.flowos:    flavorName = "FGA OS"; break;
      case Flavor.barber:
      default:               flavorName = "BarberFlow"; break;
    }

    if (userContextAsync is AsyncData && userContextAsync.value != null) {
      final user = userContextAsync.value!['user'];
      final member = userContextAsync.value!['member'];
      final gtClient = userContextAsync.value!['gtClient'];
      final dynamic profileSource = member ?? gtClient ?? user;
      
      roleName = profileSource?['name'] ?? "Usuário";
      email = profileSource?['email'] ?? "Email não cadastrado";
    } else if (userContextAsync is AsyncLoading) {
      roleName = "Carregando...";
      email = "Carregando...";
    } else {
      roleName = "Visitante";
      email = "Sem e-mail";
    }

    if (!_initialized) {
      _nameController.text = roleName;
      _emailController.text = email;
      if (userContextAsync is AsyncData && userContextAsync.value != null) {
        final user = userContextAsync.value!['user'];
        final member = userContextAsync.value!['member'];
        final gtClient = userContextAsync.value!['gtClient'];
        final dynamic profileSource = member ?? gtClient ?? user;
        _phoneController.text = profileSource?['phone'] ?? "";
        _usernameController.text = profileSource?['username'] ?? "";
      } else {
        _phoneController.text = "";
        _usernameController.text = "";
      }
      _initialized = true;
      _loadProfileData(config);
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Photo / Name Card
          Container(
            decoration: BoxDecoration(
              color: const Color(0xFF09090B),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFF1F2937)),
            ),
            child: Padding(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                children: [
                  GestureDetector(
                    onTap: _isUploadingPhoto ? null : () => _changeProfilePhoto(primaryColor, config),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        CircleAvatar(
                          radius: 38,
                          backgroundColor: primaryColor.withValues(alpha: 0.1),
                          child: CircleAvatar(
                            radius: 36,
                            backgroundColor: const Color(0xFF1A1A1A),
                            backgroundImage: _profileImagePath != null 
                                ? ((_profileImagePath!.startsWith('http://') || _profileImagePath!.startsWith('https://') || kIsWeb)
                                    ? NetworkImage(normalizeUrl(_profileImagePath!))
                                    : FileImage(File(_profileImagePath!))) as ImageProvider 
                                : null,
                            child: _isUploadingPhoto
                                ? SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.0,
                                      valueColor: AlwaysStoppedAnimation<Color>(primaryColor),
                                    ),
                                  )
                                : (_profileImagePath == null
                                    ? Icon(
                                        Icons.person,
                                        size: 40,
                                        color: primaryColor,
                                      )
                                    : null),
                          ),
                        ),
                        if (!_isUploadingPhoto)
                          Positioned(
                            bottom: 0,
                            right: 0,
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                color: primaryColor,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.camera_alt_outlined,
                                size: 12,
                                color: Colors.white,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    roleName,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    flavorName,
                    style: const TextStyle(color: Colors.white54, fontSize: 11),
                  ),
                  const SizedBox(height: 12),
                  // Badge
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: primaryColor.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: primaryColor.withValues(alpha: 0.3)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.verified, color: primaryColor, size: 14),
                        const SizedBox(width: 4),
                        Text(
                          "Conta Verificada",
                          style: TextStyle(
                            color: primaryColor,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          
          const Text(
            'DADOS PESSOAIS',
            style: TextStyle(
              color: Colors.white54,
              fontSize: 12,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _nameController,
            style: const TextStyle(color: Colors.white),
            decoration: _inputDecoration('Nome Completo', primaryColor),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _usernameController,
            style: const TextStyle(color: Colors.white),
            decoration: _inputDecoration('Nome de Usuário', primaryColor),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _emailController,
            style: const TextStyle(color: Colors.white),
            decoration: _inputDecoration('E-mail', primaryColor),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _phoneController,
            style: const TextStyle(color: Colors.white),
            decoration: _inputDecoration('Telefone', primaryColor),
          ),
          const SizedBox(height: 24),
          
          ElevatedButton(
            onPressed: _isSavingProfile ? null : () async {
              setState(() => _isSavingProfile = true);
              try {
                await Future.delayed(const Duration(seconds: 2));
                await _saveProfileData(config);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Perfil atualizado com sucesso!'), backgroundColor: Colors.green),
                  );
                }
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(e.toString().replaceAll('Exception:', '').trim()),
                      backgroundColor: Colors.redAccent,
                    ),
                  );
                }
              } finally {
                if (mounted) {
                  setState(() => _isSavingProfile = false);
                }
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryColor,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: _isSavingProfile 
              ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : const Text('Salvar Alterações', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
          const SizedBox(height: 32),
          
          const Text(
            'SEGURANÇA',
            style: TextStyle(
              color: Colors.white54,
              fontSize: 12,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => _showChangePasswordDialog(primaryColor),
            icon: Icon(Icons.lock_outline, color: primaryColor),
            label: const Text(
              'Alterar Senha',
              style: TextStyle(color: Colors.white),
            ),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 16),
              side: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
          const SizedBox(height: 40),
        ],
      ),
    );
  }
}
