import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/auth/auth_provider.dart';
import 'student_invoices_page.dart';
import 'face_registration_page.dart';
import 'student_onboarding_page.dart';
import 'about_app_page.dart';
import 'student_tutorials_page.dart';
import 'package:go_router/go_router.dart';
import '../../core/config/client_config.dart';

class StudentProfilePage extends ConsumerStatefulWidget {
  const StudentProfilePage({super.key});

  @override
  ConsumerState<StudentProfilePage> createState() => _StudentProfilePageState();
}

class _StudentProfilePageState extends ConsumerState<StudentProfilePage> {
  bool _isLoading = true;
  bool _isUploadingPhoto = false;
  Map<String, dynamic>? _profile;
  String? _error;

  @override
  void initState() {
    super.initState();
    _fetchProfile();
  }

  Future<void> _fetchProfile() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Sessão expirada.');

      final data = await client.query('members:getMe', {'token': token});

      setState(() {
        _profile = data;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString().replaceAll('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  Future<void> _changeProfilePhoto() async {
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

      await _fetchProfile();
    } catch (e) {
      if (mounted) {
        scaffoldMessenger.showSnackBar(
          SnackBar(
            content: Text(
              'Erro ao atualizar foto: '
              '${e.toString().replaceAll('Exception: ', '')}',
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

  void _handleLogout() async {
    final authProvider = ref.read(authNotifierProvider.notifier);
    await authProvider.logout();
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
            return AlertDialog(
              backgroundColor: const Color(0xFF121212),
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
                        decoration: _inputDecoration('Senha Atual'),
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
                        decoration: _inputDecoration('Confirmar Nova Senha'),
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

                            if (context.mounted) {
                              context.pop();
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Senha alterada com sucesso!'),
                                ),
                              );
                            }
                          } catch (e) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Erro ao alterar senha: ${e.toString().replaceAll('Exception: ', '')}',
                                  ),
                                ),
                              );
                            }
                          } finally {
                            setDialogState(() => isUpdating = false);
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: ClientConfig.primaryColor,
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

  InputDecoration _inputDecoration(String label) {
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
        borderSide: BorderSide(color: ClientConfig.primaryColor, width: 1.5),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF000000),
      appBar: AppBar(
        backgroundColor: const Color(0xFF000000),
        title: const Text(
          'Meu Perfil',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        elevation: 0,
        centerTitle: true,
      ),
      body: _isLoading
          ? Center(
              child: CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(ClientConfig.primaryColor),
              ),
            )
          : _error != null
          ? Center(
              child: Text(
                _error!,
                style: const TextStyle(color: Colors.redAccent),
              ),
            )
          : _buildProfileContent(),
    );
  }

