import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/auth/auth_service.dart';
import '../../../core/network/convex_client.dart';
import '../../../core/utils/url_helper.dart';
import '../../../core/widgets/flow_app_bar_title.dart';
import 'grill_theme.dart';
import 'providers/grill_employee_provider.dart';
import 'widgets/grill_page_scaffold.dart';

class GrillAddEmployeeScreen extends ConsumerStatefulWidget {
  const GrillAddEmployeeScreen({super.key});

  @override
  ConsumerState<GrillAddEmployeeScreen> createState() => _GrillAddEmployeeScreenState();
}

class _GrillAddEmployeeScreenState extends ConsumerState<GrillAddEmployeeScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nomeController = TextEditingController();

  String _selectedRole = 'Garçom';
  final List<String> _roles = ['Garçom', 'Churrasqueiro', 'Caixa', 'Gerente'];

  String? _imageUrl;
  bool _isUploading = false;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _nomeController.addListener(() => setState(() {}));
  }

  Color _getRoleColor(String role) {
    switch (role) {
      case 'Gerente':
        return Colors.purpleAccent;
      case 'Caixa':
        return Colors.blueAccent;
      case 'Churrasqueiro':
        return grillPrimary(context);
      case 'Garçom':
      default:
        return Colors.grey;
    }
  }

  String _normalizeAscii(String value) {
    return value
        .toLowerCase()
        .replaceAll(RegExp(r'[áàâã]'), 'a')
        .replaceAll(RegExp(r'[éèê]'), 'e')
        .replaceAll(RegExp(r'[íìî]'), 'i')
        .replaceAll(RegExp(r'[óòôõ]'), 'o')
        .replaceAll(RegExp(r'[úùû]'), 'u')
        .replaceAll(RegExp(r'[ç]'), 'c')
        .replaceAll(RegExp(r'[^a-z0-9]'), '');
  }

  String _generateUsername(String fullName) {
    final parts = fullName.trim().toLowerCase().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return '';
    var base = _normalizeAscii(parts.first);
    if (parts.length > 1 && parts.last.isNotEmpty) {
      base += '.${_normalizeAscii(parts.last)}';
    }
    return base.replaceAll(RegExp(r'[^a-z0-9.]'), '');
  }

  String _generatePassword(String role) => '${_normalizeAscii(role)}123';

  String get _previewUsername {
    final generated = _generateUsername(_nomeController.text);
    return generated.isEmpty ? 'nome.sobrenome' : generated;
  }

  String get _previewPassword => _generatePassword(_selectedRole);

  Future<void> _saveEmployee() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    final convex = ref.read(convexClientProvider);
    final nome = _nomeController.text.trim();
    final password = _generatePassword(_selectedRole);
    final corHex = '#${_getRoleColor(_selectedRole).toARGB32().toRadixString(16).substring(2).toUpperCase()}';

    var username = _generateUsername(nome);
    var suffix = 1;
    var success = false;

    while (!success && mounted) {
      try {
        await convex.action('adminAuth:createEmployeeAccount', {
          'name': nome,
          'username': username,
          'password': password,
          'cargo': _selectedRole,
          'avatarUrl': _imageUrl,
          'corCargo': corHex,
        });

        success = true;
        await ref.read(grillEmployeeProvider.notifier).recarregar();

        if (!mounted) return;

        await showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (ctx) => AlertDialog(
            backgroundColor: const Color(0xFF161B22),
            title: const Text('Conta criada!', style: TextStyle(color: Colors.greenAccent)),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Passe estas credenciais para o funcionário acessar o app:',
                  style: TextStyle(color: Colors.white70),
                ),
                const SizedBox(height: 16),
                _credentialRow(ctx, 'Usuário', username),
                const SizedBox(height: 8),
                _credentialRow(ctx, 'Senha', password),
                const SizedBox(height: 16),
                const Text(
                  'No primeiro login será solicitada a troca de senha.',
                  style: TextStyle(color: Colors.orangeAccent, fontSize: 12),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.of(ctx).pop();
                  context.pop();
                },
                child: Text('OK', style: TextStyle(color: grillPrimary(context))),
              ),
            ],
          ),
        );
      } catch (e) {
        final erro = e.toString();
        if (erro.contains('já está em uso')) {
          username = '${_generateUsername(nome)}$suffix';
          suffix++;
        } else {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Erro: $erro'), backgroundColor: Colors.red),
            );
          }
          break;
        }
      }
    }

    if (mounted) setState(() => _isLoading = false);
  }

  Widget _credentialRow(BuildContext context, String label, String value) {
    return Row(
      children: [
        Expanded(
          child: RichText(
            text: TextSpan(
              style: const TextStyle(color: Colors.white70, fontSize: 14),
              children: [
                TextSpan(text: '$label: ', style: const TextStyle(fontWeight: FontWeight.w600)),
                TextSpan(text: value, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              ],
            ),
          ),
        ),
        IconButton(
          tooltip: 'Copiar',
          icon: const Icon(Icons.copy, color: Colors.white54, size: 18),
          onPressed: () {
            Clipboard.setData(ClipboardData(text: value));
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('$label copiado'), duration: const Duration(seconds: 1)),
            );
          },
        ),
      ],
    );
  }

  @override
  void dispose() {
    _nomeController.dispose();
    super.dispose();
  }

  Widget _buildPhotoUpload() {
    return GestureDetector(
      onTap: _isUploading
          ? null
          : () async {
              final picker = ImagePicker();
              final XFile? image = await picker.pickImage(source: ImageSource.gallery);

              if (image != null) {
                setState(() => _isUploading = true);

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

                  setState(() => _imageUrl = uploadedUrl);
                } catch (e) {
                  debugPrint('Error uploading image: $e');
                } finally {
                  if (mounted) setState(() => _isUploading = false);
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
                  width: 120,
                  height: 120,
                  decoration: BoxDecoration(
                    color: const Color(0xFF09090B).withValues(alpha: 0.8),
                    shape: BoxShape.circle,
                    border: Border.all(color: const Color(0xFF1F2937)),
                  ),
                  child: _isUploading
                      ? Center(child: CircularProgressIndicator(color: grillPrimary(context)))
                      : _imageUrl != null && _imageUrl!.isNotEmpty
                          ? Image.network(normalizeUrl(_imageUrl), fit: BoxFit.cover)
                          : const Icon(Icons.person_add_alt_1_outlined, size: 40, color: Colors.white38),
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: grillPrimary(context), shape: BoxShape.circle),
              child: const Icon(Icons.add_a_photo, size: 16, color: Colors.white),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAccessSection() {
    final primary = grillPrimary(context);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: primary.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.vpn_key_outlined, color: primary, size: 18),
              const SizedBox(width: 8),
              const Text(
                'Acesso ao app',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Usuário e senha gerados automaticamente a partir do nome e cargo.',
            style: TextStyle(color: Colors.white54, fontSize: 12, height: 1.35),
          ),
          const SizedBox(height: 14),
          _previewField('Usuário', _previewUsername),
          const SizedBox(height: 10),
          _previewField('Senha inicial', _previewPassword),
        ],
      ),
    );
  }

  Widget _previewField(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 96,
          child: Text(label, style: const TextStyle(color: Colors.white54, fontSize: 12)),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 14),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final primary = grillPrimary(context);

    return GrillPageScaffold(
      withFlowBackground: false,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: FlowAppBarTitle(
          title: 'Novo Funcionário',
          icon: Icons.people_outline,
          gradientColors: [primary, grillSecondary(context)],
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: const Color(0xFF161B22).withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildPhotoUpload(),
                    const SizedBox(height: 32),
                    _buildTextField('Nome completo', 'Ex: João Silva', Icons.person_outline, controller: _nomeController),
                    const SizedBox(height: 20),
                    _buildDropdown(),
                    const SizedBox(height: 20),
                    _buildAccessSection(),
                    const SizedBox(height: 32),
                    _buildSaveButton(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTextField(String label, String hint, IconData icon, {required TextEditingController controller}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(color: Colors.white24),
            prefixIcon: Icon(icon, color: Colors.white54),
            filled: true,
            fillColor: Colors.black26,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
          ),
          validator: (value) {
            if (value == null || value.trim().isEmpty) {
              return 'Informe o nome do funcionário.';
            }
            if (value.trim().split(RegExp(r'\s+')).length < 2) {
              return 'Use nome e sobrenome para gerar o usuário.';
            }
            return null;
          },
        ),
      ],
    );
  }

  Widget _buildDropdown() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Cargo', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          value: _selectedRole,
          dropdownColor: const Color(0xFF1F2833),
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.work_outline, color: Colors.white54),
            filled: true,
            fillColor: Colors.black26,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
          ),
          items: _roles.map((role) => DropdownMenuItem(value: role, child: Text(role))).toList(),
          onChanged: (value) {
            if (value != null) setState(() => _selectedRole = value);
          },
        ),
      ],
    );
  }

  Widget _buildSaveButton() {
    final primary = grillPrimary(context);

    return ElevatedButton(
      onPressed: _isLoading ? null : _saveEmployee,
      style: ElevatedButton.styleFrom(
        backgroundColor: primary,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      child: _isLoading
          ? SizedBox(
              height: 20,
              width: 20,
              child: CircularProgressIndicator(color: Colors.white.withValues(alpha: 0.9), strokeWidth: 2),
            )
          : const Text('Cadastrar funcionário e usuário', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
    );
  }
}