  Widget _buildProfileContent() {
    final authProvider = ref.watch(authNotifierProvider);
    final isActualAdmin =
        authProvider.currentUser?['role'] == 'admin' ||
        authProvider.currentUser?['role'] == 'instructor';
    final member = _profile?['member'] ?? {};
    final name = member['name'] ?? 'Aluno';
    final email = member['email'] ?? '—';
    final phone = member['phone'] ?? '—';
    final cpf = member['cpf'] ?? '—';
    final birthDate = member['birthDate'] ?? '—';

    final ct = member['ct'] ?? {};
    final ctName = ct['name'] ?? '—';
    final ctCode = ct['ctCode'] ?? '—';
    final facialAttendanceEnabled = ct['facialAttendanceEnabled'] == true;
    final faceDescriptors = member['faceDescriptors'];
    final hasFaceId =
        faceDescriptors != null && (faceDescriptors as List).isNotEmpty;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Photo / Name Card
          Card(
            color: const Color(0xFF121212),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: Padding(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                children: [
                  GestureDetector(
                    onTap: _isUploadingPhoto ? null : _changeProfilePhoto,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        CircleAvatar(
                          radius: 38,
                          backgroundColor: ClientConfig.primaryColor.withValues(alpha: 0.1),
                          child: CircleAvatar(
                            radius: 36,
                            backgroundColor: const Color(0xFF1A1A1A),
                            child: _isUploadingPhoto
                                ? SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.0,
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                        ClientConfig.primaryColor,
                                      ),
                                    ),
                                  )
                                : member['avatarUrl'] != null &&
                                      member['avatarUrl'].toString().isNotEmpty
                                ? ClipOval(
                                    child: Image.network(
                                      member['avatarUrl'].toString(),
                                      width: double.infinity,
                                      height: double.infinity,
                                      fit: BoxFit.cover,
                                      errorBuilder:
                                          (context, error, stackTrace) =>
                                              Icon(
                                                Icons.person,
                                                size: 40,
                                                color: ClientConfig.primaryColor,
                                              ),
                                    ),
                                  )
                                : Icon(
                                    Icons.person,
                                    size: 40,
                                    color: ClientConfig.primaryColor,
                                  ),
                          ),
                        ),
                        if (!_isUploadingPhoto)
                          Positioned(
                            bottom: 0,
                            right: 0,
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                color: ClientConfig.primaryColor,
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
                    name,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Aluno ${ClientConfig.appName}',
                    style: const TextStyle(color: Colors.white54, fontSize: 11),
                  ),
                  const SizedBox(height: 12),
                  // CT Code and Name Badge
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.02),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.06),
                        width: 1.0,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.storefront_outlined,
                          color: Colors.white54,
                          size: 14,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          ctName,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(width: 1, height: 10, color: Colors.white24),
                        const SizedBox(width: 8),
                        const Icon(
                          Icons.vpn_key_outlined,
                          color: Color(0xFFFFC107),
                          size: 12,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          ctCode,
                          style: const TextStyle(
                            color: Color(0xFFFFC107),
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(
                            Icons.copy,
                            color: Colors.white38,
                            size: 12,
                          ),
                          constraints: const BoxConstraints(),
                          padding: const EdgeInsets.only(left: 4),
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: ctCode));
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: const Text('Código do CT copiado!'),
                                backgroundColor: ClientConfig.primaryColor,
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
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),

          // Cadastral data
          const Text(
            'DADOS CADASTRAIS',
            style: TextStyle(
              color: Colors.white54,
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 10),
          Card(
            color: const Color(0xFF121212),
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                children: [
                  _buildDetailRow('E-mail', email),
                  const Divider(color: Colors.white10),
                  _buildDetailRow('WhatsApp', phone),
                  const Divider(color: Colors.white10),
                  _buildDetailRow('CPF', cpf),
                  const Divider(color: Colors.white10),
                  _buildDetailRow('Nascimento', birthDate),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),

          // Financeiro
          const Text(
            'FINANCEIRO',
            style: TextStyle(
              color: Colors.white54,
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 10),
          Card(
            color: const Color(0xFF121212),
            child: Material(color: Colors.transparent, child: ListTile(
              leading: Icon(
                Icons.receipt_long_outlined,
                color: ClientConfig.primaryColor,
              ),
              title: const Text(
                'Minhas Faturas / Mensalidades',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                ),
              ),
              trailing: const Icon(Icons.chevron_right, color: Colors.white38),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (context) => const StudentInvoicesPage(),
                  ),
                );
              },
            )),
          ),
          const SizedBox(height: 24),

          // Safety / Actions
          const Text(
            'SEGURANÇA E CONTA',
            style: TextStyle(
              color: Colors.white54,
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 10),
          Card(
            color: const Color(0xFF121212),
            child: Column(
              children: [
                if (facialAttendanceEnabled) ...[
                  Material(color: Colors.transparent, child: ListTile(
                    leading: Icon(
                      hasFaceId ? Icons.face : Icons.face_retouching_off,
                      color: hasFaceId
                          ? Colors.greenAccent
                          : ClientConfig.primaryColor,
                    ),
                    title: const Text(
                      'Reconhecimento Facial (Face ID)',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    subtitle: Text(
                      hasFaceId
                          ? 'Biometria Cadastrada'
                          : 'Toque para cadastrar biometria facial',
                      style: TextStyle(
                        color: hasFaceId ? Colors.greenAccent : Colors.white54,
                        fontSize: 11,
                      ),
                    ),
                    trailing: const Icon(
                      Icons.chevron_right,
                      color: Colors.white38,
                    ),
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (context) => FaceRegistrationPage(
                            onRegisterComplete: () {
                              _fetchProfile();
                            },
                          ),
                        ),
                      );
                    },
                  )),
                  const Divider(color: Colors.white10, height: 1),
                ],
                Material(color: Colors.transparent, child: ListTile(
                  leading: const Icon(
                    Icons.lock_outline,
                    color: Colors.blueAccent,
                  ),
                  title: const Text(
                    'Alterar Senha de Acesso',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  trailing: const Icon(
                    Icons.chevron_right,
                    color: Colors.white38,
                  ),
                  onTap: _showChangePasswordDialog,
                )),
                if (isActualAdmin) ...[
                  const Divider(color: Colors.white10, height: 1),
                  Material(color: Colors.transparent, child: ListTile(
                    leading: Icon(
                      Icons.admin_panel_settings_outlined,
                      color: ClientConfig.primaryColor,
                    ),
                    title: const Text(
                      'Voltar para Admin',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    subtitle: const Text(
                      'Retornar ao painel de administração',
                      style: TextStyle(color: Colors.white54, fontSize: 11),
                    ),
                    trailing: const Icon(
                      Icons.chevron_right,
                      color: Colors.white38,
                    ),
                    onTap: () {
                      ref.read(authNotifierProvider.notifier).setViewingAsStudent(false);
                    },
                  )),
                ],
                const Divider(color: Colors.white10, height: 1),
                Material(color: Colors.transparent, child: ListTile(
                  leading: const Icon(
                    Icons.logout_outlined,
                    color: Colors.redAccent,
                  ),
                  title: const Text(
                    'Sair da Conta',
                    style: TextStyle(
                      color: Colors.redAccent,
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  onTap: () {
                    showDialog(
                      context: context,
                      builder: (context) => AlertDialog(
                        backgroundColor: const Color(0xFF121212),
                        title: const Text(
                          'Sair',
                          style: TextStyle(color: Colors.white),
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
                            onPressed: () {
                              context.pop();
                              _handleLogout();
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: ClientConfig.primaryColor,
                            ),
                            child: const Text(
                              'Sair',
                              style: TextStyle(color: Colors.white),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                )),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Ajuda e Tutoriais
          const Text(
            'AJUDA E TUTORIAIS',
            style: TextStyle(
              color: Colors.white54,
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 10),
          Card(
            color: const Color(0xFF121212),
            child: Column(
              children: [
                Material(color: Colors.transparent, child: ListTile(
                  leading: const Icon(
                    Icons.help_outline_rounded,
                    color: Color(0xFFFFC107),
                  ),
                  title: const Text(
                    'Como usar o App (Tutorial)',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  trailing: const Icon(
                    Icons.chevron_right,
                    color: Colors.white38,
                  ),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (context) =>
                            const StudentOnboardingPage(isReplay: true),
                      ),
                    );
                  },
                )),
                Divider(color: Colors.white.withValues(alpha: 0.05), height: 1),
                Material(color: Colors.transparent, child: ListTile(
                  leading: const Icon(
                    Icons.play_circle_outline_rounded,
                    color: Colors.redAccent,
                  ),
                  title: Text(
                    'Aluno ${ClientConfig.appName}',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.5),
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  trailing: const Icon(
                    Icons.chevron_right,
                    color: Colors.white38,
                  ),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (context) => const StudentTutorialsPage(),
                      ),
                    );
                  },
                )),
                Divider(color: Colors.white.withValues(alpha: 0.05), height: 1),
                Material(color: Colors.transparent, child: ListTile(
                  leading: const Icon(
                    Icons.info_outline_rounded,
                    color: Colors.blueAccent,
                  ),
                  title: const Text(
                    'Sobre o APP',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  trailing: const Icon(
                    Icons.chevron_right,
                    color: Colors.white38,
                  ),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (context) => const AboutAppPage(),
                      ),
                    );
                  },
                )),
              ],
            ),
          ),
          const SizedBox(height: 100),
        ],
      ),
    );
  }

  Widget _buildDetailRow(String title, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: const TextStyle(color: Colors.white54, fontSize: 13),
          ),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}
